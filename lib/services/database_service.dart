import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/account.dart';
import '../models/category.dart';
import '../models/expense.dart';
import '../models/budget.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  DatabaseService._init();

  Future<Database> get database async {
    if (kIsWeb) {
      throw UnsupportedError(
        'sqflite does not support web platform. Please use a mobile device or desktop.',
      );
    }
    if (_database != null) return _database!;
    _database = await _initDB('expenses.db');
    return _database!;
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Ajouter la devise aux dépenses
      await db.execute(
        "ALTER TABLE expenses ADD COLUMN currency_code TEXT NOT NULL DEFAULT 'XOF'",
      );
      // Ajouter la devise aux budgets
      await db.execute(
        "ALTER TABLE budgets ADD COLUMN currency_code TEXT NOT NULL DEFAULT 'XOF'",
      );
    }
  }

  Future<Database> _initDB(String filePath) async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, filePath);

      // Utiliser singleInstance pour éviter les conflits
      final db = await openDatabase(
        path,
        version: 2,
        onCreate: _createDB,
        onUpgrade: _upgradeDB,
        singleInstance: true,
      );

      // Ne rien faire ici - l'insertion sera faite lors du premier accès
      return db;
    } catch (e) {
      throw Exception('Failed to initialize database: $e');
    }
  }

  Future<void> _createDB(Database db, int version) async {
    // Créer toutes les tables en une seule transaction pour plus de rapidité
    // Utiliser executeBatch pour plus de performance
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        color TEXT NOT NULL,
        icon TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT NOT NULL,
        color TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        category_id INTEGER NOT NULL,
        account_id INTEGER NOT NULL,
        description TEXT,
        date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'XOF',
        FOREIGN KEY (category_id) REFERENCES categories(id),
        FOREIGN KEY (account_id) REFERENCES accounts(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        period TEXT NOT NULL,
        category_id INTEGER,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'XOF',
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
    ''');

    // NE PAS insérer les données par défaut ici - cela bloque le thread principal
    // L'insertion sera faite de manière asynchrone après l'initialisation
  }

  Future<void> _insertDefaultDataIfNeeded(Database db) async {
    // Éviter les insertions multiples simultanées
    if (_isInsertingDefaultData) return;

    // Vérifier si les données existent déjà
    try {
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM categories',
      );
      if (result.isEmpty) return;

      final categoriesCount = result.first['count'] as int? ?? 0;

      if (categoriesCount == 0) {
        _isInsertingDefaultData = true;
        try {
          // Insérer les données par défaut seulement si la table est vide
          await _insertDefaultData(db);
        } finally {
          _isInsertingDefaultData = false;
        }
      }
    } catch (e) {
      _isInsertingDefaultData = false;
      // Si la table n'existe pas encore ou erreur, l'insertion sera faite plus tard
      // Ignorer l'erreur - les données seront insérées lors du premier accès réel si nécessaire
    }
  }

  // Méthode publique pour forcer l'insertion des données par défaut si nécessaire
  // Utile lors du premier accès aux données
  Future<void> ensureDefaultData() async {
    if (kIsWeb) return;
    try {
      final db = await database;
      await _insertDefaultDataIfNeeded(db);
    } catch (e) {
      // Ignorer les erreurs - réessayer plus tard si nécessaire
    }
  }

  // Variable statique pour éviter les insertions multiples simultanées
  static bool _isInsertingDefaultData = false;

  Future<void> _insertDefaultData(Database db) async {
    // Utiliser une transaction batch pour insérer toutes les données en une seule fois
    // Utiliser une transaction explicite pour plus de performance
    await db.transaction((txn) async {
      // Catégories par défaut
      final defaultCategories = [
        Category(
          name: 'Nourriture',
          icon: '🍔',
          color: '#FF6B6B',
          isDefault: true,
        ),
        Category(
          name: 'Transport',
          icon: '🚗',
          color: '#4ECDC4',
          isDefault: true,
        ),
        Category(
          name: 'Logement',
          icon: '🏠',
          color: '#45B7D1',
          isDefault: true,
        ),
        Category(
          name: 'Shopping',
          icon: '🛍️',
          color: '#FFA07A',
          isDefault: true,
        ),
        Category(name: 'Santé', icon: '🏥', color: '#98D8C8', isDefault: true),
        Category(
          name: 'Divertissement',
          icon: '🎬',
          color: '#F7DC6F',
          isDefault: true,
        ),
        Category(
          name: 'Factures',
          icon: '💳',
          color: '#BB8FCE',
          isDefault: true,
        ),
        Category(name: 'Divers', icon: '💰', color: '#85C1E2', isDefault: true),
      ];

      for (var category in defaultCategories) {
        await txn.insert('categories', category.toMap());
      }

      // Comptes par défaut
      final now = DateTime.now().toIso8601String();
      final defaultAccounts = [
        {
          'name': 'Cash',
          'type': 'Cash',
          'color': '#10B981',
          'icon': '💵',
          'created_at': now,
        },
        {
          'name': 'Salaire',
          'type': 'Mobile Money',
          'color': '#6366F1',
          'icon': '📱',
          'created_at': now,
        },
        {
          'name': 'Mobile Money',
          'type': 'Mobile Money',
          'color': '#F97316',
          'icon': '📱',
          'created_at': now,
        },
        {
          'name': 'Carte bancaire',
          'type': 'Carte',
          'color': '#8B5CF6',
          'icon': '💳',
          'created_at': now,
        },
        {
          'name': 'Compte bancaire',
          'type': 'Banque',
          'color': '#3B82F6',
          'icon': '🏦',
          'created_at': now,
        },
      ];

      for (var account in defaultAccounts) {
        await txn.insert('accounts', account);
      }
    });
  }

  // CRUD pour Accounts
  Future<int> insertAccount(Account account) async {
    final db = await database;
    return await db.insert('accounts', account.toMap());
  }

  Future<List<Account>> getAllAccounts() async {
    final db = await database;
    final maps = await db.query('accounts', orderBy: 'name');
    return maps.map((map) => Account.fromMap(map)).toList();
  }

  Future<Account?> getAccount(int id) async {
    final db = await database;
    final maps = await db.query('accounts', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Account.fromMap(maps.first);
  }

  Future<int> updateAccount(Account account) async {
    final db = await database;
    return await db.update(
      'accounts',
      account.toMap(),
      where: 'id = ?',
      whereArgs: [account.id],
    );
  }

  Future<int> deleteAccount(int id) async {
    final db = await database;
    return await db.delete('accounts', where: 'id = ?', whereArgs: [id]);
  }

  // CRUD pour Categories
  Future<int> insertCategory(Category category) async {
    final db = await database;
    return await db.insert('categories', category.toMap());
  }

  Future<List<Category>> getAllCategories() async {
    final db = await database;
    final maps = await db.query('categories', orderBy: 'name');
    return maps.map((map) => Category.fromMap(map)).toList();
  }

  Future<Category?> getCategory(int id) async {
    final db = await database;
    final maps = await db.query('categories', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Category.fromMap(maps.first);
  }

  Future<int> updateCategory(Category category) async {
    final db = await database;
    return await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<int> deleteCategory(int id) async {
    final db = await database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // CRUD pour Expenses
  Future<int> insertExpense(Expense expense) async {
    final db = await database;
    return await db.insert('expenses', expense.toMap());
  }

  Future<List<Expense>> getAllExpenses() async {
    final db = await database;
    final maps = await db.query('expenses', orderBy: 'date DESC');
    return maps.map((map) => Expense.fromMap(map)).toList();
  }

  Future<Expense?> getExpense(int id) async {
    final db = await database;
    final maps = await db.query('expenses', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Expense.fromMap(maps.first);
  }

  Future<int> updateExpense(Expense expense) async {
    final db = await database;
    return await db.update(
      'expenses',
      expense.toMap(),
      where: 'id = ?',
      whereArgs: [expense.id],
    );
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    return await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  // CRUD pour Budgets
  Future<int> insertBudget(Budget budget) async {
    final db = await database;
    return await db.insert('budgets', budget.toMap());
  }

  Future<List<Budget>> getAllBudgets() async {
    final db = await database;
    final maps = await db.query('budgets', orderBy: 'start_date DESC');
    return maps.map((map) => Budget.fromMap(map)).toList();
  }

  Future<Budget?> getBudget(int id) async {
    final db = await database;
    final maps = await db.query('budgets', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Budget.fromMap(maps.first);
  }

  Future<int> updateBudget(Budget budget) async {
    final db = await database;
    return await db.update(
      'budgets',
      budget.toMap(),
      where: 'id = ?',
      whereArgs: [budget.id],
    );
  }

  Future<int> deleteBudget(int id) async {
    final db = await database;
    return await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> resetAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('expenses');
      await txn.delete('budgets');
      await txn.delete('categories');
      await txn.delete('accounts');
    });
    await ensureDefaultData();
  }

  Future<double> getExpensesTotal({
    DateTime? startDate,
    DateTime? endDate,
    int? categoryId,
    String? currencyCode,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];

    if (startDate != null) {
      where.add('date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      where.add('date <= ?');
      args.add(endDate.toIso8601String());
    }
    if (categoryId != null) {
      where.add('category_id = ?');
      args.add(categoryId);
    }
    if (currencyCode != null) {
      where.add('currency_code = ?');
      args.add(currencyCode);
    }

    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM expenses'
      '${where.isNotEmpty ? ' WHERE ${where.join(' AND ')}' : ''}',
      args,
    );
    final value = result.first['total'];
    if (value == null) return 0.0;
    if (value is int) return value.toDouble();
    return value as double;
  }

  // Méthodes utilitaires
  Future<List<Expense>> getExpensesByCategory(int categoryId) async {
    final db = await database;
    final maps = await db.query(
      'expenses',
      where: 'category_id = ?',
      whereArgs: [categoryId],
      orderBy: 'date DESC',
    );
    return maps.map((map) => Expense.fromMap(map)).toList();
  }

  Future<List<Expense>> getExpensesByAccount(int accountId) async {
    final db = await database;
    final maps = await db.query(
      'expenses',
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'date DESC',
    );
    return maps.map((map) => Expense.fromMap(map)).toList();
  }

  Future<double> getTotalExpensesByCategory(int categoryId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM expenses WHERE category_id = ?',
      [categoryId],
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<double> getTotalExpenses() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM expenses',
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }
}
