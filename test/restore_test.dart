import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/cash_transaction.dart';
import 'package:kasku/providers/cash_provider.dart';

import 'support/fake_android.dart';
import 'support/legacy_db.dart';
import 'support/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDb db;
  late CashProvider provider;
  late FakeAndroid android;
  late String backup;

  setUp(() async {
    db = await TestDb.create();
    provider = CashProvider(db: db.helper);
    android = FakeAndroid()..install();
    backup = '${db.dir.path}/backup.db';
    await provider.setProfileName('Data Sekarang');
    await provider.addTransaction(CashTransaction(
      type: TransactionType.income,
      amount: 1000,
      description: 'sekarang',
      transactionAt: DateTime.now(),
    ));
  });
  tearDown(() async {
    android.uninstall();
    await db.dispose();
  });

  Future<void> makeBackup({List<String> extraSql = const []}) =>
      createV4Database(backup, seed: (old) async {
        await old.insert('transactions', {
          'type': 'income',
          'amount': 7,
          'description': 'dari backup',
          'transaction_at': 0,
          'created_at': 0,
        });
        for (final sql in extraSql) {
          await old.execute(sql);
        }
      });

  Future<void> expectCurrentDataKept() async {
    await provider.loadAll();
    expect(provider.allTransactions.single.description, 'sekarang');
    expect(provider.profileName, 'Data Sekarang');
  }

  test('backup valid dipulihkan dan nama profil kosong kembali ke bawaan',
      () async {
    await makeBackup();
    android.pickedFile = backup;

    expect(await provider.restoreDatabase(), isTrue);

    expect(provider.allTransactions.single.description, 'dari backup');
    expect(provider.profileName, 'Kas Pribadi');
  });

  final rusak = <String, Future<void> Function()>{
    'file rusak berheader SQLite': () => File(backup)
        .writeAsBytes([...'SQLite format 3\u0000'.codeUnits, ...List.filled(4000, 7)]),
    'database aplikasi lain': () async {
      await makeBackup(extraSql: ['DROP TABLE daily_balances']);
    },
    'tabel dengan kolom kurang': () async {
      await makeBackup(extraSql: [
        'DROP TABLE transactions',
        'CREATE TABLE transactions (id INTEGER PRIMARY KEY, amount INTEGER)',
      ]);
    },
    'versi skema lebih baru': () async {
      await makeBackup(extraSql: ['PRAGMA user_version = 99']);
    },
    'gagal saat migrasi': () async {
      await makeBackup(extraSql: [
        "INSERT INTO debts VALUES (1,'piutang','x',7,'',0,1,0,1)",
        "CREATE TRIGGER tolak BEFORE UPDATE ON debts BEGIN SELECT RAISE(ABORT, 'x'); END",
      ]);
    },
  };

  for (final entry in rusak.entries) {
    test('${entry.key}: ditolak, data sekarang utuh', () async {
      await entry.value();
      android.pickedFile = backup;

      await expectLater(provider.restoreDatabase(), throwsA(anything));

      await expectCurrentDataKept();
    });
  }

  test('batal memilih file tidak mengubah apa pun', () async {
    expect(await provider.restoreDatabase(), isFalse);
    await expectCurrentDataKept();
  });

  test('PIN perangkat tetap berlaku setelah restore', () async {
    await provider.enablePin('1234');
    await makeBackup();
    android.pickedFile = backup;

    await provider.restoreDatabase();

    expect(provider.pinEnabled, isTrue);
    expect(provider.isLocked, isFalse);
    provider.lockApp();
    expect(provider.verifyPin('1234'), isTrue);
  });
}
