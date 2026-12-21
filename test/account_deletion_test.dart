import 'package:falimees/data/store.dart';
import 'package:falimees/features/shell.dart';
import 'package:falimees/theme/falimees_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final role in ['manager', 'admin']) {
    testWidgets('$role can submit deletion in app without an email composer', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FalimeesStore(null, demoEnabled: true);
      await store.enterDemo(role);
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AppShell(store: store),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('More').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Settings'));
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Account deletion'));
      await tester.tap(find.text('Account deletion'));
      await tester.pumpAndSettle();
      expect(find.text('Request account deletion'), findsOneWidget);
      expect(find.text('Email deletion request'), findsNothing);
      await tester.tap(find.text('Request deletion'));
      await tester.pumpAndSettle();
      final requests = store.snapshot!
          .rows('records')
          .where(
            (r) =>
                r['kind'] == 'deletion' &&
                r['created_by'] == store.snapshot!.profile['id'],
          );
      expect(requests, hasLength(1));
      expect(requests.single['resident_id'], store.snapshot!.profile['id']);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    });
  }
}
