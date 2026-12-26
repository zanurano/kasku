import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Membuat database dengan skema versi 4 (Kasku 2.0.0) di [path].
Future<void> createV4Database(
  String path, {
  Future<void> Function(Database db)? seed,
}) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 4,
      singleInstance: false,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL,
            amount INTEGER NOT NULL, description TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'lainnya',
            transaction_at INTEGER NOT NULL, raw_input TEXT,
            created_at INTEGER NOT NULL)''');
        await db.execute('''
          CREATE TABLE daily_balances (
            date_key TEXT PRIMARY KEY, opening_balance INTEGER NOT NULL,
            updated_at INTEGER NOT NULL)''');
        await db.execute('''
          CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
        await db.execute('''
          CREATE TABLE debts (
            id INTEGER PRIMARY KEY AUTOINCREMENT, debt_type TEXT NOT NULL,
            person_name TEXT NOT NULL, amount INTEGER NOT NULL,
            description TEXT NOT NULL, created_at INTEGER NOT NULL,
            is_paid INTEGER NOT NULL DEFAULT 0, paid_at INTEGER,
            transaction_id INTEGER)''');
        await db.execute('''
          CREATE TABLE budgets (
            category TEXT PRIMARY KEY, monthly_limit INTEGER NOT NULL)''');
      },
    ),
  );
  await seed?.call(db);
  await db.close();
}
