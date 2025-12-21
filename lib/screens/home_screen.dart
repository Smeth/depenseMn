import 'dart:async';
import 'package:flutter/material.dart';
import '../models/expense_with_relations.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../models/budget.dart';
import '../widgets/expense_card.dart';
import '../widgets/expense_summary.dart';
import '../theme/app_theme.dart';
import '../services/database_service.dart';
import '../utils/currency_utils.dart';
import 'add_expense_screen.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  final String currencySymbol;
  final ValueChanged<bool>? onBudgetExceededChanged;

  const HomeScreen({
    super.key,
    this.currencySymbol = '€',
    this.onBudgetExceededChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ExpenseWithRelations> _expenses = [];
  List<ExpenseWithRelations> _filteredExpenses = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Category? _selectedCategoryFilter;
  Account? _selectedAccountFilter;
  DateTime? _selectedDateFilter;
  List<Category> _categories = [];
  List<Account> _accounts = [];
  List<Budget> _budgets = [];
  String _sortBy = 'date'; // 'date', 'amount', 'category'
  bool _sortDescending = true;
  bool _compactMode = false;
  int _currentBudgetPage = 0;
  PageController? _budgetPageController;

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
    _searchFocusNode.dispose();
    _budgetPageController?.dispose();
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
        db.getAllBudgets(),
      ]);

      var expenses = results[0] as List;
      var categories = results[1] as List<Category>;
      var accounts = results[2] as List<Account>;
      var budgets = results[3] as List<Budget>;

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
      final currentCurrencyIso = CurrencyUtils.getIsoCode(
        widget.currencySymbol,
      );
      for (var expense in expenses) {
        // Filtrer par devise courante (code ISO) pour éviter de mélanger les devises
        if (expense.currencyCode != currentCurrencyIso) {
          continue;
        }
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
      // Réinitialiser le PageController des budgets si nécessaire
      if (_budgetPageController != null && _budgetPageController!.hasClients) {
        _budgetPageController!.dispose();
        _budgetPageController = null;
      }

      setState(() {
        _expenses = expensesWithRelations;
        _categories = categories;
        _accounts = accounts;
        _budgets = budgets;
        _currentBudgetPage = 0;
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
      // Filtre par recherche (amélioré : montant, compte, catégorie, description)
      if (searchLower != null) {
        final matchesSearch =
            expense.categoryName.toLowerCase().contains(searchLower) ||
            (expense.description?.toLowerCase().contains(searchLower) ??
                false) ||
            expense.accountName.toLowerCase().contains(searchLower) ||
            expense.amount.toString().contains(searchLower) ||
            expense.amount.toStringAsFixed(2).contains(searchLower);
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

    // Appliquer le tri
    filtered.sort((a, b) {
      int comparison = 0;
      switch (_sortBy) {
        case 'amount':
          comparison = a.amount.compareTo(b.amount);
          break;
        case 'category':
          comparison = a.categoryName.compareTo(b.categoryName);
          break;
        case 'date':
        default:
          comparison = a.date.compareTo(b.date);
          break;
      }
      return _sortDescending ? -comparison : comparison;
    });

    if (mounted) {
      setState(() {
        _filteredExpenses = filtered;
      });
    }
  }

  void _showSortDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Trier par'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              title: const Text('Date'),
              value: 'date',
              groupValue: _sortBy,
              onChanged: (value) {
                setState(() => _sortBy = value!);
                Navigator.pop(context);
                _applyFilters();
              },
            ),
            RadioListTile<String>(
              title: const Text('Montant'),
              value: 'amount',
              groupValue: _sortBy,
              onChanged: (value) {
                setState(() => _sortBy = value!);
                Navigator.pop(context);
                _applyFilters();
              },
            ),
            RadioListTile<String>(
              title: const Text('Catégorie'),
              value: 'category',
              groupValue: _sortBy,
              onChanged: (value) {
                setState(() => _sortBy = value!);
                Navigator.pop(context);
                _applyFilters();
              },
            ),
            const Divider(),
            SwitchListTile(
              title: const Text('Ordre décroissant'),
              value: _sortDescending,
              onChanged: (value) {
                setState(() => _sortDescending = value);
                Navigator.pop(context);
                _applyFilters();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteExpense(int index) async {
    final expense = _filteredExpenses[index].expense;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text(
          'Voulez-vous vraiment supprimer cette dépense de ${expense.amount.toStringAsFixed(2)} ${CurrencyUtils.getDisplaySymbol(expense.currencyCode)} ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed == true && expense.id != null) {
      await DatabaseService.instance.deleteExpense(expense.id!);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Dépense supprimée')));
        await _loadExpenses();
      }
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
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: const Text('Mes Dépenses'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // Ouvrir le focus sur la barre de recherche sticky
              setState(() {});
              _searchFocusNode.requestFocus();
            },
            tooltip: 'Rechercher',
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _applyFilters();
                });
                _searchFocusNode.unfocus();
              },
            ),
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: _showSortDialog,
            tooltip: 'Trier',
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
          IconButton(
            icon: Icon(_compactMode ? Icons.view_agenda : Icons.view_list),
            onPressed: () {
              setState(() => _compactMode = !_compactMode);
            },
            tooltip: _compactMode ? 'Mode normal' : 'Mode compact',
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
          : RefreshIndicator(
              onRefresh: _loadExpenses,
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                ),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    // Search header (sticky)
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _SimpleSliverDelegate(
                        minExtent: 64,
                        maxExtent: 64,
                        child: Container(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: TextField(
                            controller: _searchController,
                            focusNode: _searchFocusNode,
                            textInputAction: TextInputAction.search,
                            onChanged: (_) => _applyFilters(),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: 'Rechercher...',
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close),
                                      onPressed: () {
                                        _searchController.clear();
                                        _applyFilters();
                                        _searchFocusNode.unfocus();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Summary
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: ExpenseSummary(
                          expenses: _filteredExpenses,
                          currencySymbol: widget.currencySymbol,
                        ),
                      ),
                    ),

                    if (_budgets.isNotEmpty)
                      SliverToBoxAdapter(child: _buildBudgetBanner()),

                    if (hasActiveFilters || _searchController.text.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Container(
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
                      ),

                    // List of expenses
                    if (_filteredExpenses.isEmpty)
                      SliverFillRemaining(child: _buildEmptyState())
                    else
                      SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          return ExpenseCard(
                            expenseWithRelations: _filteredExpenses[index],
                            currencySymbol: widget.currencySymbol,
                            compact: _compactMode,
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
                        }, childCount: _filteredExpenses.length),
                      ),
                  ],
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  AddExpenseScreen(currencySymbol: widget.currencySymbol),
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

  double _calculateBudgetSpent(Budget budget) {
    double spent = 0;
    for (final e in _expenses) {
      final d = e.date;
      final inRange =
          (d.isAfter(budget.startDate) || _isSameDay(d, budget.startDate)) &&
          (d.isBefore(budget.endDate) || _isSameDay(d, budget.endDate));
      final matchCat =
          budget.categoryId == null ||
          budget.categoryId == e.expense.categoryId;
      if (inRange && matchCat) {
        spent += e.amount;
      }
    }
    return spent;
  }

  String _getBudgetCategoryName(Budget budget) {
    if (budget.categoryId == null) {
      return 'Budget global';
    }
    try {
      final category = _categories.firstWhere(
        (c) => c.id == budget.categoryId,
        orElse: () => Category(
          id: budget.categoryId!,
          name: 'Catégorie inconnue',
          icon: '❓',
          color: '#000000',
        ),
      );
      return category.name;
    } catch (e) {
      return 'Catégorie inconnue';
    }
  }

  Widget _buildBudgetBanner() {
    // Ne pas afficher si les données ne sont pas encore chargées
    if (_isLoading || _budgets.isEmpty || !mounted) {
      if (mounted) {
        widget.onBudgetExceededChanged?.call(false);
      }
      return const SizedBox.shrink();
    }

    final today = DateTime.now();
    final currentCurrencyIso = CurrencyUtils.getIsoCode(widget.currencySymbol);
    final activeBudgets = _budgets.where((b) {
      if (b.currencyCode != currentCurrencyIso) return false;
      return (b.startDate.isBefore(today) || _isSameDay(b.startDate, today)) &&
          (b.endDate.isAfter(today) || _isSameDay(b.endDate, today));
    }).toList();

    if (activeBudgets.isEmpty) {
      // Aucun budget actif : notifier le parent qu'il n'y a pas de dépassement
      if (mounted) {
        widget.onBudgetExceededChanged?.call(false);
      }
      return const SizedBox.shrink();
    }

    // Trier par date de fin (plus urgent en premier)
    activeBudgets.sort((a, b) => a.endDate.compareTo(b.endDate));

    // Vérifier s'il y a au moins un budget dépassé
    bool hasExceededBudget = false;
    for (final budget in activeBudgets) {
      if (!mounted) break;
      final spent = _calculateBudgetSpent(budget);
      if (spent > budget.amount) {
        hasExceededBudget = true;
        break;
      }
    }
    if (mounted) {
      widget.onBudgetExceededChanged?.call(hasExceededBudget);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Budgets actifs',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (activeBudgets.length > 1)
                  Text(
                    '${_currentBudgetPage + 1} / ${activeBudgets.length}',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 120,
            child: PageView.builder(
              controller: _budgetPageController ??= PageController(
                initialPage: 0,
              ),
              onPageChanged: (index) {
                if (mounted) {
                  setState(() => _currentBudgetPage = index);
                }
              },
              itemCount: activeBudgets.length,
              itemBuilder: (context, index) {
                final budget = activeBudgets[index];
                final spent = _calculateBudgetSpent(budget);
                // Protection contre division par zéro
                if (budget.amount <= 0) {
                  return const SizedBox.shrink();
                }
                final progress = (spent / budget.amount).clamp(0, 2.0);
                final exceeded = spent > budget.amount;
                final categoryName = _getBudgetCategoryName(budget);
                final percentage = ((spent / budget.amount) * 100).clamp(
                  0,
                  200,
                );

                // Récupérer l'icône de la catégorie si disponible
                String categoryIcon = '💰';
                if (budget.categoryId != null) {
                  try {
                    final category = _categories.firstWhere(
                      (c) => c.id == budget.categoryId,
                      orElse: () => Category(
                        id: budget.categoryId!,
                        name: '',
                        icon: '💰',
                        color: '#000000',
                      ),
                    );
                    categoryIcon = category.icon;
                  } catch (_) {
                    // Garder l'icône par défaut
                  }
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: exceeded
                          ? Colors.red.withOpacity(0.08)
                          : AppTheme.primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: exceeded
                            ? Colors.red.withOpacity(0.4)
                            : AppTheme.primaryColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Icône de la catégorie
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: exceeded
                                    ? Colors.red.withOpacity(0.1)
                                    : AppTheme.primaryColor.withValues(
                                        alpha: 0.1,
                                      ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  categoryIcon,
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    categoryName,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: exceeded
                                    ? Colors.red.withOpacity(0.2)
                                    : AppTheme.primaryColor.withValues(
                                        alpha: 0.2,
                                      ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                exceeded
                                    ? 'Dépassé'
                                    : '${percentage.toStringAsFixed(0)}%',
                                style: TextStyle(
                                  color: exceeded
                                      ? Colors.red
                                      : AppTheme.primaryColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${spent.toStringAsFixed(0)} / ${budget.amount.toStringAsFixed(0)} ${CurrencyUtils.getDisplaySymbol(budget.currencyCode)}',
                                style: TextStyle(
                                  color: exceeded
                                      ? Colors.red
                                      : AppTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Text(
                              exceeded
                                  ? 'Dépassé'
                                  : 'Jusqu\'au ${DateFormat('dd/MM', 'fr').format(budget.endDate)}',
                              style: TextStyle(
                                color: exceeded
                                    ? Colors.red
                                    : AppTheme.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress > 1 ? 1 : progress.toDouble(),
                            minHeight: 6,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              exceeded ? Colors.red : AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // Indicateurs de page (dots)
          if (activeBudgets.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  activeBudgets.length,
                  (index) => Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _currentBudgetPage == index
                          ? AppTheme.primaryColor
                          : AppTheme.primaryColor.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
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

class _SimpleSliverDelegate extends SliverPersistentHeaderDelegate {
  final double minExtentValue;
  final double maxExtentValue;
  final Widget child;

  _SimpleSliverDelegate({
    required double minExtent,
    required double maxExtent,
    required this.child,
  }) : minExtentValue = minExtent,
       maxExtentValue = maxExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => maxExtentValue;

  @override
  double get minExtent => minExtentValue;

  @override
  bool shouldRebuild(covariant _SimpleSliverDelegate oldDelegate) {
    return oldDelegate.child != child ||
        oldDelegate.minExtentValue != minExtentValue ||
        oldDelegate.maxExtentValue != maxExtentValue;
  }
}
