import 'package:falimees/data/store.dart';
import 'package:falimees/features/shell.dart';
import 'package:falimees/theme/falimees_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('client preview switches between all three demo roles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = FalimeesStore(null, demoEnabled: true);
    await store.enterDemo('resident');
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: AppShell(store: store),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    for (final entry in [
      ('manager', 'Manager demo'),
      ('admin', 'Admin demo'),
      ('resident', 'Resident demo'),
    ]) {
      await tester.tap(find.byTooltip('Switch demo role'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in ['Resident demo', 'Manager demo', 'Admin demo']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text(entry.$2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(store.demoRole, entry.$1);
      expect(store.role, entry.$1);
      expect(find.text('Demo workspace · sample data only'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
}
