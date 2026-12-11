import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:falimees/data/store.dart';
import 'package:falimees/data/models.dart';
import 'package:falimees/features/shell.dart';
import 'package:falimees/features/auth_screen.dart';
import 'package:falimees/theme/falimees_theme.dart';
import 'package:falimees/shared/csv_export.dart';

void main() {
  test('money parsing preserves paise and rejects invalid input', () {
    expect(parsePaise('1,234.50'), 123450);
    expect(parsePaise('0.01'), 1);
    for (final input in ['-2', '1.234', 'NaN', '1e5', '0']) {
      expect(() => parsePaise(input), throwsFormatException);
    }
  });
  test('CSV escapes formulas, quotes and line breaks', () {
    expect(csvCell('=SUM(A1)'), '"\'=SUM(A1)"');
    expect(csvCell('a"b'), '"a""b"');
    expect(
      toCsv([
        {'property': 'House', 'amount': 100},
      ]),
      contains('House'),
    );
  });
  testWidgets('resident can navigate home, payments and services', (
    tester,
  ) async {
    final store = FalimeesStore(null);
    await store.enterDemo('resident');
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: AppShell(store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hello, Ava.'), findsOneWidget);
    await tester.tap(find.text('Payments').last);
    await tester.pumpAndSettle();
    expect(find.text('YOUR RENT, AT A GLANCE.'), findsOneWidget);
    expect(find.text('Send payment details'), findsOneWidget);
    await tester.tap(find.text('Services').last);
    await tester.pumpAndSettle();
    expect(find.text('EVERYDAY LIVING'), findsOneWidget);
    expect(tester.takeException(), isNull);
    store.dispose();
  });
  testWidgets('staff dashboard exposes review queues', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = FalimeesStore(null);
    await store.enterDemo('manager');
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: AppShell(store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('THE APPROVAL DESK'), findsOneWidget);
    expect(find.text('Salaries'), findsNothing);
    expect(tester.takeException(), isNull);
    store.dispose();
  });
  testWidgets('login at narrow width has an explicit demo boundary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = FalimeesStore(null);
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: AuthScreen(store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Explore a separate demo. No real data or payments.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    store.dispose();
  });
}
