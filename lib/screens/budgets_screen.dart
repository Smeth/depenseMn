import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../services/database_service.dart';
import '../utils/currency_utils.dart';

class BudgetsScreen extends StatefulWidget {
  final String currencySymbol;

  const BudgetsScreen({
    super.key,
    this.currencySymbol = '€',
  });

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  List<Budget> _budgets = [];
  List<Category> _categories = [];
  final Map<int, double> _spentByBudget = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final db = DatabaseService.instance;
    await db.database;
    await db.ensureDefaultData();
    final data = await Future.wait([
      db.getAllBudgets(),
      db.getAllCategories(),
    ]);
    final budgets = data[0] as List<Budget>;
    final categories = data[1] as List<Category>;

    // Calculer les dépenses pour chaque budget
    final futures = <Future<double>>[];
    for (final b in budgets) {
      futures.add(
        db.getExpensesTotal(
          startDate: b.startDate,
          endDate: b.endDate,
          categoryId: b.categoryId,
          currencyCode: b.currencyCode,
        ),
      );
    }
    final spent = await Future.wait(futures);
    if (!mounted) return;

    if (!mounted) return;
    setState(() {
      _budgets = budgets;
      _categories = categories;
      _spentByBudget
        ..clear()
        ..addEntries(
          List.generate(budgets.length, (i) => MapEntry(budgets[i].id!, spent[i])),
        );
      _loading = false;
    });
  }

  Future<void> _showBudgetDialog({Budget? budget}) async {
    final amountController = TextEditingController(
      text: budget?.amount.toString() ?? '',
    );
    String period = budget?.period ?? 'monthly';
    int? categoryId = budget?.categoryId;
    DateTime startDate = budget?.startDate ?? DateTime.now();
    DateTime endDate = budget?.endDate ?? DateTime.now().add(const Duration(days: 30));

    await showDialog(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: Text(budget == null ? 'Nouveau budget' : 'Modifier le budget'),
              contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Montant (${CurrencyUtils.getDisplaySymbol(CurrencyUtils.getIsoCode(widget.currencySymbol))})',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      ),
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      value: period,
                      decoration: const InputDecoration(
                        labelText: 'Période',
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'monthly', child: Text('Mensuel')),
                        DropdownMenuItem(value: 'weekly', child: Text('Hebdomadaire')),
                      ],
                      onChanged: (v) => setModalState(() => period = v ?? 'monthly'),
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<int?>(
                      value: categoryId,
                      decoration: const InputDecoration(
                        labelText: 'Catégorie (optionnel)',
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Budget global'),
                        ),
                        ..._categories.map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setModalState(() => categoryId = v),
                    ),
                    const SizedBox(height: 20),
                    _DateRow(
                      label: 'Début',
                      date: startDate,
                      onPick: (d) => setModalState(() => startDate = d),
                    ),
                    const SizedBox(height: 16),
                    _DateRow(
                      label: 'Fin',
                      date: endDate,
                      onPick: (d) => setModalState(() => endDate = d),
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final amount = double.tryParse(amountController.text.trim());
                    if (amount == null || amount <= 0) return;
                    final newBudget = Budget(
                      id: budget?.id,
                      amount: amount,
                      period: period,
                      categoryId: categoryId,
                      startDate: startDate,
                      endDate: endDate,
                      currencyCode: budget?.currencyCode ?? CurrencyUtils.getIsoCode(widget.currencySymbol),
                    );
                    final db = DatabaseService.instance;
                    if (budget == null) {
                      await db.insertBudget(newBudget);
                    } else {
                      await db.updateBudget(newBudget);
                    }
                    if (mounted) {
                      Navigator.pop(context);
                      _loadData();
                    }
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteBudget(Budget budget) async {
    final db = DatabaseService.instance;
    await db.deleteBudget(budget.id!);
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showBudgetDialog(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _budgets.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final budget = _budgets[index];
                  final spent = _spentByBudget[budget.id] ?? 0.0;
                  final category = _categories.firstWhere(
                    (c) => c.id == budget.categoryId,
                    orElse: () => Category(
                      id: null,
                      name: 'Global',
                      icon: '🌐',
                      color: '#cccccc',
                      isDefault: false,
                    ),
                  );
                  final periodLabel = budget.period == 'weekly' ? 'Hebdomadaire' : 'Mensuel';
                  final df = DateFormat('dd MMM yyyy', 'fr');
                  final progress = (spent / budget.amount).clamp(0, 2.0);
                  final exceeded = spent > budget.amount;
                  return Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${budget.amount.toStringAsFixed(2)} ${CurrencyUtils.getDisplaySymbol(budget.currencyCode)} • $periodLabel',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 22),
                                    onPressed: () => _showBudgetDialog(budget: budget),
                                    padding: const EdgeInsets.all(8),
                                    constraints: const BoxConstraints(),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 22),
                                    onPressed: () => _deleteBudget(budget),
                                    padding: const EdgeInsets.all(8),
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              )
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Catégorie : ${category.name}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Du ${df.format(budget.startDate)} au ${df.format(budget.endDate)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Dépensé : ${spent.toStringAsFixed(2)} ${CurrencyUtils.getDisplaySymbol(budget.currencyCode)}',
                                style: TextStyle(
                                  color: exceeded ? Colors.red : Colors.grey.shade800,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                exceeded
                                    ? 'Dépassé'
                                    : '${(progress * 100).clamp(0, 200).toStringAsFixed(0)}%',
                                style: TextStyle(
                                  color: exceeded ? Colors.red : Colors.grey.shade800,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress > 1 ? 1 : progress.toDouble(),
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                exceeded ? Colors.red : Theme.of(context).colorScheme.primary,
                              ),
                              minHeight: 8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _DateRow extends StatelessWidget {
  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onPick;

  const _DateRow({
    required this.label,
    required this.date,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd MMM yyyy', 'fr');
    return Row(
      children: [
        Expanded(
          child: Text(
            '$label : ${df.format(date)}',
            style: const TextStyle(fontSize: 16),
          ),
        ),
        const SizedBox(width: 12),
        TextButton(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
            );
            if (picked != null) onPick(picked);
          },
          child: const Text('Choisir'),
        ),
      ],
    );
  }
}

