import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/cash_category.dart';
import '../models/report_summary.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class IncomeExpenseChart extends StatelessWidget {
  final List<PeriodReportSummary> items;
  final Map<CashCategory, int> expenseByCategory;

  const IncomeExpenseChart({
    super.key,
    required this.items,
    required this.expenseByCategory,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final palette = AppThemes.paletteOf(context);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    // Show up to 6 most recent periods in chronological order (left -> right)
    final chartItems = items.take(6).toList().reversed.toList();
    var maxVal = 1;
    var totalIncome = 0;
    var totalExpense = 0;
    for (final item in chartItems) {
      maxVal = math.max(maxVal, math.max(item.totalIncome, item.totalExpense));
      totalIncome += item.totalIncome;
      totalExpense += item.totalExpense;
    }

    final avgExpense = (totalExpense / chartItems.length).round();
    final topCategory = expenseByCategory.entries.isNotEmpty
        ? expenseByCategory.entries.first
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Grafik Pemasukan vs Pengeluaran',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                _LegendDot(color: palette.incomeColor, label: 'Masuk'),
                const SizedBox(width: 8),
                _LegendDot(color: palette.expenseColor, label: 'Keluar'),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: chartItems.map((item) {
                  final incRatio = item.totalIncome / maxVal;
                  final expRatio = item.totalExpense / maxVal;
                  final shortLabel = item.label.split(' ').first;
                  final displayLabel = shortLabel.length > 6
                      ? shortLabel.substring(0, 3)
                      : shortLabel;

                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _Bar(
                                ratio: incRatio,
                                color: palette.incomeColor,
                              ),
                              const SizedBox(width: 4),
                              _Bar(
                                ratio: expRatio,
                                color: palette.expenseColor,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          displayLabel,
                          style: TextStyle(fontSize: 10, color: muted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: _InsightStat(
                    label: 'Rata-rata Keluar',
                    value: AppFormatters.formatRupiah(avgExpense),
                    color: palette.expenseColor,
                  ),
                ),
                Expanded(
                  child: _InsightStat(
                    label: 'Selisih Total',
                    value: AppFormatters.formatRupiah(
                      totalIncome - totalExpense,
                      withSign: true,
                    ),
                    color: (totalIncome - totalExpense) >= 0
                        ? palette.incomeColor
                        : palette.expenseColor,
                  ),
                ),
              ],
            ),
            if (topCategory != null) ...[
              const SizedBox(height: 8),
              Text(
                'Kategori keluar terbesar: ${topCategory.key.label} (${AppFormatters.formatRupiah(topCategory.value)})',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double ratio;
  final Color color;

  const _Bar({required this.ratio, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: math.max(3, 84 * ratio),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _InsightStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _InsightStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
