import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/expense_with_relations.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../theme/app_theme.dart';
import '../services/database_service.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../widgets/chart_panel.dart';
import '../widgets/category_panel.dart';

class StatisticsScreen extends StatefulWidget {
  final String currencySymbol;
  final List<ExpenseWithRelations>? initialExpenses;

  const StatisticsScreen({
    super.key,
    this.currencySymbol = '€',
    this.initialExpenses,
  });

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

enum TimeFilter { all, today, week, month, year, custom }

class _StatisticsScreenState extends State<StatisticsScreen> {
  List<ExpenseWithRelations> _expenses = [];
  List<ExpenseWithRelations> _filteredExpenses = [];
  bool _isLoading = true;
  TimeFilter _selectedFilter = TimeFilter.all;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  @override
  void initState() {
    super.initState();
    // If initial expenses are provided (test mode), use them and skip DB load
    if (widget.initialExpenses != null) {
      _expenses = widget.initialExpenses!;
      _applyTimeFilter();
      _isLoading = false;
    } else {
      // Différer le chargement après le premier frame pour éviter de bloquer l'UI
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadExpenses();
      });
    }
  }

  Future<void> _loadExpenses() async {
    setState(() => _isLoading = true);

    try {
      final db = DatabaseService.instance;

      // S'assurer que la base de données est initialisée et que les données par défaut sont présentes
      await db.database;
      await db.ensureDefaultData();

      // Charger toutes les données en parallèle
      final results = await Future.wait([
        db.getAllExpenses(),
        db.getAllCategories(),
        db.getAllAccounts(),
      ]);

      final expenses = results[0] as List;
      final categories = results[1] as List<Category>;
      final accounts = results[2] as List<Account>;

      // Créer des maps pour un accès rapide O(1)
      final categoryMap = {for (var cat in categories) cat.id: cat};
      final accountMap = {for (var acc in accounts) acc.id: acc};

      // Construire la liste des dépenses avec relations (sans appels DB)
      final expensesWithRelations = <ExpenseWithRelations>[];
      for (var expense in expenses) {
        final category = categoryMap[expense.categoryId];
        final account = accountMap[expense.accountId];

        if (category != null && account != null) {
          expensesWithRelations.add(
            ExpenseWithRelations(
              expense: expense,
              category: category,
              account: account,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _expenses = expensesWithRelations;
        _applyTimeFilter();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _expenses = [];
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors du chargement: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _applyTimeFilter() {
    final now = DateTime.now();
    DateTime startDate;
    DateTime endDate;

    switch (_selectedFilter) {
      case TimeFilter.all:
        _filteredExpenses = _expenses;
        return;
      case TimeFilter.today:
        startDate = DateTime(now.year, now.month, now.day, 0, 0, 0);
        endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case TimeFilter.week:
        // last 7 days including today
        final base = DateTime(now.year, now.month, now.day);
        startDate = base.subtract(const Duration(days: 6));
        endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case TimeFilter.month:
        startDate = DateTime(now.year, now.month, 1, 0, 0, 0);
        endDate = DateTime(
          now.year,
          now.month + 1,
          1,
        ).subtract(const Duration(seconds: 1));
        break;
      case TimeFilter.year:
        startDate = DateTime(now.year, 1, 1, 0, 0, 0);
        endDate = DateTime(
          now.year + 1,
          1,
          1,
        ).subtract(const Duration(seconds: 1));
        break;
      case TimeFilter.custom:
        if (_customStartDate != null && _customEndDate != null) {
          startDate = _customStartDate!;
          endDate = _customEndDate!;
        } else {
          _filteredExpenses = _expenses;
          return;
        }
        break;
    }

    _filteredExpenses = _expenses.where((expense) {
      final dt = expense.date;
      return !dt.isBefore(startDate) && !dt.isAfter(endDate);
    }).toList();
  }

  Map<String, double> get expensesByCategory {
    Map<String, double> map = {};
    for (var expense in _filteredExpenses) {
      map[expense.categoryName] =
          (map[expense.categoryName] ?? 0) + expense.amount;
    }
    return map;
  }

  List<MapEntry<DateTime, double>> get expensesByDate {
    final map = <DateTime, double>{};
    for (var expense in _filteredExpenses) {
      final date = DateTime(
        expense.date.year,
        expense.date.month,
        expense.date.day,
      );
      map[date] = (map[date] ?? 0) + expense.amount;
    }
    final sorted = map.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return sorted;
  }

  Map<String, List<ExpenseWithRelations>> get expensesGroupedByCategory {
    final map = <String, List<ExpenseWithRelations>>{};
    for (var e in _filteredExpenses) {
      map.putIfAbsent(e.categoryName, () => []).add(e);
    }
    return map;
  }

  // Prevent opening multiple stacked bottom sheets
  bool _isCategorySheetOpen = false;

  void _showCategoryDetails(String categoryName) {
    if (_isCategorySheetOpen) return;
    final items = expensesGroupedByCategory[categoryName] ?? [];
    _isCategorySheetOpen = true;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    categoryName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${items.length} dépense(s)',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SizedBox(
                  height: 300,
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final e = items[index];
                      return ListTile(
                        title: Text(
                          '${e.amount.toStringAsFixed(2)} ${widget.currencySymbol}',
                        ),
                        subtitle: Text(
                          '${DateFormat('dd/MM/yyyy', 'fr').format(e.date)} • ${e.accountName}${e.description != null ? ' • ${e.description}' : ''}',
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      // clear the guard when the sheet is dismissed
      if (mounted) {
        setState(() => _isCategorySheetOpen = false);
      } else {
        _isCategorySheetOpen = false;
      }
    });
  }

  Future<void> _exportCsv() async {
    final buffer = StringBuffer();
    buffer.writeln('date,amount,category,account,description');
    for (final e in _filteredExpenses) {
      final date = DateFormat('yyyy-MM-dd').format(e.date);
      final amount = e.amount.toStringAsFixed(2);
      final cat = e.categoryName.replaceAll(',', ' ');
      final acc = e.accountName.replaceAll(',', ' ');
      final desc = (e.description ?? '').replaceAll(',', ' ');
      buffer.writeln('$date,$amount,$cat,$acc,$desc');
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV copié dans le presse‑papier')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final categoryExpenses = expensesByCategory;
    final total = _filteredExpenses.fold(0.0, (sum, e) => sum + e.amount);
    final average = _filteredExpenses.isEmpty
        ? 0.0
        : total / _filteredExpenses.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiques'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadExpenses),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: _exportCsv,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 800;

                return isWide
                    ? _buildTwoColumn(total, average, categoryExpenses)
                    : Column(
                        children: [
                          _buildTimeFilter(),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _filteredExpenses.isEmpty
                                      ? Center(
                                          child: Card(
                                            child: Padding(
                                              padding: const EdgeInsets.all(20),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.info_outline,
                                                    size: 64,
                                                    color: AppTheme
                                                        .textSecondary
                                                        .withValues(alpha: 0.4),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Text(
                                                    'Aucune dépense pour la période sélectionnée',
                                                    style: TextStyle(
                                                      color: AppTheme
                                                          .textSecondary,
                                                    ),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                  const SizedBox(height: 16),
                                                  Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      TextButton(
                                                        onPressed: () {
                                                          setState(() {
                                                            _selectedFilter =
                                                                TimeFilter.all;
                                                            _customStartDate =
                                                                null;
                                                            _customEndDate =
                                                                null;
                                                            _applyTimeFilter();
                                                          });
                                                        },
                                                        child: const Text(
                                                          'Voir toutes',
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      TextButton(
                                                        onPressed: () {
                                                          setState(() {
                                                            _selectedFilter =
                                                                TimeFilter
                                                                    .custom;
                                                          });
                                                        },
                                                        child: const Text(
                                                          'Personnalisé',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        )
                                      : ChartPanel(
                                          categoryExpenses: categoryExpenses,
                                          dateExpenses: expensesByDate,
                                          currencySymbol: widget.currencySymbol,
                                          onCategorySelected: (categoryName) =>
                                              _showCategoryDetails(
                                                categoryName,
                                              ),
                                        ),
                                  if (!_filteredExpenses.isEmpty)
                                    const SizedBox(height: 24),
                                  if (!_filteredExpenses.isEmpty)
                                    CategoryPanel(
                                      categoryExpenses: categoryExpenses,
                                      currencySymbol: widget.currencySymbol,
                                    ),
                                  if (!_filteredExpenses.isEmpty)
                                    const SizedBox(height: 24),
                                  if (!_filteredExpenses.isEmpty)
                                    _buildRecentExpenses(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
              },
            ),
    );
  }

  Widget _buildTwoColumn(
    double total,
    double average,
    Map<String, double> categoryExpenses,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Colonne principale (charts + summary + recent)
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 300),
                    child: _filteredExpenses.isEmpty
                        ? Center(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      size: 64,
                                      color: AppTheme.textSecondary.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Aucune dépense pour la période sélectionnée',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextButton(
                                      onPressed: () {
                                        setState(() {
                                          _selectedFilter = TimeFilter.all;
                                          _customStartDate = null;
                                          _customEndDate = null;
                                          _applyTimeFilter();
                                        });
                                      },
                                      child: const Text('Voir toutes'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ChartPanel(
                            categoryExpenses: categoryExpenses,
                            dateExpenses: expensesByDate,
                            currencySymbol: widget.currencySymbol,
                            onCategorySelected: (categoryName) =>
                                _showCategoryDetails(categoryName),
                          ),
                  ),
                  const SizedBox(height: 20),
                  _buildRecentExpenses(),
                ],
              ),
            ),
          ),

          const SizedBox(width: 20),

          // Colonne secondaire (categories + actions)
          Expanded(
            flex: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Période',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        // compressed time filter (dropdown for compact layout)
                        DropdownButton<TimeFilter>(
                          value: _selectedFilter,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(
                              value: TimeFilter.all,
                              child: Text('Tout'),
                            ),
                            DropdownMenuItem(
                              value: TimeFilter.today,
                              child: Text('Aujourd\'hui'),
                            ),
                            DropdownMenuItem(
                              value: TimeFilter.week,
                              child: Text('7 derniers jours'),
                            ),
                            DropdownMenuItem(
                              value: TimeFilter.month,
                              child: Text('Ce mois'),
                            ),
                            DropdownMenuItem(
                              value: TimeFilter.year,
                              child: Text('Cette année'),
                            ),
                            DropdownMenuItem(
                              value: TimeFilter.custom,
                              child: Text('Personnalisé'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _selectedFilter = value;
                              if (value != TimeFilter.custom) {
                                _customStartDate = null;
                                _customEndDate = null;
                              }
                              _applyTimeFilter();
                            });
                          },
                        ),
                        if (_selectedFilter == TimeFilter.custom) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate:
                                          _customStartDate ?? DateTime.now(),
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime.now(),
                                    );
                                    if (date != null) {
                                      if (!mounted) return;
                                      setState(() {
                                        _customStartDate = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                          0,
                                          0,
                                          0,
                                        );
                                        _applyTimeFilter();
                                      });
                                    }
                                  },
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Date début',
                                      prefixIcon: Icon(Icons.calendar_today),
                                    ),
                                    child: Text(
                                      _customStartDate == null
                                          ? 'Sélectionner'
                                          : DateFormat(
                                              'dd/MM/yyyy',
                                              'fr',
                                            ).format(_customStartDate!),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate:
                                          _customEndDate ?? DateTime.now(),
                                      firstDate:
                                          _customStartDate ?? DateTime(2020),
                                      lastDate: DateTime.now(),
                                    );
                                    if (date != null) {
                                      if (!mounted) return;
                                      setState(() {
                                        _customEndDate = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                          23,
                                          59,
                                          59,
                                        );
                                        _applyTimeFilter();
                                      });
                                    }
                                  },
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Date fin',
                                      prefixIcon: Icon(Icons.calendar_today),
                                    ),
                                    child: Text(
                                      _customEndDate == null
                                          ? 'Sélectionner'
                                          : DateFormat(
                                              'dd/MM/yyyy',
                                              'fr',
                                            ).format(_customEndDate!),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: _loadExpenses,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Rafraîchir'),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: _exportCsv,
                              icon: const Icon(Icons.download_outlined),
                              label: const Text('Exporter'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        CategoryPanel(
                          categoryExpenses: categoryExpenses,
                          currencySymbol: widget.currencySymbol,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeFilter() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Période',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButton<TimeFilter>(
                    value: _selectedFilter,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                        value: TimeFilter.all,
                        child: Text('Tout'),
                      ),
                      DropdownMenuItem(
                        value: TimeFilter.today,
                        child: Text('Aujourd\'hui'),
                      ),
                      DropdownMenuItem(
                        value: TimeFilter.week,
                        child: Text('7 derniers jours'),
                      ),
                      DropdownMenuItem(
                        value: TimeFilter.month,
                        child: Text('Ce mois'),
                      ),
                      DropdownMenuItem(
                        value: TimeFilter.year,
                        child: Text('Cette année'),
                      ),
                      DropdownMenuItem(
                        value: TimeFilter.custom,
                        child: Text('Personnalisé'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _selectedFilter = value;
                        // reset custom dates when leaving custom mode
                        if (value != TimeFilter.custom) {
                          _customStartDate = null;
                          _customEndDate = null;
                        }
                        _applyTimeFilter();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                if (_selectedFilter != TimeFilter.custom)
                  TextButton.icon(
                    onPressed: _loadExpenses,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Rafraîchir'),
                  ),
              ],
            ),
            if (_selectedFilter == TimeFilter.custom) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _customStartDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (date != null) {
                          if (!mounted) return;
                          setState(() {
                            // set to start of selected day
                            _customStartDate = DateTime(
                              date.year,
                              date.month,
                              date.day,
                              0,
                              0,
                              0,
                            );
                            _applyTimeFilter();
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date début',
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                        child: Text(
                          _customStartDate == null
                              ? 'Sélectionner'
                              : DateFormat(
                                  'dd/MM/yyyy',
                                  'fr',
                                ).format(_customStartDate!),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _customEndDate ?? DateTime.now(),
                          firstDate: _customStartDate ?? DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (date != null) {
                          if (!mounted) return;
                          setState(() {
                            // set to end of selected day
                            _customEndDate = DateTime(
                              date.year,
                              date.month,
                              date.day,
                              23,
                              59,
                              59,
                            );
                            _applyTimeFilter();
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date fin',
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                        child: Text(
                          _customEndDate == null
                              ? 'Sélectionner'
                              : DateFormat(
                                  'dd/MM/yyyy',
                                  'fr',
                                ).format(_customEndDate!),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecentExpenses() {
    final recentExpenses = _filteredExpenses.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final top5Expenses = recentExpenses.take(5).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dépenses récentes',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            ...top5Expenses.map((expense) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            expense.categoryName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            expense.accountName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${expense.amount.toStringAsFixed(2)} ${widget.currencySymbol}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.expenseColor,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
