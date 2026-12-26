import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    tempDir = await Directory.systemTemp.createTemp('kasku_widget_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
  });

  testWidgets('KaskuApp shows the bottom menu after the splash screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const KaskuApp());

    // The splash screen waits on the wall clock, so real time has to pass.
    for (var i = 0; i < 40 && find.text('Beranda').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    for (final label in ['Beranda', 'Riwayat', 'Suara', 'Laporan', 'Profil']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byIcon(Icons.mic_rounded), findsWidgets);
  });
}
