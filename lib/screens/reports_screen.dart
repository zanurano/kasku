import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/report_summary.dart';
import '../providers/cash_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/export_csv_sheet.dart';
import '../widgets/export_pdf_sheet.dart';
import '../widgets/income_expense_chart.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CashProvider>();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Per Hari'),
              Tab(text: 'Per Bulan'),
              Tab(text: 'Per Tahun'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ExportPdfSheet.show(context),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Export PDF'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ExportCsvSheet.show(context),
                    icon: const Icon(Icons.file_download_outlined, size: 18),
                    label: const Text('Export CSV'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ReportList(
                  items: provider.dailyReports,
                  emptyText: 'Belum ada laporan harian.',
                  showBalances: true,
                ),
                _ReportList(
                  items: provider.monthlyReports,
                  emptyText: 'Belum ada laporan bulanan.',
                ),
                _ReportList(
                  items: provider.yearlyReports,
                  emptyText: 'Belum ada laporan tahunan.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportList extends StatelessWidget {
  final List<PeriodReportSummary> items;
  final String emptyText;
  final bool showBalances;

  const _ReportList({
    required this.items,
    required this.emptyText,
    this.showBalances = false,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CashProvider>();
    final palette = AppThemes.paletteOf(context);
    if (items.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
      itemCount: items.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return IncomeExpenseChart(
            items: items,
            expenseByCategory: provider.expenseByCategory,
          );
        }
        final item = items[index - 1];
        final isPositive = item.netChange >= 0;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${item.transactionCount} transaksi',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ReportMetric(
                        label: 'Pemasukan',
                        value: AppFormatters.formatRupiah(item.totalIncome),
                        color: palette.incomeColor,
                      ),
                    ),
                    Expanded(
                      child: _ReportMetric(
                        label: 'Pengeluaran',
                        value: AppFormatters.formatRupiah(item.totalExpense),
                        color: palette.expenseColor,
                      ),
                    ),
                    Expanded(
                      child: _ReportMetric(
                        label: 'Selisih',
                        value: AppFormatters.formatRupiah(
                          item.netChange,
                          withSign: true,
                        ),
                        color: isPositive
                            ? palette.incomeColor
                            : palette.expenseColor,
                      ),
                    ),
                  ],
                ),
                if (showBalances &&
                    item.openingBalance != null &&
                    item.closingBalance != null) ...[
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Saldo Awal: ${AppFormatters.formatRupiah(item.openingBalance!)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        'Saldo Akhir: ${AppFormatters.formatRupiah(item.closingBalance!)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReportMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ReportMetric({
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
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: color,
          ),
        ),
      ],
    );
  }
}
