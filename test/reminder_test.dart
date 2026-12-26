import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/providers/cash_provider.dart';

import 'support/fake_android.dart';
import 'support/legacy_db.dart';
import 'support/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDb db;
  late CashProvider provider;
  late FakeAndroid android;

  setUp(() async {
    db = await TestDb.create();
    provider = CashProvider(db: db.helper);
    android = FakeAndroid()..install();
  });
  tearDown(() async {
    android.uninstall();
    await db.dispose();
  });

  Future<String> backupWithReminder(String enabled) async {
    final path = '${db.dir.path}/backup.db';
    await createV4Database(path, seed: (old) async {
      for (final e in {
        'reminder_enabled': enabled,
        'reminder_hour': '7',
        'reminder_minute': '30',
      }.entries) {
        await old.insert('app_settings', {'key': e.key, 'value': e.value});
      }
    });
    return path;
  }

  test('restore memasang alarm sesuai setelan backup', () async {
    android.pickedFile = await backupWithReminder('true');

    await provider.restoreDatabase();

    final call =
        android.calls.singleWhere((c) => c.method == 'scheduleDailyReminder');
    expect(call.arguments, {'hour': 7, 'minute': 30});
  });

  test('restore backup tanpa pengingat membatalkan alarm lama', () async {
    await provider.setReminder(enabled: true, hour: 20, minute: 0);
    android.calls.clear();
    android.pickedFile = await backupWithReminder('false');

    await provider.restoreDatabase();

    expect(android.methods, contains('cancelDailyReminder'));
    expect(android.methods, isNot(contains('scheduleDailyReminder')));
  });

  test('restore tanpa izin notifikasi mematikan pengingat', () async {
    android.notificationGranted = false;
    android.pickedFile = await backupWithReminder('true');

    await provider.restoreDatabase();

    expect(provider.reminderEnabled, isFalse);
  });

  test('alarm dipasang ulang saat aplikasi dibuka', () async {
    await provider.setReminder(enabled: true, hour: 6, minute: 5);
    android.calls.clear();

    await CashProvider(db: db.helper).start();

    expect(android.methods, ['scheduleDailyReminder']);
  });
}
