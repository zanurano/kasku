import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/budget_item.dart';
import '../models/cash_category.dart';
import '../models/cash_transaction.dart';
import '../models/daily_balance.dart';
import '../models/debt_record.dart';
import '../models/report_summary.dart';
import '../utils/formatters.dart';

/// File restore bukan backup Kasku yang bisa dipakai.
class InvalidBackupException implements Exception {
  const InvalidBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DatabaseHelper {
  static const int schemaVersion = 5;

  /// Kolom yang wajib ada di backup. Tabel bertanda opsional belum ada di
  /// skema lama dan akan dibuat saat migrasi.
  static const Map<String, (bool, List<String>)> _backupTables = {
    'transactions': (
      true,
      ['id', 'type', 'amount', 'description', 'transaction_at', 'created_at'],
    ),
    'daily_balances': (true, ['date_key', 'opening_balance', 'updated_at']),
    'app_settings': (false, ['key', 'value']),
    'debts': (
      false,
      ['id', 'debt_type', 'person_name', 'amount', 'created_at', 'is_paid'],
    ),
    'budgets': (false, ['category', 'monthly_limit']),
  };

  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;
  final String? _customPath;

  DatabaseHelper._() : _customPath = null;

  DatabaseHelper.withPath(String path) : _customPath = path;

  static String formatDateKey(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  static DateTime parseDateKey(String dateKey) {
    return DateTime.parse(dateKey);
  }

  Future<String> getDatabaseFilePath() async {
    if (_customPath != null) return _customPath;
    final dbPath = await getDatabasesPath();
    return p.join(dbPath, 'kasku.db');
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final path = await getDatabaseFilePath();

    // Aplikasi mati di tengah restore: kembalikan database yang lama.
    final previous = File('$path.bak');
    if (!await File(path).exists() && await previous.exists()) {
      await previous.rename(path);
    }

    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            amount INTEGER NOT NULL,
            description TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'lainnya',
            transaction_at INTEGER NOT NULL,
            raw_input TEXT,
            created_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_transactions_at ON transactions(transaction_at)
        ''');

        await db.execute('''
          CREATE TABLE daily_balances (
            date_key TEXT PRIMARY KEY,
            opening_balance INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');

        await _ensureExtraTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await _ensureExtraTables(db);
        if (oldVersion < 3) {
          await _ensureCategoryColumn(db);
        }
        if (oldVersion < 5) {
          await _ensureSettlementColumn(db);
          await _moveSettlementLinks(db);
        }
      },
      onOpen: (db) async {
        await _ensureExtraTables(db);
        await _ensureCategoryColumn(db);
        await _ensureSettlementColumn(db);
      },
    );
  }

  Future<void> _ensureExtraTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        debt_type TEXT NOT NULL,
        person_name TEXT NOT NULL,
        amount INTEGER NOT NULL,
        description TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        is_paid INTEGER NOT NULL DEFAULT 0,
        paid_at INTEGER,
        transaction_id INTEGER,
        settlement_transaction_id INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        category TEXT PRIMARY KEY,
        monthly_limit INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _ensureCategoryColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(transactions)');
    final hasCategory = columns.any((c) => c['name'] == 'category');
    if (!hasCategory) {
      await db.execute(
        "ALTER TABLE transactions ADD COLUMN category TEXT NOT NULL DEFAULT 'lainnya'",
      );
    }
  }

  Future<void> _ensureSettlementColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(debts)');
    if (!columns.any((c) => c['name'] == 'settlement_transaction_id')) {
      await db.execute(
        'ALTER TABLE debts ADD COLUMN settlement_transaction_id INTEGER',
      );
    }
  }

  /// Sampai skema v4, pelunasan menimpa `transaction_id`. Pindahkan tautan itu
  /// ke kolomnya sendiri. Transaksi pelunasan dikenali dari arahnya (kebalikan
  /// transaksi awal) ditambah keterangan bawaan atau waktu yang sama dengan
  /// `paid_at`. Tautan awal yang sudah tertimpa tidak bisa dipulihkan.
  Future<void> _moveSettlementLinks(Database db) async {
    await db.execute('''
      UPDATE debts
      SET settlement_transaction_id = transaction_id, transaction_id = NULL
      WHERE is_paid = 1 AND EXISTS (
        SELECT 1 FROM transactions t
        WHERE t.id = debts.transaction_id
          AND t.type = CASE debts.debt_type
                WHEN 'hutang' THEN 'expense' ELSE 'income' END
          AND (t.description LIKE 'Pelunasan%'
               OR ABS(t.transaction_at - debts.paid_at) < 60000)
      )
    ''');
  }

  Future<void> checkpointAndClose() async {
    final db = _database;
    if (db != null) {
      try {
        await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
      } catch (_) {
        // Ignore if WAL is not enabled
      }
      await db.close();
      _database = null;
    }
  }

  /// Mengganti database aktif dengan [sourcePath]. Bila file itu tidak valid
  /// atau gagal dibuka/dimigrasi, database lama dipakai kembali.
  Future<void> replaceWith(String sourcePath) async {
    await _validateBackup(sourcePath);
    await checkpointAndClose();

    final path = await getDatabaseFilePath();
    final previous = File('$path.bak');
    if (await previous.exists()) await previous.delete();
    if (await File(path).exists()) await File(path).rename(previous.path);
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final sidecar = File('$path$suffix');
      if (await sidecar.exists()) await sidecar.delete();
    }

    try {
      await File(sourcePath).rename(path);
      await database;
    } catch (_) {
      await close();
      if (await File(path).exists()) await File(path).delete();
      if (await previous.exists()) await previous.rename(path);
      throw const InvalidBackupException(
        'Backup gagal dibuka. Data lama tetap dipakai.',
      );
    }
    if (await previous.exists()) await previous.delete();
  }

  Future<void> _validateBackup(String path) async {
    const invalid = InvalidBackupException(
      'File bukan backup Kasku yang utuh. Data tidak diubah.',
    );
    Database? db;
    try {
      db = await openDatabase(path, singleInstance: false);
      final check = await db.rawQuery('PRAGMA integrity_check');
      if (check.first.values.first != 'ok') throw invalid;

      final version = await db.getVersion();
      if (version > schemaVersion) {
        throw const InvalidBackupException(
          'Backup dibuat oleh Kasku yang lebih baru. Perbarui aplikasi dulu.',
        );
      }
      if (version < 1) throw invalid;

      for (final entry in _backupTables.entries) {
        final (required, columns) = entry.value;
        final found = {
          for (final row
              in await db.rawQuery('PRAGMA table_info(${entry.key})'))
            row['name'],
        };
        if (found.isEmpty && !required) continue;
        if (!found.containsAll(columns)) throw invalid;
      }
    } on InvalidBackupException {
      rethrow;
    } catch (_) {
      throw invalid;
    } finally {
      await db?.close();
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }

  // --- Transactions ---

  Future<int> insertTransaction(CashTransaction tx) async {
    final db = await database;
    return db.insert('transactions', tx.toMap());
  }

  /// Nominal hutang/piutang yang belum lunas mengikuti transaksi awalnya.
  Future<int> updateTransaction(CashTransaction tx) async {
    if (tx.id == null) {
      throw ArgumentError('Transaction id cannot be null for update');
    }
    final db = await database;
    return db.transaction((txn) async {
      final count = await txn.update(
        'transactions',
        tx.toMap(),
        where: 'id = ?',
        whereArgs: [tx.id],
      );
      await txn.update(
        'debts',
        {'amount': tx.amount},
        where: 'transaction_id = ? AND is_paid = 0',
        whereArgs: [tx.id],
      );
      return count;
    });
  }

  /// Menghapus transaksi pelunasan membuat hutangnya belum lunas lagi.
  /// Menghapus transaksi awal hanya melepas tautan: catatan hutang tetap ada.
  Future<int> deleteTransaction(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.update(
        'debts',
        {'transaction_id': null},
        where: 'transaction_id = ?',
        whereArgs: [id],
      );
      await txn.update(
        'debts',
        {'is_paid': 0, 'paid_at': null, 'settlement_transaction_id': null},
        where: 'settlement_transaction_id = ?',
        whereArgs: [id],
      );
      return txn.delete('transactions', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<CashTransaction>> getTransactions({
    DateTime? start,
    DateTime? end,
    TransactionType? type,
    CashCategory? category,
    String? query,
    int? limit,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (start != null) {
      whereClauses.add('transaction_at >= ?');
      whereArgs.add(start.millisecondsSinceEpoch);
    }
    if (end != null) {
      whereClauses.add('transaction_at <= ?');
      whereArgs.add(end.millisecondsSinceEpoch);
    }
    if (type != null) {
      whereClauses.add('type = ?');
      whereArgs.add(type.dbValue);
    }
    if (category != null) {
      whereClauses.add('category = ?');
      whereArgs.add(category.dbValue);
    }
    if (query != null && query.trim().isNotEmpty) {
      whereClauses.add('LOWER(description) LIKE ?');
      whereArgs.add('%${query.trim().toLowerCase()}%');
    }

    final rows = await db.query(
      'transactions',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'transaction_at DESC, id DESC',
      limit: limit,
    );

    return rows.map(CashTransaction.fromMap).toList();
  }

  // --- Daily Balances ---

  Future<void> setOpeningBalance(DateTime date, int openingBalance) async {
    final db = await database;
    final dateKey = formatDateKey(date);
    await db.insert(
      'daily_balances',
      {
        'date_key': dateKey,
        'opening_balance': openingBalance,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int?> getManualOpeningBalance(String dateKey) async {
    final db = await database;
    final rows = await db.query(
      'daily_balances',
      where: 'date_key = ?',
      whereArgs: [dateKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['opening_balance'] as num).toInt();
  }

  Future<DailyBalance> getDailyBalanceSummary(DateTime date) async {
    final db = await database;
    final dateKey = formatDateKey(date);
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

    final manualOpening = await getManualOpeningBalance(dateKey);
    int openingBalance;
    final bool isManualOpening = manualOpening != null;

    if (manualOpening != null) {
      openingBalance = manualOpening;
    } else {
      final prevManualRows = await db.query(
        'daily_balances',
        where: 'date_key < ?',
        whereArgs: [dateKey],
        orderBy: 'date_key DESC',
        limit: 1,
      );

      int baseBalance = 0;
      int fromMs = 0;

      if (prevManualRows.isNotEmpty) {
        final prevKey = prevManualRows.first['date_key'] as String;
        baseBalance = (prevManualRows.first['opening_balance'] as num).toInt();
        final prevDate = parseDateKey(prevKey);
        fromMs = DateTime(prevDate.year, prevDate.month, prevDate.day)
            .millisecondsSinceEpoch;
      }

      final carryRows = await db.rawQuery(
        '''
        SELECT
          COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS inc,
          COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS exp
        FROM transactions
        WHERE transaction_at >= ? AND transaction_at < ?
        ''',
        [fromMs, dayStart.millisecondsSinceEpoch],
      );

      final prevInc = (carryRows.first['inc'] as num).toInt();
      final prevExp = (carryRows.first['exp'] as num).toInt();
      openingBalance = baseBalance + prevInc - prevExp;
    }

    final todayRows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS inc,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS exp
      FROM transactions
      WHERE transaction_at >= ? AND transaction_at <= ?
      ''',
      [dayStart.millisecondsSinceEpoch, dayEnd.millisecondsSinceEpoch],
    );

    final totalIncome = (todayRows.first['inc'] as num).toInt();
    final totalExpense = (todayRows.first['exp'] as num).toInt();

    return DailyBalance(
      dateKey: dateKey,
      openingBalance: openingBalance,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      isManualOpening: isManualOpening,
    );
  }

  // --- Reports & Insights ---

  Future<List<PeriodReportSummary>> getDailyReports({int limit = 30}) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        strftime('%Y-%m-%d', transaction_at / 1000, 'unixepoch', 'localtime') AS period_key,
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS total_income,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS total_expense,
        COUNT(*) AS tx_count
      FROM transactions
      GROUP BY period_key
      ORDER BY period_key DESC
      LIMIT ?
      ''',
      [limit],
    );

    final results = <PeriodReportSummary>[];
    for (final row in rows) {
      final key = row['period_key'] as String;
      final date = parseDateKey(key);
      final balance = await getDailyBalanceSummary(date);
      results.add(
        PeriodReportSummary(
          periodKey: key,
          label: AppFormatters.formatDateOnly(date),
          totalIncome: (row['total_income'] as num).toInt(),
          totalExpense: (row['total_expense'] as num).toInt(),
          transactionCount: (row['tx_count'] as num).toInt(),
          openingBalance: balance.openingBalance,
          closingBalance: balance.closingBalance,
        ),
      );
    }
    return results;
  }

  Future<List<PeriodReportSummary>> getMonthlyReports({int? year}) async {
    final db = await database;
    final whereClause = year != null
        ? "WHERE strftime('%Y', transaction_at / 1000, 'unixepoch', 'localtime') = ?"
        : '';
    final args = year != null ? [year.toString()] : <Object?>[];

    final rows = await db.rawQuery(
      '''
      SELECT
        strftime('%Y-%m', transaction_at / 1000, 'unixepoch', 'localtime') AS period_key,
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS total_income,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS total_expense,
        COUNT(*) AS tx_count
      FROM transactions
      $whereClause
      GROUP BY period_key
      ORDER BY period_key DESC
      ''',
      args,
    );

    return rows.map((row) {
      final key = row['period_key'] as String;
      final parts = key.split('-');
      final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]));
      return PeriodReportSummary(
        periodKey: key,
        label: AppFormatters.formatMonthYear(dt),
        totalIncome: (row['total_income'] as num).toInt(),
        totalExpense: (row['total_expense'] as num).toInt(),
        transactionCount: (row['tx_count'] as num).toInt(),
      );
    }).toList();
  }

  Future<List<PeriodReportSummary>> getYearlyReports() async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        strftime('%Y', transaction_at / 1000, 'unixepoch', 'localtime') AS period_key,
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS total_income,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS total_expense,
        COUNT(*) AS tx_count
      FROM transactions
      GROUP BY period_key
      ORDER BY period_key DESC
      ''',
    );

    return rows.map((row) {
      final key = row['period_key'] as String;
      return PeriodReportSummary(
        periodKey: key,
        label: 'Tahun $key',
        totalIncome: (row['total_income'] as num).toInt(),
        totalExpense: (row['total_expense'] as num).toInt(),
        transactionCount: (row['tx_count'] as num).toInt(),
      );
    }).toList();
  }

  Future<Map<CashCategory, int>> getExpenseTotalsByCategory() async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT category, COALESCE(SUM(amount), 0) AS total
      FROM transactions
      WHERE type = 'expense'
      GROUP BY category
      ORDER BY total DESC
      ''',
    );
    final result = <CashCategory, int>{};
    for (final row in rows) {
      final cat = CashCategory.fromDb(row['category'] as String?);
      result[cat] = (row['total'] as num).toInt();
    }
    return result;
  }

  // --- Debts (Hutang & Piutang) ---

  Future<int> insertDebt(DebtRecord debt) async {
    final db = await database;
    return db.insert('debts', debt.toMap());
  }

  /// Menyimpan transaksi beserta hutang/piutangnya; keduanya atau tidak sama
  /// sekali.
  Future<void> insertTransactionWithDebt(
    CashTransaction tx,
    DebtRecord debt,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final txId = await txn.insert('transactions', tx.toMap());
      await txn.insert('debts', debt.copyWith(transactionId: txId).toMap());
    });
  }

  /// Menandai lunas, dengan [settlement] sebagai transaksi kas bila diberikan.
  /// Status dibaca ulang di dalam transaksi database supaya ketukan ganda tidak
  /// mencatat pelunasan dua kali.
  Future<void> settleDebt(
    int debtId, {
    required DateTime paidAt,
    CashTransaction? settlement,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final unpaid = await txn.query(
        'debts',
        where: 'id = ? AND is_paid = 0',
        whereArgs: [debtId],
      );
      if (unpaid.isEmpty) return;
      final settlementId = settlement == null
          ? null
          : await txn.insert('transactions', settlement.toMap());
      await txn.update(
        'debts',
        {
          'is_paid': 1,
          'paid_at': paidAt.millisecondsSinceEpoch,
          'settlement_transaction_id': settlementId,
        },
        where: 'id = ?',
        whereArgs: [debtId],
      );
    });
  }

  Future<int> updateDebt(DebtRecord debt) async {
    if (debt.id == null) {
      throw ArgumentError('Debt id cannot be null for update');
    }
    final db = await database;
    return db.update(
      'debts',
      debt.toMap(),
      where: 'id = ?',
      whereArgs: [debt.id],
    );
  }

  Future<int> deleteDebt(int id) async {
    final db = await database;
    return db.delete('debts', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<DebtRecord>> getDebts({
    DebtType? debtType,
    bool? isPaid,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (debtType != null) {
      whereClauses.add('debt_type = ?');
      whereArgs.add(debtType.dbValue);
    }
    if (isPaid != null) {
      whereClauses.add('is_paid = ?');
      whereArgs.add(isPaid ? 1 : 0);
    }

    final rows = await db.query(
      'debts',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'is_paid ASC, created_at DESC, id DESC',
    );
    return rows.map(DebtRecord.fromMap).toList();
  }

  // --- Budgets (Anggaran Bulanan) ---

  Future<void> setBudget(CashCategory category, int monthlyLimit) async {
    final db = await database;
    await db.insert(
      'budgets',
      {
        'category': category.dbValue,
        'monthly_limit': monthlyLimit,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBudget(CashCategory category) async {
    final db = await database;
    await db.delete(
      'budgets',
      where: 'category = ?',
      whereArgs: [category.dbValue],
    );
  }

  Future<List<BudgetItem>> getBudgetsForMonth(DateTime month) async {
    final db = await database;
    final budgetRows = await db.query('budgets');
    if (budgetRows.isEmpty) return [];

    final start = DateTime(month.year, month.month, 1).millisecondsSinceEpoch;
    final end = DateTime(month.year, month.month + 1, 0, 23, 59, 59, 999)
        .millisecondsSinceEpoch;

    final spentRows = await db.rawQuery(
      '''
      SELECT category, COALESCE(SUM(amount), 0) AS total
      FROM transactions
      WHERE type = 'expense' AND transaction_at >= ? AND transaction_at <= ?
      GROUP BY category
      ''',
      [start, end],
    );

    final spentMap = <CashCategory, int>{};
    for (final row in spentRows) {
      final cat = CashCategory.fromDb(row['category'] as String?);
      spentMap[cat] = (row['total'] as num).toInt();
    }

    final items = budgetRows.map((row) {
      final cat = CashCategory.fromDb(row['category'] as String?);
      final limit = (row['monthly_limit'] as num).toInt();
      return BudgetItem(
        category: cat,
        monthlyLimit: limit,
        spentThisMonth: spentMap[cat] ?? 0,
      );
    }).toList();

    items.sort((a, b) => b.ratio.compareTo(a.ratio));
    return items;
  }

  // --- Settings & Clear ---

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('daily_balances');
      await txn.delete('debts');
    });
  }
}
