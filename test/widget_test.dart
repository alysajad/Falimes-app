import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:falimees/features/services_carousel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:falimees/data/store.dart';
import 'package:falimees/data/models.dart';
import 'package:falimees/features/shell.dart';
import 'package:falimees/features/laundry.dart';
import 'package:falimees/features/auth_screen.dart';
import 'package:falimees/features/greeting_mascot.dart';
import 'package:falimees/features/animated_property_art.dart';
import 'package:falimees/features/resident_navigation.dart';
import 'package:falimees/features/resident_payments.dart';
import 'package:falimees/features/resident_profile.dart';
import 'package:falimees/features/profile_editor.dart';
import 'package:falimees/data/profile_values.dart';
import 'package:falimees/theme/falimees_theme.dart';
import 'package:falimees/shared/csv_export.dart';

void main() {
  testWidgets(
    'profile editor validates phones and stages pictures on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FalimeesStore(null);
      await store.enterDemo('resident');
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: ProfileEditor(store: store),
        ),
      );
      await tester.pumpAndSettle();
      final phone = find.widgetWithText(TextFormField, 'Phone');
      await tester.ensureVisible(phone);
      await tester.enterText(phone, '1234');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Include + and country code (8–15 digits).'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Change picture'));
      await tester.tap(find.text('Change picture'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Headwrap avatar'));
      await tester.tap(find.text('Headwrap avatar'));
      await tester.pumpAndSettle();
      expect(store.snapshot!.profile['avatar_id'], 'woman');
      expect(store.snapshot!.profile['phone'], '+919000000000');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    },
  );
  test('international phone format accepts country codes and rejects local or malformed values', () {
    for (final value in [
      '+91 98765 43210',
      '+44 7700 900123',
      '+1 (202) 555-0123',
    ]) {
      expect(phoneError(value), isNull);
    }
    for (final value in [
      '',
      '9876543210',
      '+0123456789',
      '+44ABC1234567',
      '+123',
      '+1234567890123456',
    ]) {
      expect(phoneError(value), isNotNull);
    }
    expect(phoneError('', required: false), isNull);
    expect(normalizedPhone('+1 (202) 555-0123'), '+12025550123');
  });
  testWidgets(
    'profile disclosures keep private controls accessible with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final actions = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ResidentProfile(
                profile: const {
                  'full_name': 'Ava Thomas',
                  'email': 'resident@example.test',
                  'identity_status': 'verified',
                },
                propertyName: 'Garden House',
                room: 'Room 101 · Bed A',
                checkedIn: '12 Aug 2026',
                attachments: const Text('Private attachment'),
                onEdit: () => actions.add('edit'),
                onUpload: () => actions.add('upload'),
                onNotifications: () => actions.add('notifications'),
                onEnablePush: () => actions.add('push'),
                onDeleteRequest: () => actions.add('delete'),
                onSignOut: () => actions.add('signout'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Upload ID image'), findsNothing);
      expect(find.text('Request account deletion'), findsOneWidget);
      expect(find.text('Fingerprint registration'), findsNothing);
      for (final title in ['Identity documents', 'Notifications']) {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }
      expect(actions, isEmpty);
      for (final title in [
        'Edit profile',
        'Upload ID image',
        'View notifications',
        'Enable mobile notifications',
        'Request account deletion',
        'Sign out',
      ]) {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }
      expect(actions, [
        'edit',
        'upload',
        'notifications',
        'push',
        'delete',
        'signout',
      ]);
      expect(find.text('Private attachment'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('payment ledger remains usable at narrow width with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    JsonRow? submitted;
    JsonRow? opened;
    final charge = <String, dynamic>{
      'id': 'rent',
      'label': 'Monthly rent',
      'balance': 500000,
      'amount': 750000,
      'due_on': '2026-12-12',
    };
    final payment = <String, dynamic>{
      'id': 'submission',
      'amount': 250000,
      'paid_on': '2026-12-10',
      'reference': 'UPI123456789012',
      'status': 'submitted',
    };
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ResidentPayments(
              balance: 500000,
              charges: [charge],
              payments: [payment],
              onSubmit: (row) => submitted = row,
              onOpenPayment: (row) => opened = row,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Send payment details'));
    await tester.tap(find.text('Send payment details'));
    expect(submitted, same(charge));
    await tester.ensureVisible(find.text('₹2,500'));
    await tester.tap(find.text('₹2,500'));
    expect(opened, same(payment));
    expect(find.text('submitted'), findsOneWidget);
    expect(find.text('₹5,000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: AppShell(store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hey, Ava!'), findsOneWidget);
    expect(find.text('Room'), findsNothing);
    await tester.ensureVisible(find.text('Due'));
    await tester.tap(find.text('Due'));
    await tester.pumpAndSettle();
    expect(find.text('Rent & payments'), findsOneWidget);
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View my stay'));
    await tester.tap(find.text('View my stay'));
    await tester.pumpAndSettle();
    expect(find.text('Your stay'), findsOneWidget);
    expect(find.text('Room 101 · Bed A'), findsOneWidget);
    await tester.tap(find.text('Payments').last);
    await tester.pumpAndSettle();
    expect(find.text('Rent & payments'), findsOneWidget);
    expect(find.text('Send payment details'), findsOneWidget);
    await tester.tap(find.text('Services').last);
    await tester.pumpAndSettle();
    expect(find.byType(ServicesCarousel), findsOneWidget);
    expect(tester.takeException(), isNull);
    store.dispose();
  });
  testWidgets('floating navigation clears Android system controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: falimeesTheme(),
        home: StatefulBuilder(
          builder: (context, update) => Scaffold(
            bottomNavigationBar: ResidentNavigation(
              selectedIndex: selected,
              onSelected: (value) => update(() => selected = value),
            ),
          ),
        ),
      ),
    );
    final surface = tester.getRect(
      find.byKey(const ValueKey('resident-nav-surface')),
    );
    expect(surface.left, 24);
    expect(surface.right, 296);
    expect(surface.bottom, 654);
    expect(surface.height, 68);
    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    expect(selected, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'resident transitions reset scrolling and handle quick tab changes',
    (tester) async {
      final store = FalimeesStore(null);
      await store.enterDemo('resident');
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: AppShell(store: store),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -200),
      );
      await tester.tap(find.text('Payments').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Rent & payments'), findsOneWidget);
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.pixels, 0);
      await tester.tap(find.text('Services').last);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Me').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Your stay'), findsOneWidget);
      expect(find.byType(ServicesCarousel), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    },
  );

  testWidgets(
    'service carousel supports swipe, wheel, keyboard and opening selection',
    (tester) async {
      String? opened;
      const choices = [
        ServiceChoice(
          'laundry',
          'Laundry',
          Icons.local_laundry_service_outlined,
          'Choose a wash slot.',
        ),
        ServiceChoice(
          'ticket',
          'Support',
          Icons.chat_bubble_outline,
          'Get help.',
        ),
        ServiceChoice(
          'content',
          'Rules',
          Icons.menu_book_outlined,
          'House rules.',
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ServicesCarousel(
                items: choices,
                onOpen: (id) => opened = id,
              ),
            ),
          ),
        ),
      );
      final stage = find.byKey(const ValueKey('service-stage'));
      await tester.drag(stage, Offset(-tester.getSize(stage).width * .75, 0));
      await tester.pumpAndSettle();
      expect(find.text('Open support'), findsOneWidget);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(stage),
          scrollDelta: const Offset(0, 100),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open rules'), findsOneWidget);
      await tester.tap(stage);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.text('Open support'), findsOneWidget);
      await tester.ensureVisible(find.text('Open support'));
      await tester.tap(find.text('Open support'));
      expect(opened, 'ticket');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'service previews select instantly with reduced motion at 320 pixels',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ServicesCarousel(
                  items: const [
                    ServiceChoice(
                      'laundry',
                      'Laundry',
                      Icons.local_laundry_service_outlined,
                      'Choose a wash slot.',
                    ),
                    ServiceChoice(
                      'ticket',
                      'Complaints & support',
                      Icons.chat_bubble_outline,
                      'Get help.',
                    ),
                  ],
                  onOpen: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Select Complaints & support'));
      await tester.pumpAndSettle();
      expect(find.text('Open support'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'full-screen services stays usable with large text on a short screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 520);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.6),
            ),
            child: Scaffold(
              body: ServicesCarousel(
                items: const [
                  ServiceChoice(
                    'laundry',
                    'Laundry',
                    Icons.local_laundry_service_outlined,
                    'Choose a wash slot.',
                  ),
                  ServiceChoice(
                    'ticket',
                    'Complaints & support',
                    Icons.chat_bubble_outline,
                    'Tell us what needs a little care.',
                  ),
                ],
                onOpen: (_) {},
              ),
            ),
          ),
        ),
      );
      final screen = find.byKey(const ValueKey('services-white-screen'));
      expect(tester.getRect(screen).width, 320);
      expect(tester.widget<ColoredBox>(screen).color, Colors.white);
      await tester.ensureVisible(
        find.bySemanticsLabel('Select Complaints & support'),
      );
      await tester.tap(find.bySemanticsLabel('Select Complaints & support'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Open support'));
      expect(find.text('Open support'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'curved service strip snaps to the centered choice and opens it',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? opened;
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: Scaffold(
            body: ServicesCarousel(
              items: const [
                ServiceChoice(
                  'laundry',
                  'Laundry',
                  Icons.local_laundry_service_outlined,
                  'Choose a wash slot.',
                ),
                ServiceChoice(
                  'ticket',
                  'Support',
                  Icons.chat_bubble_outline,
                  'Get help.',
                ),
                ServiceChoice(
                  'leave',
                  'Leave',
                  Icons.door_back_door_outlined,
                  'Plan your time away.',
                ),
              ],
              onOpen: (id) => opened = id,
            ),
          ),
        ),
      );
      final strip = find.byKey(const ValueKey('service-previews'));
      final gesture = await tester.startGesture(tester.getCenter(strip));
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-80, 0));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Open support'), findsOneWidget);
      expect(
        tester.getCenter(find.byKey(const ValueKey('service-arc-ticket'))).dx,
        closeTo(195, 1),
      );
      await tester.tap(find.text('Open support'));
      expect(opened, 'ticket');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mascot waves and hops, and respects reduced motion', (
    tester,
  ) async {
    Widget scene(bool reduced) => MaterialApp(
      theme: falimeesTheme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Scaffold(body: GreetingMascot()),
      ),
    );
    await tester.pumpWidget(scene(false));
    await tester.pump(const Duration(milliseconds: 450));
    Transform hop() =>
        tester.widget<Transform>(find.byKey(const ValueKey('mascot-hop')));
    Transform wave() =>
        tester.widget<Transform>(find.byKey(const ValueKey('mascot-wave')));
    expect(hop().transform.getTranslation().y, lessThan(0));
    expect(wave().transform.storage[1], isNot(closeTo(0, .001)));
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 450));
    expect(hop().transform.getTranslation().y, lessThan(0));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.tap(find.byType(GreetingMascot));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(hop().transform.getTranslation().y, lessThan(0));
    await tester.pumpWidget(scene(true));
    await tester.pumpAndSettle();
    expect(hop().transform.getTranslation().y, 0);
    expect(wave().transform.storage[1], 0);
    await tester.pump(const Duration(seconds: 10));
    expect(hop().transform.getTranslation().y, 0);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('property floats continuously and stops for reduced motion', (
    tester,
  ) async {
    Widget scene(bool reduced) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Scaffold(body: AnimatedPropertyArt(height: 160)),
      ),
    );
    await tester.pumpWidget(scene(false));
    await tester.pump(const Duration(milliseconds: 1200));
    Transform floating() =>
        tester.widget<Transform>(find.byKey(const ValueKey('property-float')));
    expect(floating().transform.getTranslation().y, lessThan(0));
    await tester.pump(const Duration(seconds: 6));
    expect(floating().transform.getTranslation().y, lessThan(0));
    await tester.pumpWidget(scene(true));
    await tester.pumpAndSettle();
    expect(floating().transform.getTranslation().y, 0);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  test('laundry booking window ends at tomorrow midnight in hostel time', () {
    final now = DateTime.parse('2026-12-11T18:00:00Z');
    expect(
      laundryWithinWindow(DateTime.parse('2026-12-12T18:29:00Z'), now),
      isTrue,
    );
    expect(
      laundryWithinWindow(DateTime.parse('2026-12-12T18:30:00Z'), now),
      isFalse,
    );
    expect(laundryWithinWindow(now, now), isFalse);
  });
  testWidgets(
    'laundry clock hides names, blocks occupied hours and books tomorrow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final store = FalimeesStore(null);
      await store.enterDemo('resident');
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: LaundryBooking(store: store),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tomorrow'));
      await tester.pumpAndSettle();
      final occupied = find.bySemanticsLabel('10:00 AM, Booked');
      await tester.ensureVisible(occupied);
      await tester.tap(occupied);
      await tester.pumpAndSettle();
      expect(find.text('BOOKED'), findsOneWidget);
      expect(find.textContaining('Isha'), findsNothing);
      final blocked = find.widgetWithText(FilledButton, 'Choose another hour');
      expect(tester.widget<FilledButton>(blocked).onPressed, isNull);
      final book = find.widgetWithText(FilledButton, 'Book this hour');
      final free = find.bySemanticsLabel('9:00 AM, Available');
      await tester.ensureVisible(free);
      await tester.tap(free);
      await tester.pumpAndSettle();
      await tester.ensureVisible(book);
      await tester.tap(book);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
      await tester.pumpAndSettle();
      expect(
        store.snapshot!
            .rows('reservations')
            .where(
              (r) => r['resident_id'] == 'ava' && r['status'] == 'reserved',
            )
            .single['slot_id'],
        'slot-1-9-1',
      );
      expect(find.text('Already booked tomorrow'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      semantics.dispose();
      store.dispose();
    },
  );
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: AppShell(store: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Salaries'), findsNothing);
    expect(tester.takeException(), isNull);
    store.dispose();
  });
  testWidgets(
    'manager mobile navigation keeps work and account tools reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FalimeesStore(null);
      await store.enterDemo('manager');
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: AppShell(store: store),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Needs attention'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cleaning & waste'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Evening waste collection'));
      await tester.pumpAndSettle();
      expect(find.text('Record details'), findsOneWidget);
      expect(find.text('Mark completed'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Finance'), findsOneWidget);
      await tester.tap(find.text('Finance'));
      await tester.pumpAndSettle();
      expect(find.text('Payment desk'), findsOneWidget);
      expect(find.text('Salaries'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    },
  );
  testWidgets(
    'admin navigation exposes finance and grouped access controls at large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FalimeesStore(null);
      await store.enterDemo('admin');
      await tester.pumpWidget(
        MaterialApp(
          theme: falimeesTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: AppShell(store: store),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Approval desk'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Finance').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Salaries'));
      await tester.tap(find.text('Salaries'));
      await tester.pumpAndSettle();
      expect(find.text('Add'), findsOneWidget);
      await tester.tap(find.text('More').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Settings'));
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Manage property assignments'), findsOneWidget);
      await tester.ensureVisible(find.text('Storage & retention'));
      await tester.tap(find.text('Storage & retention'));
      await tester.pumpAndSettle();
      expect(find.text('Configure retention policy'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    },
  );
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
