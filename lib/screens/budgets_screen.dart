import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../services/database_service.dart';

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
    if (!mounted) return;
    setState(() {
      _budgets = data[0] as List<Budget>;
      _categories = data[1] as List<Category>;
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
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Montant (${widget.currencySymbol})',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: period,
                      decoration: const InputDecoration(labelText: 'Période'),
                      items: const [
                        DropdownMenuItem(value: 'monthly', child: Text('Mensuel')),
                        DropdownMenuItem(value: 'weekly', child: Text('Hebdomadaire')),
                      ],
                      onChanged: (v) => setModalState(() => period = v ?? 'monthly'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      value: categoryId,
                      decoration: const InputDecoration(labelText: 'Catégorie (optionnel)'),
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
                    const SizedBox(height: 12),
                    _DateRow(
                      label: 'Début',
                      date: startDate,
                      onPick: (d) => setModalState(() => startDate = d),
                    ),
                    const SizedBox(height: 8),
                    _DateRow(
                      label: 'Fin',
                      date: endDate,
                      onPick: (d) => setModalState(() => endDate = d),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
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
                padding: const EdgeInsets.all(12),
                itemCount: _budgets.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final budget = _budgets[index];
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
                  return Card(
                    child: ListTile(
                      title: Text(
                        '${budget.amount.toStringAsFixed(2)} ${widget.currencySymbol} • $periodLabel',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text('Catégorie : ${category.name}'),
                          Text('Du ${df.format(budget.startDate)} au ${df.format(budget.endDate)}'),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showBudgetDialog(budget: budget),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteBudget(budget),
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
        Expanded(child: Text('$label : ${df.format(date)}')),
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

