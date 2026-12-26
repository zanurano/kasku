import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/cash_transaction.dart';
import 'package:kasku/models/debt_record.dart';
import 'package:kasku/providers/cash_provider.dart';

import 'support/legacy_db.dart';
import 'support/test_db.dart';

void main() {
  late TestDb db;
  late CashProvider provider;

  setUp(() async {
    db = await TestDb.create();
    provider = CashProvider(db: db.helper);
  });
  tearDown(() async => db.dispose());

  Future<List<Map<String, Object?>>> query(String sql) async =>
      (await db.helper.database).rawQuery(sql);

  Future<void> addPiutang() => provider.addDebt(
        DebtRecord(
          debtType: DebtType.piutang,
          personName: 'Budi',
          amount: 50000,
          description: '',
          createdAt: DateTime(2026, 12, 1),
        ),
        recordTransaction: true,
      );

  test('pelunasan tidak menimpa tautan ke transaksi awal', () async {
    await addPiutang();
    final originId = provider.debts.single.transactionId;

    await provider.markDebtPaid(provider.debts.single);

    final row = (await query('SELECT * FROM debts')).single;
    expect(row['transaction_id'], originId);
    expect(row['settlement_transaction_id'], isNot(originId));
    expect(row['settlement_transaction_id'], isNotNull);
  });

  test('menandai lunas dua kali hanya mencatat satu pelunasan', () async {
    await addPiutang();
    final stale = provider.debts.single;

    await Future.wait(
        [provider.markDebtPaid(stale), provider.markDebtPaid(stale)]);

    expect(await query('SELECT * FROM transactions'), hasLength(2));
  });

  test('gagal menyimpan hutang membatalkan transaksinya juga', () async {
    await (await db.helper.database).execute(
        "CREATE TRIGGER tolak BEFORE INSERT ON debts BEGIN SELECT RAISE(ABORT, 'x'); END");

    await expectLater(
      provider.addTransaction(
        CashTransaction(
          type: TransactionType.expense,
          amount: 50000,
          description: 'temen pinjam uang',
          transactionAt: DateTime(2026, 12, 1),
        ),
        debtType: DebtType.piutang,
      ),
      throwsA(anything),
    );
    await expectLater(addPiutang(), throwsA(anything));

    expect(await query('SELECT * FROM transactions'), isEmpty);
  });

  test('migrasi v4: tautan pelunasan lama dipindah ke kolomnya', () async {
    final paidAt = DateTime(2026, 12, 5, 10).millisecondsSinceEpoch;
    await createV4Database(db.path, seed: (old) async {
      Future<int> tx(String type, String description, int at) =>
          old.insert('transactions', {
            'type': type,
            'amount': 50000,
            'description': description,
            'category': 'hutangPiutang',
            'transaction_at': at,
            'created_at': at,
          });
      Future<void> debt(String name, int txId, {int? paid}) =>
          old.insert('debts', {
            'debt_type': 'piutang',
            'person_name': name,
            'amount': 50000,
            'description': '',
            'created_at': 0,
            'is_paid': paid == null ? 0 : 1,
            'paid_at': paid,
            'transaction_id': txId,
          });

      // Lunas dengan transaksi pelunasan (pemasukan).
      await debt('pelunasan', await tx('income', 'Pelunasan', paidAt),
          paid: paidAt);
      // Lunas tanpa mencatat pelunasan: tautan masih ke transaksi awal.
      await debt('tanpa', await tx('expense', 'Dipinjam', 0), paid: paidAt);
      await debt('belum', await tx('expense', 'Dipinjam', 0));
    });

    final rows = {
      for (final r in await query('SELECT * FROM debts')) r['person_name']: r,
    };
    expect(rows['pelunasan']!['settlement_transaction_id'], 1);
    expect(rows['pelunasan']!['transaction_id'], isNull);
    expect(rows['tanpa']!['transaction_id'], 2);
    expect(rows['tanpa']!['settlement_transaction_id'], isNull);
    expect(rows['belum']!['transaction_id'], 3);
    expect(await query('SELECT * FROM transactions'), hasLength(3));
  });

  test('menghapus transaksi pelunasan mengembalikan status belum lunas',
      () async {
    await addPiutang();
    await provider.markDebtPaid(provider.debts.single);
    final settlement = provider.allTransactions
        .firstWhere((t) => t.type == TransactionType.income);

    await provider.deleteTransaction(settlement.id!);

    expect(provider.debts.single.isPaid, isFalse);
    expect(provider.debts.single.paidAt, isNull);
  });

  test('menghapus transaksi awal melepas tautan, catatan hutang tetap ada',
      () async {
    await addPiutang();

    await provider.deleteTransaction(provider.allTransactions.single.id!);

    expect(provider.debts.single.transactionId, isNull);
    expect(provider.unpaidPiutangTotal, 50000);
  });

  test('mengubah nominal transaksi awal ikut mengubah hutang yang belum lunas',
      () async {
    await addPiutang();

    await provider.updateTransaction(
        provider.allTransactions.single.copyWith(amount: 5000));

    expect(provider.unpaidPiutangTotal, 5000);
  });
}
