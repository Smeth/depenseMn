class Expense {
  final int? id;
  final double amount;
  final int categoryId;
  final int accountId;
  final String? description;
  final DateTime date;
  final DateTime createdAt;

  Expense({
    this.id,
    required this.amount,
    required this.categoryId,
    required this.accountId,
    this.description,
    required this.date,
    required this.createdAt,
  });

  Expense copyWith({
    int? id,
    double? amount,
    int? categoryId,
    int? accountId,
    String? description,
    DateTime? date,
    DateTime? createdAt,
  }) {
    return Expense(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      description: description ?? this.description,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'category_id': categoryId,
      'account_id': accountId,
      'description': description,
      'date': date.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'] as int?,
      amount: map['amount'] as double,
      categoryId: map['category_id'] as int,
      accountId: map['account_id'] as int,
      description: map['description'] as String?,
      date: DateTime.parse(map['date'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
