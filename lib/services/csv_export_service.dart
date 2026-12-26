import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/cash_transaction.dart';
import '../models/report_summary.dart';

enum CsvExportType {
  daily,
  monthly,
  yearly,
  transactions;

  String get label {
    switch (this) {
      case CsvExportType.daily:
        return 'Laporan Harian';
      case CsvExportType.monthly:
        return 'Laporan Bulanan';
      case CsvExportType.yearly:
        return 'Laporan Tahunan';
      case CsvExportType.transactions:
        return 'Semua Transaksi';
    }
  }

  String get filePrefix {
    switch (this) {
      case CsvExportType.daily:
        return 'kasku_laporan_harian';
      case CsvExportType.monthly:
        return 'kasku_laporan_bulanan';
      case CsvExportType.yearly:
        return 'kasku_laporan_tahunan';
      case CsvExportType.transactions:
        return 'kasku_semua_transaksi';
    }
  }
}

class CsvExportService {
  static const MethodChannel _channel = MethodChannel('com.kasku.app/settings');

  static String _escapeCell(String value) {
    final needsQuote = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuote) return value;
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  static String buildDailyCsv(
    List<PeriodReportSummary> items, {
    String profileName = 'Kas Pribadi',
  }) {
    final buf = StringBuffer();
    buf.writeln(
      'Periode,Tanggal,Saldo Awal,Total Pemasukan,Total Pengeluaran,Selisih,Saldo Akhir,Jumlah Transaksi',
    );
    var sumIncome = 0;
    var sumExpense = 0;
    var sumCount = 0;
    for (final item in items) {
      sumIncome += item.totalIncome;
      sumExpense += item.totalExpense;
      sumCount += item.transactionCount;
      buf.writeln([
        _escapeCell(item.periodKey),
        _escapeCell(item.label),
        item.openingBalance ?? 0,
        item.totalIncome,
        item.totalExpense,
        item.netChange,
        item.closingBalance ?? 0,
        item.transactionCount,
      ].join(','));
    }
    buf.writeln([
      'TOTAL',
      _escapeCell(profileName),
      '',
      sumIncome,
      sumExpense,
      sumIncome - sumExpense,
      '',
      sumCount,
    ].join(','));
    return buf.toString();
  }

  static String buildPeriodCsv(
    List<PeriodReportSummary> items, {
    required String periodTitle,
    String profileName = 'Kas Pribadi',
  }) {
    final buf = StringBuffer();
    buf.writeln(
      'Kode,$periodTitle,Total Pemasukan,Total Pengeluaran,Selisih,Jumlah Transaksi',
    );
    var sumIncome = 0;
    var sumExpense = 0;
    var sumCount = 0;
    for (final item in items) {
      sumIncome += item.totalIncome;
      sumExpense += item.totalExpense;
      sumCount += item.transactionCount;
      buf.writeln([
        _escapeCell(item.periodKey),
        _escapeCell(item.label),
        item.totalIncome,
        item.totalExpense,
        item.netChange,
        item.transactionCount,
      ].join(','));
    }
    buf.writeln([
      'TOTAL',
      _escapeCell(profileName),
      sumIncome,
      sumExpense,
      sumIncome - sumExpense,
      sumCount,
    ].join(','));
    return buf.toString();
  }

  static String buildTransactionsCsv(List<CashTransaction> items) {
    final buf = StringBuffer();
    buf.writeln('No,Tanggal,Jam,Jenis,Kategori,Jumlah,Keterangan,Input Asli');
    final dateFmt = DateFormat('yyyy-MM-dd');
    final timeFmt = DateFormat('HH:mm');
    var sumIncome = 0;
    var sumExpense = 0;

    for (var i = 0; i < items.length; i++) {
      final tx = items[i];
      if (tx.type == TransactionType.income) {
        sumIncome += tx.amount;
      } else {
        sumExpense += tx.amount;
      }
      buf.writeln([
        i + 1,
        dateFmt.format(tx.transactionAt),
        timeFmt.format(tx.transactionAt),
        _escapeCell(tx.type.label),
        _escapeCell(tx.category.label),
        tx.amount,
        _escapeCell(tx.description),
        _escapeCell(tx.rawInput ?? ''),
      ].join(','));
    }

    buf.writeln('');
    buf.writeln(',,,,Total Pemasukan,$sumIncome,,');
    buf.writeln(',,,,Total Pengeluaran,$sumExpense,,');
    buf.writeln(',,,,Selisih Bersih,${sumIncome - sumExpense},,');
    return buf.toString();
  }

  static Future<String?> shareCsv({
    required CsvExportType type,
    required String content,
  }) async {
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = '${type.filePrefix}_$stamp.csv';
    return _channel.invokeMethod<String>('shareCsvFile', {
      'fileName': fileName,
      'content': content,
      'title': 'Bagikan ${type.label} Kasku',
    });
  }
}
