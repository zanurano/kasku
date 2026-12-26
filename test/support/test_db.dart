import 'dart:io';

import 'package:kasku/services/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Database berbasis file di folder sementara. `:memory:` tidak dipakai karena
/// tiap pembukaan menghasilkan database kosong yang berbeda.
class TestDb {
  TestDb._(this.dir, this.helper);

  final Directory dir;
  final DatabaseHelper helper;

  String get path => '${dir.path}/kasku.db';

  static Future<TestDb> create() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('kasku_test');
    return TestDb._(dir, DatabaseHelper.withPath('${dir.path}/kasku.db'));
  }

  Future<void> dispose() async {
    await helper.close();
    await dir.delete(recursive: true);
  }
}
