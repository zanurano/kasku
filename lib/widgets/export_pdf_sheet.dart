import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cash_provider.dart';
import '../services/tts_pdf_service.dart';
import '../theme/app_theme.dart';

class ExportPdfSheet extends StatefulWidget {
  const ExportPdfSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const ExportPdfSheet(),
    );
  }

  @override
  State<ExportPdfSheet> createState() => _ExportPdfSheetState();
}

class _ExportPdfSheetState extends State<ExportPdfSheet> {
  String? _busyKey;

  Future<void> _runExport(PdfReportType type, String action) async {
    final provider = context.read<CashProvider>();
    final key = '${type.name}_$action';
    setState(() => _busyKey = key);

    try {
      final path = await TtsPdfService.exportPdf(
        type: type,
        action: action,
        profileName: provider.profileName,
        dailyReports: provider.dailyReports,
        monthlyReports: provider.monthlyReports,
        yearlyReports: provider.yearlyReports,
        transactions: provider.allTransactions,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      if (action == 'save' && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text('PDF berhasil disimpan di: $path'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final provider = context.watch<CashProvider>();
    final bottomNavInset = MediaQuery.of(context).viewPadding.bottom;

    final options = [
      (
        type: PdfReportType.daily,
        icon: Icons.today_rounded,
        subtitle: '${provider.dailyReports.length} hari tercatat',
      ),
      (
        type: PdfReportType.monthly,
        icon: Icons.calendar_month_rounded,
        subtitle: '${provider.monthlyReports.length} bulan tercatat',
      ),
      (
        type: PdfReportType.yearly,
        icon: Icons.date_range_rounded,
        subtitle: '${provider.yearlyReports.length} tahun tercatat',
      ),
      (
        type: PdfReportType.transactions,
        icon: Icons.receipt_long_rounded,
        subtitle: '${provider.allTransactions.length} transaksi detail',
      ),
    ];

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
                Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Export Laporan PDF Siap Cetak',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'PDF berlogo Kasku & kop nama "${provider.profileName}". Bisa langsung disimpan ke folder Download/Kasku atau dibagikan ke WhatsApp/Telegram.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            ...options.map((opt) {
              final saving = _busyKey == '${opt.type.name}_save';
              final sharing = _busyKey == '${opt.type.name}_share';
              final disabled = _busyKey != null;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          opt.icon,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opt.type.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                opt.subtitle,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: disabled
                                ? null
                                : () => _runExport(opt.type, 'save'),
                            icon: saving
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.download_rounded, size: 17),
                            label: const Text('Simpan HP'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: disabled
                                ? null
                                : () => _runExport(opt.type, 'share'),
                            icon: sharing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.share_rounded, size: 17),
                            label: const Text('Bagikan'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
