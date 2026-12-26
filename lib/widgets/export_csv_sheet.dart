import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cash_provider.dart';
import '../services/csv_export_service.dart';
import '../theme/app_theme.dart';

class ExportCsvSheet extends StatefulWidget {
  const ExportCsvSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const ExportCsvSheet(),
    );
  }

  @override
  State<ExportCsvSheet> createState() => _ExportCsvSheetState();
}

class _ExportCsvSheetState extends State<ExportCsvSheet> {
  CsvExportType? _busyType;

  Future<void> _export(CsvExportType type) async {
    final provider = context.read<CashProvider>();
    setState(() => _busyType = type);

    try {
      String csv;
      int rowCount;

      switch (type) {
        case CsvExportType.daily:
          rowCount = provider.dailyReports.length;
          csv = CsvExportService.buildDailyCsv(
            provider.dailyReports,
            profileName: provider.profileName,
          );
          break;
        case CsvExportType.monthly:
          rowCount = provider.monthlyReports.length;
          csv = CsvExportService.buildPeriodCsv(
            provider.monthlyReports,
            periodTitle: 'Bulan',
            profileName: provider.profileName,
          );
          break;
        case CsvExportType.yearly:
          rowCount = provider.yearlyReports.length;
          csv = CsvExportService.buildPeriodCsv(
            provider.yearlyReports,
            periodTitle: 'Tahun',
            profileName: provider.profileName,
          );
          break;
        case CsvExportType.transactions:
          rowCount = provider.allTransactions.length;
          csv = CsvExportService.buildTransactionsCsv(provider.allTransactions);
          break;
      }

      if (rowCount == 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Belum ada data untuk ${type.label}.')),
        );
        return;
      }

      await CsvExportService.shareCsv(type: type, content: csv);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal export CSV: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyType = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final provider = context.watch<CashProvider>();

    final options = [
      (
        type: CsvExportType.daily,
        icon: Icons.today_rounded,
        subtitle: '${provider.dailyReports.length} hari tercatat • saldo awal & akhir',
      ),
      (
        type: CsvExportType.monthly,
        icon: Icons.calendar_month_rounded,
        subtitle: '${provider.monthlyReports.length} bulan tercatat • rekap pemasukan & pengeluaran',
      ),
      (
        type: CsvExportType.yearly,
        icon: Icons.date_range_rounded,
        subtitle: '${provider.yearlyReports.length} tahun tercatat • ringkasan tahunan',
      ),
      (
        type: CsvExportType.transactions,
        icon: Icons.receipt_long_rounded,
        subtitle: '${provider.allTransactions.length} transaksi detail • siap olah di Excel/Sheets',
      ),
    ];

    final bottomNavInset = MediaQuery.of(context).viewPadding.bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 28 + bottomNavInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: palette.cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              Icon(Icons.file_download_outlined,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Export & Bagikan Laporan CSV',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Format UTF-8 siap dibuka di Excel & Google Sheets, langsung bisa dibagikan ke WhatsApp, Telegram, Email, atau Drive.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          ...options.map((opt) {
            final isBusy = _busyType == opt.type;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.cardBorder),
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: CircleAvatar(
                  backgroundColor:
                      Theme.of(context).colorScheme.primary.withOpacity(0.12),
                  child: Icon(
                    opt.icon,
                    color: Theme.of(context).colorScheme.primary,
                    size: 20,
                  ),
                ),
                title: Text(
                  opt.type.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  opt.subtitle,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: isBusy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_rounded, size: 20),
                onTap: _busyType != null ? null : () => _export(opt.type),
              ),
            );
          }),
        ],
        ),
      ),
    );
  }
}
