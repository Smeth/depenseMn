import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/expense.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../widgets/category_chip.dart';
import '../widgets/account_chip.dart';
import '../theme/app_theme.dart';
import '../services/database_service.dart';
import '../utils/currency_utils.dart';
import 'package:intl/intl.dart';

class AddExpenseScreen extends StatefulWidget {
  final Expense? expense;
  final String currencySymbol;

  const AddExpenseScreen({super.key, this.expense, this.currencySymbol = '€'});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountFocus = FocusNode();

  DateTime _selectedDate = DateTime.now();
  Category? _selectedCategory;
  Account? _selectedAccount;

  List<Category> _categories = [];
  List<Account> _accounts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Différer le chargement après le premier frame pour éviter de bloquer l'UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    try {
      final db = DatabaseService.instance;

      // S'assurer que la base de données est initialisée et que les données par défaut sont présentes
      await db.database;
      await db.ensureDefaultData();

      final categories = await db.getAllCategories();
      final accounts = await db.getAllAccounts();

      setState(() {
        _categories = categories;
        _accounts = accounts;

        if (widget.expense != null) {
          _amountController.text = widget.expense!.amount.toString();
          _descriptionController.text = widget.expense!.description ?? '';
          _selectedDate = widget.expense!.date;
          // ajuster la devise affichée si nécessaire
          if (widget.expense!.currencyCode.isNotEmpty) {
            // ici on n'affiche que le symbole fourni par le parent, la devise stockée sert au calcul
          }

          // Charger la catégorie et le compte depuis la base de données
          db.getCategory(widget.expense!.categoryId).then((category) {
            if (category != null && mounted) {
              setState(() => _selectedCategory = category);
            }
          });
          db.getAccount(widget.expense!.accountId).then((account) {
            if (account != null && mounted) {
              setState(() => _selectedAccount = account);
            }
          });
        } else {
          // Sélectionner par défaut la première catégorie et le premier compte
          if (categories.isNotEmpty) {
            _selectedCategory = categories.first;
          }
          if (accounts.isNotEmpty) {
            _selectedAccount = accounts.first;
          }
        }

        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _categories = [];
        _accounts = [];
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

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedCategory == null || _selectedAccount == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veuillez sélectionner une catégorie et un compte'),
          ),
        );
        return;
      }

      double? amount;
      try {
        amount = double.parse(_amountController.text.replaceAll(',', '.'));
      } catch (_) {}

      if (amount == null || amount <= 0) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Montant invalide')));
        _amountFocus.requestFocus();
        return;
      }

      final expense = Expense(
        id: widget.expense?.id,
        amount: amount,
        categoryId: _selectedCategory!.id!,
        accountId: _selectedAccount!.id!,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        date: _selectedDate,
        createdAt: widget.expense?.createdAt ?? DateTime.now(),
        currencyCode: CurrencyUtils.getIsoCode(widget.currencySymbol),
      );

      try {
        final db = DatabaseService.instance;
        if (widget.expense == null) {
          await db.insertExpense(expense);
        } else {
          await db.updateExpense(expense);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.expense == null
                    ? 'Dépense enregistrée avec succès'
                    : 'Dépense modifiée avec succès',
              ),
              backgroundColor: Colors.green,
              action: SnackBarAction(
                label: 'Dupliquer',
                textColor: Colors.white,
                onPressed: () {
                  // Réinitialiser le formulaire pour une nouvelle dépense similaire
                  if (amount != null) {
                    _amountController.text = amount.toStringAsFixed(2);
                    _descriptionController.clear();
                    _selectedDate = DateTime.now();
                    // Garder catégorie et compte
                  }
                },
              ),
            ),
          );
          Navigator.pop(context, expense);
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l’enregistrement : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _addAmount(double value) {
    if (!mounted) return;

    final text = _amountController.text.trim();
    final current =
        double.tryParse(text.replaceAll(',', '.').replaceAll(' ', '')) ?? 0.0;
    final newValue = current + value;

    // Formater avec 2 décimales si c'est un entier, sinon garder les décimales
    final formattedValue = newValue == newValue.roundToDouble()
        ? newValue.toStringAsFixed(0)
        : newValue.toStringAsFixed(2);

    _amountController.text = formattedValue;
    _amountController.selection = TextSelection.fromPosition(
      TextPosition(offset: _amountController.text.length),
    );

    // Demander le focus seulement si le widget est monté
    if (mounted && _amountFocus.canRequestFocus) {
      _amountFocus.requestFocus();
    }
  }

  Widget _buildAmountShortcuts() {
    final isoCode = CurrencyUtils.getIsoCode(widget.currencySymbol);
    List<Map<String, dynamic>> shortcuts;

    // Raccourcis intelligents selon la devise
    if (isoCode == 'XOF') {
      // CFA : valeurs élevées
      shortcuts = [
        {'label': '+1 000', 'value': 1000},
        {'label': '+2 000', 'value': 2000},
        {'label': '+5 000', 'value': 5000},
        {'label': '+10 000', 'value': 10000},
      ];
    } else if (isoCode == 'EUR' || isoCode == 'USD') {
      // EUR/USD : valeurs plus petites
      shortcuts = [
        {'label': '+10', 'value': 10},
        {'label': '+25', 'value': 25},
        {'label': '+50', 'value': 50},
        {'label': '+100', 'value': 100},
      ];
    } else {
      // Par défaut
      shortcuts = [
        {'label': '+100', 'value': 100},
        {'label': '+500', 'value': 500},
        {'label': '+1 000', 'value': 1000},
        {'label': '+5 000', 'value': 5000},
      ];
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...shortcuts.map(
          (s) => _AmountShortcut(
            label: s['label'] as String,
            onTap: () => _addAmount((s['value'] as num).toDouble()),
          ),
        ),
        _AmountShortcut(
          label: 'Tout effacer',
          isSecondary: true,
          onTap: () => _amountController.clear(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.expense == null ? 'Nouvelle dépense' : 'Modifier dépense',
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.expense == null ? 'Nouvelle dépense' : 'Modifier dépense',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAmountShortcuts(),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                focusNode: _amountFocus,
                decoration: InputDecoration(
                  labelText: 'Montant',
                  hintText: '0.00',
                  prefixText: '${widget.currencySymbol} ',
                  prefixIcon: widget.currencySymbol == '€'
                      ? const Icon(Icons.euro)
                      : null,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez entrer un montant';
                  }
                  if (double.tryParse(value) == null ||
                      double.parse(value) <= 0) {
                    return 'Montant invalide';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _selectDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    prefixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(
                    DateFormat('dd MMMM yyyy', 'fr').format(_selectedDate),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Catégorie',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index < _categories.length - 1 ? 12 : 0,
                      ),
                      child: CategoryChip(
                        category: category,
                        isSelected: _selectedCategory?.id == category.id,
                        onTap: () {
                          setState(() {
                            _selectedCategory = category;
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Compte',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _accounts.length,
                  itemBuilder: (context, index) {
                    final account = _accounts[index];
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index < _accounts.length - 1 ? 12 : 0,
                      ),
                      child: AccountChip(
                        account: account,
                        isSelected: _selectedAccount?.id == account.id,
                        onTap: () {
                          setState(() {
                            _selectedAccount = account;
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description (optionnel)',
                  hintText: 'Ajoutez des détails...',
                  prefixIcon: Icon(Icons.description),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Enregistrer',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmountShortcut extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isSecondary;

  const _AmountShortcut({
    required this.label,
    required this.onTap,
    this.isSecondary = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSecondary
              ? Colors.grey.shade200
              : Theme.of(context).colorScheme.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSecondary
                ? Colors.grey.shade300
                : Theme.of(context).colorScheme.primary.withOpacity(0.3),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: isSecondary
                ? Colors.grey.shade700
                : Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
