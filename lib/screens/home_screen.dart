import 'dart:async';
import 'package:flutter/material.dart';
import '../models/expense_with_relations.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../widgets/expense_card.dart';
import '../widgets/expense_summary.dart';
import '../theme/app_theme.dart';
import '../services/database_service.dart';
import 'add_expense_screen.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  final String currencySymbol;

  const HomeScreen({
    super.key,
    this.currencySymbol = '€',
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ExpenseWithRelations> _expenses = [];
  List<ExpenseWithRelations> _filteredExpenses = [];
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  Category? _selectedCategoryFilter;
  Account? _selectedAccountFilter;
  DateTime? _selectedDateFilter;
  List<Category> _categories = [];
  List<Account> _accounts = [];

  @override
  void initState() {
    super.initState();
    // Écouter les changements de recherche avec debounce
    _searchController.addListener(_onSearchChanged);
    
    // Ne PAS charger les données immédiatement
    // Laisser l'UI se rendre complètement d'abord
    // Le chargement sera déclenché par le build() via un FutureBuilder implicite
    // ou par l'utilisateur via un refresh
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Charger les données seulement après que tous les widgets soient construits
    // Utiliser un délai pour vraiment laisser l'UI se rendre
    if (_isLoading && _expenses.isEmpty) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          _loadExpenses();
        }
      });
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Timer? _searchDebounce;
  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _applyFilters();
    });
  }

  Future<void> _loadExpenses() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final db = DatabaseService.instance;
      
      // S'assurer que la base de données est initialisée
      await db.database;
      
      // Charger toutes les données en parallèle
      var results = await Future.wait([
        db.getAllExpenses(),
        db.getAllCategories(),
        db.getAllAccounts(),
      ]);

      var expenses = results[0] as List;
      var categories = results[1] as List<Category>;
      var accounts = results[2] as List<Account>;
      
      // Si les catégories ou comptes sont vides, insérer les données par défaut
      if (categories.isEmpty || accounts.isEmpty) {
        // Insérer les données par défaut
        await db.ensureDefaultData();
        
        // Recharger les catégories et comptes
        final retryResults = await Future.wait([
          db.getAllCategories(),
          db.getAllAccounts(),
        ]);
        categories = retryResults[0] as List<Category>;
        accounts = retryResults[1] as List<Account>;
        
        // Recharger aussi les dépenses au cas où
        expenses = await db.getAllExpenses();
      }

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
      
      // Mettre à jour les catégories et comptes pour les filtres
      setState(() {
        _expenses = expensesWithRelations;
        _categories = categories;
        _accounts = accounts;
        _filteredExpenses = expensesWithRelations;
        _isLoading = false;
      });
      
      // Appliquer les filtres après le setState
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _applyFilters();
        }
      });
    } catch (e) {
      if (!mounted) return;
      
      setState(() {
        _expenses = [];
        _filteredExpenses = [];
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

  void _applyFilters() {
    if (!mounted) return;
    
    // Pré-calculer les valeurs de filtrage pour éviter les recalculs
    final searchLower = _searchController.text.isNotEmpty
        ? _searchController.text.toLowerCase()
        : null;
    final selectedCategoryId = _selectedCategoryFilter?.id;
    final selectedAccountId = _selectedAccountFilter?.id;
    final filterDate = _selectedDateFilter != null
        ? DateTime(
            _selectedDateFilter!.year,
            _selectedDateFilter!.month,
            _selectedDateFilter!.day,
          )
        : null;

    final filtered = <ExpenseWithRelations>[];
    
    for (final expense in _expenses) {
      // Filtre par recherche
      if (searchLower != null) {
        final matchesSearch =
            expense.categoryName.toLowerCase().contains(searchLower) ||
            (expense.description?.toLowerCase().contains(searchLower) ?? false) ||
            expense.accountName.toLowerCase().contains(searchLower);
        if (!matchesSearch) continue;
      }

      // Filtre par catégorie
      if (selectedCategoryId != null) {
        if (expense.category.id != selectedCategoryId) continue;
      }

      // Filtre par compte
      if (selectedAccountId != null) {
        if (expense.account.id != selectedAccountId) continue;
      }

      // Filtre par date (comparaison directe sans créer de nouveaux objets)
      if (filterDate != null) {
        final expenseDate = expense.date;
        if (expenseDate.year != filterDate.year ||
            expenseDate.month != filterDate.month ||
            expenseDate.day != filterDate.day) {
          continue;
        }
      }

      filtered.add(expense);
    }

    if (mounted) {
      setState(() {
        _filteredExpenses = filtered;
      });
    }
  }

  Future<void> _deleteExpense(int index) async {
    final expense = _filteredExpenses[index].expense;
    if (expense.id != null) {
      await DatabaseService.instance.deleteExpense(expense.id!);
      await _loadExpenses();
    }
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Filtres',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  TextButton(
                    onPressed: () {
                      setModalState(() {
                        _selectedCategoryFilter = null;
                        _selectedAccountFilter = null;
                        _selectedDateFilter = null;
                      });
                      _applyFilters();
                      Navigator.pop(context);
                    },
                    child: const Text('Réinitialiser'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Catégorie',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final isSelected =
                        _selectedCategoryFilter?.id == category.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text('${category.icon} ${category.name}'),
                        selected: isSelected,
                        onSelected: (selected) {
                          setModalState(() {
                            _selectedCategoryFilter = selected
                                ? category
                                : null;
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Compte',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _accounts.length,
                  itemBuilder: (context, index) {
                    final account = _accounts[index];
                    final isSelected = _selectedAccountFilter?.id == account.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text('${account.icon} ${account.name}'),
                        selected: isSelected,
                        onSelected: (selected) {
                          setModalState(() {
                            _selectedAccountFilter = selected ? account : null;
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              const Text('Date', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              ListTile(
                title: Text(
                  _selectedDateFilter != null
                      ? DateFormat(
                          'dd MMMM yyyy',
                          'fr',
                        ).format(_selectedDateFilter!)
                      : 'Sélectionner une date',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _selectedDateFilter ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (date != null) {
                    setModalState(() {
                      _selectedDateFilter = date;
                    });
                  }
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    _applyFilters();
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Appliquer les filtres'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasActiveFilters =
        _selectedCategoryFilter != null ||
        _selectedAccountFilter != null ||
        _selectedDateFilter != null;

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ?               TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Rechercher...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                ),
              )
            : const Text('Mes Dépenses'),
        actions: [
          if (_isSearching)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _isSearching = false;
                  _searchController.clear();
                  _applyFilters();
                });
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = true;
                });
              },
            ),
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.filter_list),
                if (hasActiveFilters)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: _showFilterBottomSheet,
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadExpenses),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 24),
                  Text(
                    'Chargement...',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                ExpenseSummary(
                  expenses: _filteredExpenses,
                  currencySymbol: widget.currencySymbol,
                ),
                if (hasActiveFilters || _searchController.text.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: AppTheme.backgroundColor,
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${_filteredExpenses.length} dépense(s) trouvée(s)',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _filteredExpenses.isEmpty
                      ? _buildEmptyState()
                      : RefreshIndicator(
                          onRefresh: _loadExpenses,
                          child: ListView.builder(
                            itemCount: _filteredExpenses.length,
                            itemBuilder: (context, index) {
                              return ExpenseCard(
                                expenseWithRelations: _filteredExpenses[index],
                                currencySymbol: widget.currencySymbol,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => AddExpenseScreen(
                                        expense: _filteredExpenses[index].expense,
                                        currencySymbol: widget.currencySymbol,
                                      ),
                                    ),
                                  ).then((value) {
                                    if (value != null) {
                                      _loadExpenses();
                                    }
                                  });
                                },
                                onDelete: () => _deleteExpense(index),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddExpenseScreen(
                currencySymbol: widget.currencySymbol,
              ),
            ),
          );
          if (result != null) {
            await _loadExpenses();
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Ajouter'),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 80,
            color: AppTheme.textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            _searchController.text.isNotEmpty ||
                    _selectedCategoryFilter != null ||
                    _selectedAccountFilter != null ||
                    _selectedDateFilter != null
                ? 'Aucun résultat'
                : 'Aucune dépense',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchController.text.isNotEmpty ||
                    _selectedCategoryFilter != null ||
                    _selectedAccountFilter != null ||
                    _selectedDateFilter != null
                ? 'Essayez de modifier vos filtres'
                : 'Appuyez sur le bouton + pour ajouter',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
