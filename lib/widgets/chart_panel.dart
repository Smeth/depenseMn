import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

typedef CategorySelectedCallback = void Function(String categoryName);

class ChartPanel extends StatelessWidget {
  final Map<String, double> categoryExpenses;
  final List<MapEntry<DateTime, double>>? dateExpenses;
  final String currencySymbol;
  final CategorySelectedCallback? onCategorySelected;

  const ChartPanel({
    super.key,
    required this.categoryExpenses,
    this.dateExpenses,
    this.currencySymbol = '€',
    this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _buildPieChart(),
      ),
    );
  }

  Widget _buildPieChart() {
    final sorted = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = categoryExpenses.values.fold(0.0, (a, b) => a + b);
    if (total == 0) return const SizedBox.shrink();

    final colors = [
      AppTheme.primaryColor,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.teal,
      Colors.pink,
    ];

    return Column(
      children: [
        SizedBox(
          height: 250,
          child: PieChart(
            PieChartData(
              sections: sorted.asMap().entries.map((entry) {
                final index = entry.key;
                final category = entry.value;
                final percentage = (category.value / total * 100);
                return PieChartSectionData(
                  value: category.value,
                  title: '${percentage.toStringAsFixed(1)}%',
                  color: colors[index % colors.length],
                  radius: 80,
                  titleStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                );
              }).toList(),
              sectionsSpace: 2,
              centerSpaceRadius: 50,
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  // Only act on tap-up to avoid multiple callbacks (down/move/up)
                  if (event is! FlTapUpEvent) return;
                  if (response == null || response.touchedSection == null)
                    return;
                  final index = response.touchedSection!.touchedSectionIndex;
                  if (index < 0 || index >= sorted.length) return;
                  final categoryName = sorted[index].key;
                  if (onCategorySelected != null)
                    onCategorySelected!(categoryName);
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: sorted.asMap().entries.map((entry) {
            final index = entry.key;
            final category = entry.value;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: colors[index % colors.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '${category.key} (${category.value.toStringAsFixed(0)} $currencySymbol)',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }
}
