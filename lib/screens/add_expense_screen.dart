import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/expense.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../widgets/category_chip.dart';
import '../widgets/account_chip.dart';
import '../theme/app_theme.dart';
import '../services/database_service.dart';
import 'package:intl/intl.dart';

class AddExpenseScreen extends StatefulWidget {
  final Expense? expense;
  final String currencySymbol;

  const AddExpenseScreen({
    super.key,
    this.expense,
    this.currencySymbol = '€',
  });

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  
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

      final expense = Expense(
        id: widget.expense?.id,
        amount: double.parse(_amountController.text),
        categoryId: _selectedCategory!.id!,
        accountId: _selectedAccount!.id!,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        date: _selectedDate,
        createdAt: widget.expense?.createdAt ?? DateTime.now(),
      );

      final db = DatabaseService.instance;
      if (widget.expense == null) {
        await db.insertExpense(expense);
      } else {
        await db.updateExpense(expense);
      }

      if (mounted) {
        Navigator.pop(context, expense);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.expense == null ? 'Nouvelle dépense' : 'Modifier dépense'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.expense == null ? 'Nouvelle dépense' : 'Modifier dépense'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _amountController,
                decoration: InputDecoration(
                  labelText: 'Montant',
                  hintText: '0.00',
                  prefixText: '${widget.currencySymbol} ',
                  prefixIcon: widget.currencySymbol == '€'
                      ? const Icon(Icons.euro)
                      : null,
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez entrer un montant';
                  }
                  if (double.tryParse(value) == null || double.parse(value) <= 0) {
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
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: _categories.map((category) {
                  return CategoryChip(
                    category: category,
                    isSelected: _selectedCategory?.id == category.id,
                    onTap: () {
                      setState(() {
                        _selectedCategory = category;
                      });
                    },
                  );
                }).toList(),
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
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: _accounts.map((account) {
                  return AccountChip(
                    account: account,
                    isSelected: _selectedAccount?.id == account.id,
                    onTap: () {
                      setState(() {
                        _selectedAccount = account;
                      });
                    },
                  );
                }).toList(),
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
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
