import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/cash_transaction.dart';
import '../models/daily_balance.dart';
import '../models/report_summary.dart';
import '../utils/formatters.dart';

enum PdfReportType {
  daily,
  monthly,
  yearly,
  transactions;

  String get label {
    switch (this) {
      case PdfReportType.daily:
        return 'Laporan Harian';
      case PdfReportType.monthly:
        return 'Laporan Bulanan';
      case PdfReportType.yearly:
        return 'Laporan Tahunan';
      case PdfReportType.transactions:
        return 'Semua Transaksi';
    }
  }

  String get filePrefix {
    switch (this) {
      case PdfReportType.daily:
        return 'kasku_laporan_harian';
      case PdfReportType.monthly:
        return 'kasku_laporan_bulanan';
      case PdfReportType.yearly:
        return 'kasku_laporan_tahunan';
      case PdfReportType.transactions:
        return 'kasku_semua_transaksi';
    }
  }
}

class TtsPdfService {
  static const MethodChannel _channel = MethodChannel('com.kasku.app/settings');

  // --- Text-to-Speech (Bahasa Indonesia) ---

  static Future<bool> speak(String text) async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('speakText', {'text': text});
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopSpeaking() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopSpeaking');
    } catch (_) {
      // Ignore
    }
  }

  static String buildDailySummarySpeech({
    required String dateLabel,
    required DailyBalance balance,
  }) {
    final closing = _spokenRupiah(balance.closingBalance);
    final opening = _spokenRupiah(balance.openingBalance);
    final income = _spokenRupiah(balance.totalIncome);
    final expense = _spokenRupiah(balance.totalExpense);

    return 'Ringkasan kas tanggal $dateLabel. '
        'Saldo awal $opening. '
        'Total pemasukan $income. '
        'Total pengeluaran $expense. '
        'Saldo akhir saat ini $closing.';
  }

  static String _spokenRupiah(int amount) {
    final isNeg = amount < 0;
    final formatted = NumberFormat.decimalPattern('id_ID').format(amount.abs());
    return '${isNeg ? "minus " : ""}$formatted rupiah';
  }

  // --- PDF Export / Save / Share ---

  static Future<String?> exportPdf({
    required PdfReportType type,
    required String action, // "save" or "share"
    required String profileName,
    required List<PeriodReportSummary> dailyReports,
    required List<PeriodReportSummary> monthlyReports,
    required List<PeriodReportSummary> yearlyReports,
    required List<CashTransaction> transactions,
  }) async {
    if (!Platform.isAndroid) return null;

    final now = DateTime.now();
    final generatedAt = DateFormat('dd MMM yyyy, HH:mm').format(now);
    final stamp = DateFormat('yyyyMMdd_HHmm').format(now);
    final fileName = '${type.filePrefix}_$stamp.pdf';

    List<Map<String, String>> summary = [];
    List<String> headers = [];
    List<List<String>> rows = [];
    List<double> weights = [];
    String periodLabel = 'Semua Periode';

    switch (type) {
      case PdfReportType.daily:
        final sumInc = dailyReports.fold(0, (s, r) => s + r.totalIncome);
        final sumExp = dailyReports.fold(0, (s, r) => s + r.totalExpense);
        final latestClose =
            dailyReports.isNotEmpty ? (dailyReports.first.closingBalance ?? 0) : 0;
        periodLabel = '${dailyReports.length} Hari Terakhir';
        summary = [
          {'label': 'Total Pemasukan', 'value': AppFormatters.formatRupiah(sumInc)},
          {'label': 'Total Pengeluaran', 'value': AppFormatters.formatRupiah(sumExp)},
          {
            'label': 'Selisih',
            'value': AppFormatters.formatRupiah(sumInc - sumExp, withSign: true),
          },
          {'label': 'Saldo Akhir', 'value': AppFormatters.formatRupiah(latestClose)},
        ];
        headers = ['Tanggal', 'Saldo Awal', 'Pemasukan', 'Pengeluaran', 'Saldo Akhir'];
        weights = [1.1, 1.0, 1.0, 1.0, 1.0];
        rows = dailyReports
            .map((r) => [
                  r.label,
                  AppFormatters.formatRupiah(r.openingBalance ?? 0),
                  AppFormatters.formatRupiah(r.totalIncome),
                  AppFormatters.formatRupiah(r.totalExpense),
                  AppFormatters.formatRupiah(r.closingBalance ?? 0),
                ])
            .toList();
        break;

      case PdfReportType.monthly:
        final sumInc = monthlyReports.fold(0, (s, r) => s + r.totalIncome);
        final sumExp = monthlyReports.fold(0, (s, r) => s + r.totalExpense);
        periodLabel = '${monthlyReports.length} Bulan';
        summary = [
          {'label': 'Total Pemasukan', 'value': AppFormatters.formatRupiah(sumInc)},
          {'label': 'Total Pengeluaran', 'value': AppFormatters.formatRupiah(sumExp)},
          {
            'label': 'Selisih Bersih',
            'value': AppFormatters.formatRupiah(sumInc - sumExp, withSign: true),
          },
        ];
        headers = ['Bulan', 'Transaksi', 'Pemasukan', 'Pengeluaran', 'Selisih'];
        weights = [1.3, 0.7, 1.0, 1.0, 1.0];
        rows = monthlyReports
            .map((r) => [
                  r.label,
                  '${r.transactionCount}',
                  AppFormatters.formatRupiah(r.totalIncome),
                  AppFormatters.formatRupiah(r.totalExpense),
                  AppFormatters.formatRupiah(r.netChange, withSign: true),
                ])
            .toList();
        break;

      case PdfReportType.yearly:
        final sumInc = yearlyReports.fold(0, (s, r) => s + r.totalIncome);
        final sumExp = yearlyReports.fold(0, (s, r) => s + r.totalExpense);
        periodLabel = '${yearlyReports.length} Tahun';
        summary = [
          {'label': 'Total Pemasukan', 'value': AppFormatters.formatRupiah(sumInc)},
          {'label': 'Total Pengeluaran', 'value': AppFormatters.formatRupiah(sumExp)},
          {
            'label': 'Selisih Bersih',
            'value': AppFormatters.formatRupiah(sumInc - sumExp, withSign: true),
          },
        ];
        headers = ['Tahun', 'Transaksi', 'Pemasukan', 'Pengeluaran', 'Selisih'];
        weights = [1.0, 0.8, 1.1, 1.1, 1.1];
        rows = yearlyReports
            .map((r) => [
                  r.label,
                  '${r.transactionCount}',
                  AppFormatters.formatRupiah(r.totalIncome),
                  AppFormatters.formatRupiah(r.totalExpense),
                  AppFormatters.formatRupiah(r.netChange, withSign: true),
                ])
            .toList();
        break;

      case PdfReportType.transactions:
        final sumInc = transactions
            .where((t) => t.type == TransactionType.income)
            .fold(0, (s, t) => s + t.amount);
        final sumExp = transactions
            .where((t) => t.type == TransactionType.expense)
            .fold(0, (s, t) => s + t.amount);
        periodLabel = '${transactions.length} Transaksi';
        summary = [
          {'label': 'Total Pemasukan', 'value': AppFormatters.formatRupiah(sumInc)},
          {'label': 'Total Pengeluaran', 'value': AppFormatters.formatRupiah(sumExp)},
          {
            'label': 'Selisih Bersih',
            'value': AppFormatters.formatRupiah(sumInc - sumExp, withSign: true),
          },
        ];
        headers = ['Tanggal', 'Jenis', 'Kategori', 'Keterangan', 'Jumlah'];
        weights = [1.05, 0.8, 0.95, 1.4, 1.0];
        rows = transactions
            .map((t) => [
                  AppFormatters.formatDateOnly(t.transactionAt),
                  t.type.label,
                  t.category.label,
                  t.description,
                  AppFormatters.formatRupiah(
                    t.type == TransactionType.income ? t.amount : -t.amount,
                    withSign: true,
                  ),
                ])
            .toList();
        break;
    }

    return _channel.invokeMethod<String>('generatePdfReport', {
      'fileName': fileName,
      'action': action,
      'title': type.label,
      'profileName': profileName,
      'periodLabel': periodLabel,
      'generatedAt': generatedAt,
      'summary': summary,
      'headers': headers,
      'rows': rows,
      'columnWeights': weights,
    });
  }
}
