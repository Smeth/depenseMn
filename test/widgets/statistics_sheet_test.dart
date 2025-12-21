import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:depensefront/screens/statistics_screen.dart';
import 'package:depensefront/models/category.dart';
import 'package:depensefront/models/account.dart';
import 'package:depensefront/models/expense.dart';
import 'package:depensefront/models/expense_with_relations.dart';
import 'package:depensefront/widgets/chart_panel.dart';

void main() {
  testWidgets(
    'showCategoryDetails opens only one sheet when called multiple times',
    (WidgetTester tester) async {
      // Use a typical mobile surface size to avoid layout overflow
      await tester.binding.setSurfaceSize(const Size(412, 915));

      final cat = Category(
        id: 1,
        name: 'Nourriture',
        icon: '🍔',
        color: '#FF6B6B',
      );
      final acc = Account(
        id: 1,
        name: 'Cash',
        type: 'Cash',
        color: '#10B981',
        icon: '💵',
        createdAt: DateTime.now(),
      );
      final exp = Expense(
        id: 1,
        amount: 42.0,
        categoryId: 1,
        accountId: 1,
        description: 'Test',
        date: DateTime.now(),
        createdAt: DateTime.now(),
        currencyCode: 'EUR',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsScreen(
              initialExpenses: [
                ExpenseWithRelations(expense: exp, category: cat, account: acc),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find ChartPanel and invoke its callback twice (simulates taps triggering the callback)
      expect(find.byType(ChartPanel), findsOneWidget);
      final chart = tester.widget<ChartPanel>(find.byType(ChartPanel));
      final onSelected =
          (chart as dynamic).onCategorySelected as void Function(String);

      onSelected('Nourriture');
      onSelected('Nourriture');
      await tester.pumpAndSettle();

      // The sheet title should appear exactly once
      expect(find.text('Nourriture'), findsOneWidget);

      // Dismiss the sheet by tapping the modal barrier
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // The sheet should be gone
      expect(find.text('Nourriture'), findsNothing);
    },
  );
}
