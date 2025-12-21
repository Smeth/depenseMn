import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../models/expense_with_relations.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../theme/app_theme.dart';
import '../services/database_service.dart';

class StatisticsScreen extends StatefulWidget {
  final String currencySymbol;

  const StatisticsScreen({
    super.key,
    this.currencySymbol = '€',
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
  int _selectedChartIndex = 0; // 0: circulaire, 1: barres, 2: ligne

  @override
  void initState() {
    super.initState();
    // Différer le chargement après le premier frame pour éviter de bloquer l'UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadExpenses();
    });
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
      
      setState(() {
        _expenses = expensesWithRelations;
        _applyTimeFilter();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _expenses = [];
        _isLoading = false;
      });
      
      if (mounted) {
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
    DateTime? startDate;
    DateTime endDate = now;

    switch (_selectedFilter) {
      case TimeFilter.all:
        _filteredExpenses = _expenses;
        return;
      case TimeFilter.today:
        startDate = DateTime(now.year, now.month, now.day);
        endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case TimeFilter.week:
        startDate = now.subtract(Duration(days: now.weekday - 1));
        startDate = DateTime(startDate.year, startDate.month, startDate.day);
        break;
      case TimeFilter.month:
        startDate = DateTime(now.year, now.month, 1);
        break;
      case TimeFilter.year:
        startDate = DateTime(now.year, 1, 1);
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

    // Extraire les composants de date pour la comparaison
    final startYear = startDate.year;
    final startMonth = startDate.month;
    final startDay = startDate.day;
    final endYear = endDate.year;
    final endMonth = endDate.month;
    final endDay = endDate.day;
    
    _filteredExpenses = _expenses.where((expense) {
      // Extraire les composants de date de la dépense
      final expenseYear = expense.date.year;
      final expenseMonth = expense.date.month;
      final expenseDay = expense.date.day;
      
      // Comparer directement les composants
      // Vérifier si la date de la dépense est >= startDate
      final isAfterStart = expenseYear > startYear ||
          (expenseYear == startYear && expenseMonth > startMonth) ||
          (expenseYear == startYear && expenseMonth == startMonth && expenseDay >= startDay);
      
      // Vérifier si la date de la dépense est <= endDate
      final isBeforeEnd = expenseYear < endYear ||
          (expenseYear == endYear && expenseMonth < endMonth) ||
          (expenseYear == endYear && expenseMonth == endMonth && expenseDay <= endDay);
      
      return isAfterStart && isBeforeEnd;
    }).toList();
  }

  Map<String, double> get expensesByCategory {
    Map<String, double> map = {};
    for (var expense in _filteredExpenses) {
      map[expense.categoryName] = (map[expense.categoryName] ?? 0) + expense.amount;
    }
    return map;
  }

  List<MapEntry<DateTime, double>> get expensesByDate {
    final map = <DateTime, double>{};
    for (var expense in _filteredExpenses) {
      final date = DateTime(expense.date.year, expense.date.month, expense.date.day);
      map[date] = (map[date] ?? 0) + expense.amount;
    }
    final sorted = map.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return sorted;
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
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadExpenses,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _filteredExpenses.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Icon(
                          Icons.bar_chart_outlined,
                          size: 80,
                          color: AppTheme.textSecondary.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Aucune donnée disponible',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTimeFilter(),
                      const SizedBox(height: 16),
                      _buildSummaryCards(total, average),
                      const SizedBox(height: 24),
                      _buildChartSelector(),
                      const SizedBox(height: 16),
                      _buildChart(categoryExpenses),
                      const SizedBox(height: 24),
                      _buildCategoryCard(categoryExpenses),
                      const SizedBox(height: 24),
                      _buildRecentExpenses(),
                    ],
                  ),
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
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip('Tout', TimeFilter.all),
                _buildFilterChip('Aujourd\'hui', TimeFilter.today),
                _buildFilterChip('Semaine', TimeFilter.week),
                _buildFilterChip('Mois', TimeFilter.month),
                _buildFilterChip('Année', TimeFilter.year),
                _buildFilterChip('Personnalisé', TimeFilter.custom),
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
                          setState(() {
                            _customStartDate = date;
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
                              : DateFormat('dd/MM/yyyy', 'fr').format(_customStartDate!),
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
                          setState(() {
                            _customEndDate = date;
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
                              : DateFormat('dd/MM/yyyy', 'fr').format(_customEndDate!),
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

  Widget _buildFilterChip(String label, TimeFilter filter) {
    final isSelected = _selectedFilter == filter;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = filter;
          _applyTimeFilter();
        });
      },
    );
  }

  Widget _buildSummaryCards(double total, double average) {
    return Row(
      children: [
        Expanded(
          child: Card(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${total.toStringAsFixed(2)} ${widget.currencySymbol}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Card(
            color: Colors.green.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Moyenne',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${average.toStringAsFixed(2)} ${widget.currencySymbol}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Card(
            color: Colors.orange.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Transactions',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_filteredExpenses.length}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChartSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildChartTypeChip('Circulaire', 0, Icons.pie_chart),
        const SizedBox(width: 8),
        _buildChartTypeChip('Barres', 1, Icons.bar_chart),
        const SizedBox(width: 8),
        _buildChartTypeChip('Ligne', 2, Icons.show_chart),
      ],
    );
  }

  Widget _buildChartTypeChip(String label, int index, IconData icon) {
    final isSelected = _selectedChartIndex == index;
    return FilterChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedChartIndex = index;
        });
      },
    );
  }

  Widget _buildCategoryCard(Map<String, double> categoryExpenses) {
    final sortedCategories = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = categoryExpenses.values.fold(0.0, (a, b) => a + b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dépenses par catégorie',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            _buildCategoryChart(sortedCategories),
            const SizedBox(height: 16),
            ...sortedCategories.map((entry) {
              final percentage = (entry.value / total * 100);
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '${entry.value.toStringAsFixed(2)} ${widget.currencySymbol} (${percentage.toStringAsFixed(1)}%)',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: percentage / 100,
                      backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.primaryColor,
                      ),
                      borderRadius: BorderRadius.circular(4),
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

  Widget _buildCategoryChart(List<MapEntry<String, double>> data) {
    if (data.isEmpty) return const SizedBox.shrink();
    final maxValue = data.first.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: data.map((entry) {
        final widthFactor = maxValue == 0 ? 0.0 : (entry.value / maxValue).clamp(0, 1).toDouble();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: widthFactor,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.value.toStringAsFixed(0)} ${widget.currencySymbol}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildChart(Map<String, double> categoryExpenses) {
    if (categoryExpenses.isEmpty) {
      return const SizedBox.shrink();
    }

    switch (_selectedChartIndex) {
      case 0:
        return _buildPieChart(categoryExpenses);
      case 1:
        return _buildBarChart(categoryExpenses);
      case 2:
        return _buildLineChart();
      default:
        return _buildPieChart(categoryExpenses);
    }
  }

  Widget _buildPieChart(Map<String, double> categoryExpenses) {
    final sorted = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = categoryExpenses.values.fold(0.0, (a, b) => a + b);

    if (total == 0) return const SizedBox.shrink();

    final colors = [
      AppTheme.primaryColor,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.teal,
      Colors.pink,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            SizedBox(
              height: 250,
              child: PieChart(
                PieChartData(
                  sections: sorted.asMap().entries.map((entry) {
                    final index = entry.key;
                    final category = entry.value;
                    final percentage = (category.value / total * 100);
                    return PieChartSectionData(
                      value: category.value,
                      title: '${percentage.toStringAsFixed(1)}%',
                      color: colors[index % colors.length],
                      radius: 80,
                      titleStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  }).toList(),
                  sectionsSpace: 2,
                  centerSpaceRadius: 50,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: sorted.asMap().entries.map((entry) {
                final index = entry.key;
                final category = entry.value;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: colors[index % colors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${category.key} (${category.value.toStringAsFixed(0)} ${widget.currencySymbol})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarChart(Map<String, double> categoryExpenses) {
    final sorted = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxValue = sorted.isEmpty ? 1.0 : sorted.first.value;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dépenses par catégorie',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 250,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxValue * 1.2,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => AppTheme.primaryColor,
                      tooltipRoundedRadius: 8,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          if (value.toInt() >= sorted.length) return const Text('');
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              sorted[value.toInt()].key.length > 8
                                  ? '${sorted[value.toInt()].key.substring(0, 8)}...'
                                  : sorted[value.toInt()].key,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                        reservedSize: 40,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 50,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: true),
                  barGroups: sorted.asMap().entries.map((entry) {
                    return BarChartGroupData(
                      x: entry.key,
                      barRods: [
                        BarChartRodData(
                          toY: entry.value.value,
                          color: AppTheme.primaryColor,
                          width: 20,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLineChart() {
    final dateExpenses = expensesByDate;
    if (dateExpenses.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Pas assez de données pour le graphique en ligne',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
        ),
      );
    }

    final maxValue = dateExpenses.map((e) => e.value).reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Évolution des dépenses',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 250,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(show: true),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) {
                          if (value.toInt() >= dateExpenses.length) return const Text('');
                          final date = dateExpenses[value.toInt()].key;
                          return Text(
                            DateFormat('dd/MM', 'fr').format(date),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 50,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            value.toInt().toString(),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  borderData: FlBorderData(show: true),
                  lineBarsData: [
                    LineChartBarData(
                      spots: dateExpenses.asMap().entries.map((entry) {
                        return FlSpot(entry.key.toDouble(), entry.value.value);
                      }).toList(),
                      isCurved: true,
                      color: AppTheme.primaryColor,
                      barWidth: 3,
                      dotData: FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppTheme.primaryColor.withValues(alpha: 0.2),
                      ),
                    ),
                  ],
                  minY: 0,
                  maxY: maxValue * 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentExpenses() {
    final recentExpenses = _filteredExpenses
        .toList()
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
