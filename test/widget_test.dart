import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/main.dart';

void main() {
  testWidgets('KaskuApp renders NavigationBar', (WidgetTester tester) async {
    await tester.pumpWidget(const KaskuApp());
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Laporan'), findsOneWidget);
  });
}
