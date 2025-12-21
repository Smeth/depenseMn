import 'package:flutter/material.dart';
import '../models/expense_with_relations.dart';
import '../theme/app_theme.dart';
import '../utils/currency_utils.dart';

class ExpenseSummary extends StatelessWidget {
  final List<ExpenseWithRelations> expenses;
  final String currencySymbol;

  const ExpenseSummary({
    super.key,
    required this.expenses,
    this.currencySymbol = '€',
  });

  double get totalAmount {
    return expenses.fold(0, (sum, expense) => sum + expense.amount);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Total des dépenses',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${totalAmount.toStringAsFixed(2)} ${expenses.isNotEmpty ? CurrencyUtils.getDisplaySymbol(expenses.first.currencyCode) : currencySymbol}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStatItem(
                icon: Icons.receipt_long,
                label: 'Transactions',
                value: expenses.length.toString(),
              ),
              const SizedBox(width: 24),
              _buildStatItem(
                icon: Icons.trending_up,
                label: 'Moyenne',
                value: expenses.isEmpty
                    ? '0.00 ${currencySymbol}'
                    : '${(totalAmount / expenses.length).toStringAsFixed(2)} ${CurrencyUtils.getDisplaySymbol(expenses.first.currencyCode)}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
