import 'package:falimees/app/bootstrap.dart';
import 'package:falimees/data/store.dart';
import 'package:falimees/features/admissions.dart';
import 'package:falimees/features/auth_screen.dart';
import 'package:falimees/features/discovery.dart';
import 'package:falimees/theme/falimees_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('resident app opens search, staff portal still requires login', (
    t,
  ) async {
    final store = FalimeesStore(null);
    for (final staff in [false, true]) {
      await t.pumpWidget(
        ProviderScope(
          overrides: [storeProvider.overrideWithValue(store)],
          child: FalimeesApp(key: ValueKey(staff), staffPortal: staff),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(staff ? AuthScreen : Discovery), findsOneWidget);
    }
    await t.pumpWidget(const SizedBox());
    store.dispose();
  });
  testWidgets('search, apply, approve and hand over one bed request', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = FalimeesStore(null);
    await t.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: Discovery(store: store),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String text) async {
      final target = find.text(text).last;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    expect(find.text('5 beds available'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Edappally');
    await t.pumpAndSettle();
    expect(find.text('Garden House'), findsNothing);
    await tap('View details');
    await t.scrollUntilVisible(
      find.text('Join waiting list'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Join waiting list'), findsOneWidget);
    await t.scrollUntilVisible(
      find.byType(BackButton),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'garden');
    await t.pumpAndSettle();
    await tap('View details');
    await t.scrollUntilVisible(
      find.text('Apply now'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap('Apply now');
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), 'Test Applicant');
    await t.enterText(fields.at(1), '9123456789');
    await t.enterText(fields.at(2), 'new@example.test');
    await tap('Send application');
    expect(find.text('Please acknowledge the privacy policy.'), findsOneWidget);
    await t.ensureVisible(find.byType(Checkbox));
    await t.pumpAndSettle();
    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    await tap('Send application');
    expect(find.text('Application received'), findsOneWidget);
    await tap('Done');
    await t.pumpWidget(const SizedBox());
    await store.enterDemo('manager');
    expect(store.snapshot!.rows('applications'), isEmpty);
    await expectLater(store.invite({'role': 'resident'}), throwsException);
    await store.enterDemo('admin');
    await t.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: store,
              builder: (_, _) =>
                  Admissions(store: store, property: null, onBookings: () {}),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap('Approve access');
    await tap('Approve access');
    final count = store.snapshot!.rows('bookings').length;
    await tap('Simulate activation');
    await t.pumpWidget(const SizedBox());
    await store.enterDemo('manager');
    expect(
      store.snapshot!.rows('applications').single['email'],
      'new@example.test',
    );
    expect(store.snapshot!.rows('bookings').length, count + 1);
    store.dispose();
  });
}
