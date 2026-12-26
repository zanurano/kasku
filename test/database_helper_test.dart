import 'package:test/test.dart';
import 'package:kasku/models/cash_transaction.dart';
import 'package:kasku/services/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper dbHelper;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dbHelper = DatabaseHelper.withPath(inMemoryDatabasePath);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test('Daily balance, opening balance override, and carry-over', () async {
    final day1 = DateTime(2026, 12, 16, 10, 0);
    final day2 = DateTime(2026, 12, 17, 9, 0);

    // Day 1: income 1.000.000, expense 250.000 -> closing 750.000
    await dbHelper.insertTransaction(CashTransaction(
      type: TransactionType.income,
      amount: 1000000,
      description: 'gajian',
      transactionAt: day1,
    ));
    await dbHelper.insertTransaction(CashTransaction(
      type: TransactionType.expense,
      amount: 250000,
      description: 'beli bakso',
      transactionAt: day1,
    ));

    final summary1 = await dbHelper.getDailyBalanceSummary(day1);
    expect(summary1.openingBalance, 0);
    expect(summary1.totalIncome, 1000000);
    expect(summary1.totalExpense, 250000);
    expect(summary1.netChange, 750000);
    expect(summary1.closingBalance, 750000);

    // Day 2 automatically carries over 750.000 as opening balance
    await dbHelper.insertTransaction(CashTransaction(
      type: TransactionType.expense,
      amount: 50000,
      description: 'bensin',
      transactionAt: day2,
    ));

    final summary2Auto = await dbHelper.getDailyBalanceSummary(day2);
    expect(summary2Auto.isManualOpening, false);
    expect(summary2Auto.openingBalance, 750000);
    expect(summary2Auto.closingBalance, 700000);

    // Override Day 2 opening balance to 67.300.000
    await dbHelper.setOpeningBalance(day2, 67300000);
    final summary2Manual = await dbHelper.getDailyBalanceSummary(day2);
    expect(summary2Manual.isManualOpening, true);
    expect(summary2Manual.openingBalance, 67300000);
    expect(summary2Manual.netChange, -50000);
    expect(summary2Manual.closingBalance, 67250000);
  });

  test('Daily, Monthly, Yearly reports aggregation', () async {
    await dbHelper.insertTransaction(CashTransaction(
      type: TransactionType.income,
      amount: 15200000,
      description: 'gajian',
      transactionAt: DateTime(2026, 12, 17, 9, 0),
    ));
    await dbHelper.insertTransaction(CashTransaction(
      type: TransactionType.expense,
      amount: 200000,
      description: 'belanja',
      transactionAt: DateTime(2026, 12, 17, 14, 0),
    ));
    await dbHelper.insertTransaction(CashTransaction(
      type: TransactionType.expense,
      amount: 500000,
      description: 'servis motor',
      transactionAt: DateTime(2026, 11, 20, 11, 0),
    ));

    final daily = await dbHelper.getDailyReports();
    expect(daily.length, 2);
    expect(daily.first.periodKey, '2026-12-17');
    expect(daily.first.totalIncome, 15200000);
    expect(daily.first.totalExpense, 200000);

    final monthly = await dbHelper.getMonthlyReports();
    expect(monthly.length, 2);
    expect(monthly.first.periodKey, '2026-12');
    expect(monthly.first.netChange, 15000000);

    final yearly = await dbHelper.getYearlyReports();
    expect(yearly.length, 1);
    expect(yearly.first.periodKey, '2026');
    expect(yearly.first.totalIncome, 15200000);
    expect(yearly.first.totalExpense, 700000);
    expect(yearly.first.netChange, 14500000);
  });
}
