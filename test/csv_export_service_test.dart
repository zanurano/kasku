import 'package:kasku/models/cash_transaction.dart';
import 'package:kasku/models/report_summary.dart';
import 'package:kasku/services/csv_export_service.dart';
import 'package:test/test.dart';

void main() {
  test('buildDailyCsv outputs header, rows, and TOTAL', () {
    const rows = [
      PeriodReportSummary(
        periodKey: '2026-12-20',
        label: '20 Des 2026',
        totalIncome: 500000,
        totalExpense: 120000,
        transactionCount: 2,
        openingBalance: 1000000,
        closingBalance: 1380000,
      ),
    ];
    final csv = CsvExportService.buildDailyCsv(rows, profileName: 'Warung, Budi');
    expect(csv, contains('Periode,Tanggal,Saldo Awal,Total Pemasukan'));
    expect(csv, contains('2026-12-20,20 Des 2026,1000000,500000,120000,380000,1380000,2'));
    expect(csv, contains('TOTAL,"Warung, Budi",,500000,120000,380000,,2'));
  });

  test('buildTransactionsCsv escapes commas and quotes', () {
    final txs = [
      CashTransaction(
        type: TransactionType.expense,
        amount: 20000,
        description: 'beli bakso, "pedas"',
        transactionAt: DateTime(2026, 12, 20, 12, 30),
        rawInput: 'beli bakso pedas 20 ribu',
      ),
    ];
    final csv = CsvExportService.buildTransactionsCsv(txs);
    expect(csv, contains('"beli bakso, ""pedas"""'));
    expect(csv, contains('Total Pengeluaran,20000'));
  });
}
