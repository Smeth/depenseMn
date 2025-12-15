class Budget {
  final int? id;
  final double amount;
  final String period; // 'monthly' ou 'weekly'
  final int? categoryId; // nullable - null = budget global
  final DateTime startDate;
  final DateTime endDate;

  Budget({
    this.id,
    required this.amount,
    required this.period,
    this.categoryId,
    required this.startDate,
    required this.endDate,
  });

  Budget copyWith({
    int? id,
    double? amount,
    String? period,
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return Budget(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      period: period ?? this.period,
      categoryId: categoryId ?? this.categoryId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'period': period,
      'category_id': categoryId,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate.toIso8601String(),
    };
  }

  factory Budget.fromMap(Map<String, dynamic> map) {
    return Budget(
      id: map['id'] as int?,
      amount: map['amount'] as double,
      period: map['period'] as String,
      categoryId: map['category_id'] as int?,
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: DateTime.parse(map['end_date'] as String),
    );
  }

  bool get isGlobal => categoryId == null;
  bool get isMonthly => period == 'monthly';
  bool get isWeekly => period == 'weekly';
}
