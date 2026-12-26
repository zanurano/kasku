import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/cash_transaction.dart';
import 'package:kasku/providers/cash_provider.dart';

import 'support/test_db.dart';

void main() {
  late TestDb db;

  setUp(() async => db = await TestDb.create());
  tearDown(() async => db.dispose());

  CashTransaction expense() => CashTransaction(
        type: TransactionType.expense,
        amount: 1000,
        description: 'kopi',
        transactionAt: DateTime.now(),
      );

  test('terkunci saat dibuka, tidak terkunci lagi setelah memuat ulang data',
      () async {
    await CashProvider(db: db.helper).enablePin('1234');

    final provider = CashProvider(db: db.helper);
    await provider.loadAll();
    expect(provider.isLocked, isTrue);

    expect(provider.verifyPin('1234'), isTrue);
    await provider.addTransaction(expense());
    expect(provider.isLocked, isFalse);

    await provider.loadAll();
    expect(provider.isLocked, isFalse);
  });
}
