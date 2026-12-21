import 'package:falimees/data/store.dart';
import 'package:falimees/features/auth_screen.dart';
import 'package:falimees/features/public_pages.dart';
import 'package:falimees/theme/falimees_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('disabled demo cannot be entered through store calls', () async {
    final store = FalimeesStore(null, demoEnabled: false);
    await expectLater(store.enterDemo('admin'), throwsStateError);
    expect(store.loggedIn, isFalse);
    expect(store.snapshot, isNull);
    store.dispose();
  });
  testWidgets('production-style sign-in has legal links but no demo entry', (
    tester,
  ) async {
    final store = FalimeesStore(null, demoEnabled: false);
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: AuthScreen(store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Resident demo'), findsNothing);
    expect(find.text('Admin demo'), findsNothing);
    expect(find.text('Account deletion'), findsOneWidget);
    expect(find.text('Privacy'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
  testWidgets(
    'public deletion page opens without an account on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: const PublicPage(deletion: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Request Falimees account deletion'), findsOneWidget);
      expect(find.text('Request without the app'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
