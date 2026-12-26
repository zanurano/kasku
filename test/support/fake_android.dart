import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/services/backup_reminder_service.dart';

/// Meniru sisi Android: pemilih file restore, alarm, dan izin notifikasi.
class FakeAndroid {
  /// File yang "dipilih" pengguna saat restore; null berarti dibatalkan.
  String? pickedFile;
  bool notificationGranted = true;
  final List<MethodCall> calls = [];

  static const _app = MethodChannel('com.kasku.app/settings');
  static const _permission =
      MethodChannel('flutter.baseflow.com/permissions/methods');

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void install() {
    BackupReminderService.debugIsAndroid = true;
    _messenger.setMockMethodCallHandler(_app, (call) async {
      calls.add(call);
      if (call.method == 'restoreDatabase') {
        if (pickedFile == null) return false;
        await File(pickedFile!).copy((call.arguments as Map)['dbPath'] as String);
      }
      return true;
    });
    _messenger.setMockMethodCallHandler(_permission, (call) async {
      final status = notificationGranted ? 1 : 0;
      if (call.method == 'requestPermissions') {
        return {for (final p in call.arguments as List) p as int: status};
      }
      return status;
    });
  }

  void uninstall() {
    BackupReminderService.debugIsAndroid = null;
    _messenger.setMockMethodCallHandler(_app, null);
    _messenger.setMockMethodCallHandler(_permission, null);
  }

  Iterable<String> get methods => calls.map((c) => c.method);
}
