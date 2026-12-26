import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import 'database_helper.dart';

class BackupReminderService {
  static const MethodChannel _channel = MethodChannel('com.kasku.app/settings');

  static Future<String?> backupDatabase(DatabaseHelper db) async {
    if (!Platform.isAndroid) return null;
    await db.checkpointAndClose();
    final dbPath = await db.getDatabaseFilePath();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'kasku_backup_$stamp.db';
    return _channel.invokeMethod<String>('backupDatabase', {
      'dbPath': dbPath,
      'fileName': fileName,
    });
  }

  static Future<bool> restoreDatabase(DatabaseHelper db) async {
    if (!Platform.isAndroid) return false;
    await db.checkpointAndClose();
    final dbPath = await db.getDatabaseFilePath();
    final restored = await _channel.invokeMethod<bool>('restoreDatabase', {
      'dbPath': dbPath,
    });
    return restored == true;
  }

  static Future<bool> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    if (!Platform.isAndroid) return false;
    var status = await Permission.notification.status;
    if (!status.isGranted) {
      status = await Permission.notification.request();
    }
    if (!status.isGranted) {
      return false;
    }
    final ok = await _channel.invokeMethod<bool>('scheduleDailyReminder', {
      'hour': hour,
      'minute': minute,
    });
    return ok == true;
  }

  static Future<void> cancelDailyReminder() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod('cancelDailyReminder');
  }

  /// Simple deterministic salted hash for local 4-digit PIN (not cryptographic server auth).
  static String hashPin(String pin) {
    final input = 'kasku_pin_v1:$pin';
    var hash = 0x811c9dc5;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
