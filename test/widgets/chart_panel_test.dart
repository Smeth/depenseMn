import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:depensefront/widgets/chart_panel.dart';
import 'package:fl_chart/fl_chart.dart';

void main() {
  testWidgets(
    'ChartPanel calls onCategorySelected exactly once per tap (tapUp only)',
    (WidgetTester tester) async {
      // Use a larger surface to avoid layout overflow
      await tester.binding.setSurfaceSize(const Size(600, 800));

      int calls = 0;

      final categories = {'Food': 100.0, 'Transport': 50.0, 'Other': 25.0};

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 500,
                height: 500,
                child: ChartPanel(
                  categoryExpenses: categories,
                  currencySymbol: '€',
                  onCategorySelected: (_) {
                    calls++;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final pieFinder = find.byType(PieChart);
      expect(pieFinder, findsOneWidget);

      final center = tester.getCenter(pieFinder);
      // Tap slightly to the right of center to avoid tapping the center hole where events may be ignored
      final tapPoint = Offset(center.dx + 50, center.dy);

      // Simulate a gesture made of down + up (this should trigger exactly one call)
      final gesture = await tester.startGesture(tapPoint);
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        calls,
        1,
        reason: 'A single tap should call the category callback once',
      );

      // Now simulate a quick double tap (two separate tap-up sequences)
      final gesture2 = await tester.startGesture(tapPoint);
      await tester.pump(const Duration(milliseconds: 20));
      await gesture2.up();
      await tester.pumpAndSettle();

      final gesture3 = await tester.startGesture(tapPoint);
      await tester.pump(const Duration(milliseconds: 20));
      await gesture3.up();
      await tester.pumpAndSettle();

      expect(
        calls,
        3,
        reason: 'Second and third taps should increment call count to 3',
      );

      // restore surface size
      await tester.binding.setSurfaceSize(null);
    },
  );
}
