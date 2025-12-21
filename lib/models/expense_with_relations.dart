import 'expense.dart';
import 'category.dart';
import 'account.dart';

/// Modèle étendu pour faciliter l'affichage des dépenses avec leurs relations
class ExpenseWithRelations {
  final Expense expense;
  final Category category;
  final Account account;

  ExpenseWithRelations({
    required this.expense,
    required this.category,
    required this.account,
  });

  String get title => category.name;
  double get amount => expense.amount;
  DateTime get date => expense.date;
  String? get description => expense.description;
  String get categoryName => category.name;
  String get categoryIcon => category.icon;
  String get accountName => account.name;
  String get accountIcon => account.icon;
  String get currencyCode => expense.currencyCode;
}
