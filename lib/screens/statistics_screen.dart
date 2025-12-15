import 'package:flutter/material.dart';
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

class _StatisticsScreenState extends State<StatisticsScreen> {
  List<ExpenseWithRelations> _expenses = [];
  bool _isLoading = true;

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

  Map<String, double> get expensesByCategory {
    Map<String, double> map = {};
    for (var expense in _expenses) {
      map[expense.categoryName] = (map[expense.categoryName] ?? 0) + expense.amount;
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final categoryExpenses = expensesByCategory;
    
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
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_expenses.isEmpty)
                    Center(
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
                  else ...[
                    _buildCategoryCard(categoryExpenses),
                    const SizedBox(height: 24),
                    _buildRecentExpenses(),
                  ],
                ],
              ),
            ),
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

  Widget _buildRecentExpenses() {
    final recentExpenses = _expenses.take(5).toList();
    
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
            ...recentExpenses.map((expense) {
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
