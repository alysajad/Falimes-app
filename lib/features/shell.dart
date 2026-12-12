import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/falimees_theme.dart';
import 'forms.dart';
import 'manager_workspace.dart';
import 'laundry.dart';
import 'property_hero.dart';
import 'greeting_mascot.dart';
import 'resident_navigation.dart';
import 'resident_payments.dart';
import 'resident_profile.dart';
import 'profile_editor.dart';
import 'services_carousel.dart';
import '../shared/csv_export.dart';
import '../shared/service_artwork.dart';
import '../shared/profile_picture.dart';

const serviceInfo = <String, (String, IconData, String)>{
  'laundry': (
    'Laundry',
    Icons.local_laundry_service_outlined,
    'A fresh start, on your schedule.',
  ),
  'ticket': (
    'Complaints & support',
    Icons.chat_bubble_outline,
    'Tell us what needs a little care.',
  ),
  'leave': (
    'Leave requests',
    Icons.door_back_door_outlined,
    'Heading out? Keep your hostel in the loop.',
  ),
  'rating': (
    'Cleanliness',
    Icons.auto_awesome_outlined,
    'Help make shared spaces better.',
  ),
  'guest': (
    'Guest visits',
    Icons.people_outline,
    'Your visitors, all accounted for.',
  ),
  'content': (
    'Rules & notices',
    Icons.menu_book_outlined,
    'The things that make living together work.',
  ),
  'task': (
    'Cleaning & waste',
    Icons.cleaning_services_outlined,
    'Daily care for shared spaces.',
  ),
  'maintenance': (
    'Maintenance',
    Icons.handyman_outlined,
    'Track repairs from report to resolution.',
  ),
  'fingerprint': (
    'Fingerprint status',
    Icons.fingerprint,
    'Your registration at the hostel office.',
  ),
  'transfer': (
    'Transfer requests',
    Icons.swap_horiz,
    'A new room or a different hostel.',
  ),
  'deletion': (
    'Account requests',
    Icons.person_remove_outlined,
    'Review requests to remove an account.',
  ),
  'feedback': (
    'Reviewed feedback',
    Icons.rate_review_outlined,
    'Resident comments, reviewed for privacy.',
  ),
};

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store});
  final FalimeesStore store;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String page = '', financeTab = 'Payments', search = '';
  String? propertyFilter;
  FalimeesStore get store => widget.store;
  Snapshot get data => store.snapshot!;
  bool get staff => store.staff;
  bool get admin => store.admin;
  bool get manager => staff && !admin;
  JsonRow get profile => data.profile;
  String get current => page.isEmpty ? (staff ? 'Dashboard' : 'Home') : page;
  String? get property =>
      propertyFilter ??
      (data.rows('properties').length == 1
          ? data.rows('properties').first['id']
          : null);
  List<JsonRow> rows(String key) => data
      .rows(key)
      .where(
        (r) =>
            property == null ||
            r['property_id'] == null ||
            r['property_id'] == property,
      )
      .toList();
  List<JsonRow> records(String kind) =>
      rows('records').where((r) => r['kind'] == kind).toList();
  Map<String, String> options(
    String table,
    String field, {
    bool Function(JsonRow)? where,
  }) => {
    for (final r in data.rows(table).where(where ?? (_) => true))
      r['id'].toString(): r[field]?.toString() ?? 'Record',
  };
  FormFieldSpec propertyField() => FormFieldSpec(
    'property_id',
    'Hostel',
    type: 'choice',
    initial: property ?? profile['property_id'],
    choices: options('properties', 'name'),
  );
  FormFieldSpec residentField() => FormFieldSpec(
    'resident_id',
    'Resident',
    type: 'choice',
    choices: options(
      'profiles',
      'full_name',
      where: (p) =>
          p['role'] == 'resident' &&
          (property == null || p['property_id'] == property),
    ),
  );
  void go(String next) {
    setState(() {
      page = next;
      search = '';
    });
  }

  Future<JsonRow?> form(
    String title,
    String action,
    List<FormFieldSpec> fields, {
    JsonRow initial = const {},
    JsonRow Function(JsonRow)? transform,
    String? description,
    String button = 'Save',
    Future<JsonRow> Function(JsonRow)? submit,
  }) => showCommandForm(
    context,
    store,
    title: title,
    action: action,
    fields: fields,
    initial: initial,
    transform: transform,
    description: description,
    button: button,
    submit: submit,
  );
  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1024 && staff;
    final whiteServices = !staff && current == 'Services';
    final whitePage = manager
        ? current != 'Dashboard'
        : !staff && ['Services', 'Payments', 'Me'].contains(current);
    final navigation = staff
        ? [
            'Dashboard',
            'Properties',
            'Residents',
            'Bookings',
            'Finance',
            'Operations',
            'Reports',
            'Settings',
          ]
        : ['Home', 'Payments', 'Services', 'Me'];
    final selected = navigation.contains(current)
        ? navigation.indexOf(current)
        : staff
        ? 5
        : 2;
    final sidebar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 20, 10),
          child: Wordmark(size: 30),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 0, 16, 24),
          child: Eyebrow(admin ? 'Administration' : 'Property manager'),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              for (var i = 0; i < navigation.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    selected: selected == i,
                    selectedTileColor: Palette.limeTint,
                    selectedColor: Palette.ink,
                    leading: Icon(_navIcon(navigation[i])),
                    title: Text(navigation[i]),
                    onTap: () {
                      go(navigation[i]);
                      if (!wide) Navigator.pop(context);
                    },
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            onPressed: store.signOut,
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign out'),
          ),
        ),
      ],
    );
    return FreshBackdrop(
      child: Scaffold(
        backgroundColor: whitePage ? Colors.white : Colors.transparent,
        appBar: wide
            ? null
            : AppBar(
                backgroundColor: whitePage ? Colors.white : Colors.transparent,
                title: const Wordmark(size: 28),
                actions: [
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: showNotifications,
                    icon: const Icon(Icons.notifications_none),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: store.loading ? null : store.refresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
        drawer: staff && !wide
            ? Drawer(
                backgroundColor: Palette.background,
                child: SafeArea(child: sidebar),
              )
            : null,
        body: SafeArea(
          child: Row(
            children: [
              if (wide)
                Container(
                  width: 236,
                  decoration: const BoxDecoration(
                    color: Palette.surface,
                    border: Border(right: BorderSide(color: Palette.line)),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: sidebar,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    if (store.demo)
                      Container(
                        color: whitePage ? Colors.white : Palette.limeTint,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.science_outlined, size: 17),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Demo workspace · sample data only',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Switch demo role',
                              initialValue: store.demoRole,
                              onSelected: (role) async {
                                setState(() {
                                  page = '';
                                  propertyFilter = null;
                                });
                                await store.enterDemo(role);
                              },
                              itemBuilder: (_) => [
                                for (final r in [
                                  'resident',
                                  'manager',
                                  'admin',
                                ])
                                  PopupMenuItem(
                                    value: r,
                                    child: Text('${label(r)} demo'),
                                  ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      label(store.role),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const Icon(
                                      Icons.expand_more_rounded,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (wide)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            const Eyebrow('Falimees / your daily overview'),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Notifications',
                              onPressed: showNotifications,
                              icon: const Icon(Icons.notifications_none),
                            ),
                            IconButton(
                              tooltip: 'Refresh',
                              onPressed: store.loading ? null : store.refresh,
                              icon: const Icon(Icons.refresh),
                            ),
                            const SizedBox(width: 8),
                            CircleAvatar(
                              backgroundColor: Palette.forest,
                              foregroundColor: Palette.surface,
                              child: Text(
                                '${profile['full_name'] ?? 'F'}'.substring(
                                  0,
                                  1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (store.loading)
                      const LinearProgressIndicator(
                        minHeight: 2,
                        color: Palette.forest,
                      ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration:
                            admin || MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                for (final child in previousChildren)
                                  ExcludeSemantics(
                                    child: IgnorePointer(
                                      child: TickerMode(
                                        enabled: false,
                                        child: child,
                                      ),
                                    ),
                                  ),
                                ?currentChild,
                              ],
                            ),
                        child: whiteServices
                            ? KeyedSubtree(
                                key: const ValueKey('full-screen-services'),
                                child: services(),
                              )
                            : RefreshIndicator(
                                key: ValueKey('${store.role}:$current'),
                                onRefresh: store.refresh,
                                child: SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 32 : 20,
                                    wide ? 20 : 16,
                                    wide ? 32 : 20,
                                    32,
                                  ),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: manager
                                            ? 820
                                            : staff
                                            ? 1200
                                            : 760,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (staff &&
                                              !manager &&
                                              data
                                                  .rows('properties')
                                                  .isNotEmpty) ...[
                                            Align(
                                              alignment: Alignment.centerRight,
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      maxWidth: 280,
                                                    ),
                                                child:
                                                    DropdownButtonFormField<
                                                      String
                                                    >(
                                                      initialValue:
                                                          propertyFilter ?? '',
                                                      isExpanded: true,
                                                      decoration:
                                                          const InputDecoration(
                                                            labelText:
                                                                'Property',
                                                            contentPadding:
                                                                EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      14,
                                                                  vertical: 10,
                                                                ),
                                                          ),
                                                      items: [
                                                        const DropdownMenuItem(
                                                          value: '',
                                                          child: Text(
                                                            'All assigned properties',
                                                          ),
                                                        ),
                                                        for (final p
                                                            in data.rows(
                                                              'properties',
                                                            ))
                                                          DropdownMenuItem(
                                                            value: p['id'],
                                                            child: Text(
                                                              p['name'],
                                                            ),
                                                          ),
                                                      ],
                                                      onChanged: (v) =>
                                                          setState(
                                                            () =>
                                                                propertyFilter =
                                                                    v == ''
                                                                    ? null
                                                                    : v,
                                                          ),
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(height: 24),
                                          ],
                                          if (manager) ...[
                                            managerContext(),
                                            const SizedBox(height: 10),
                                          ],
                                          buildPage(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: !staff
            ? ResidentNavigation(
                selectedIndex: selected,
                onSelected: (i) => go(navigation[i]),
              )
            : manager && !wide
            ? ResidentNavigation(
                manager: true,
                selectedIndex: current == 'Dashboard'
                    ? 0
                    : current == 'Residents'
                    ? 1
                    : current == 'Operations' ||
                          serviceInfo.containsKey(current)
                    ? 2
                    : 3,
                onSelected: (i) =>
                    go(['Dashboard', 'Residents', 'Operations', 'More'][i]),
              )
            : null,
      ),
    );
  }

  Widget managerContext() => Row(
    children: [
      if (!['Dashboard', 'Residents', 'Operations', 'More'].contains(current))
        IconButton(
          tooltip: serviceInfo.containsKey(current)
              ? 'Back to tasks'
              : 'Back to more',
          onPressed: () =>
              go(serviceInfo.containsKey(current) ? 'Operations' : 'More'),
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
        ),
      Expanded(
        child: data.rows('properties').length <= 1
            ? Text(
                data.rows('properties').isEmpty
                    ? 'No property assigned'
                    : data.rows('properties').first['name'],
                style: const TextStyle(fontSize: 12, color: Palette.muted),
              )
            : DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: propertyFilter ?? '',
                  isExpanded: true,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    color: Palette.forest,
                    fontWeight: FontWeight.w700,
                  ),
                  icon: const Icon(Icons.expand_more_rounded, size: 18),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All assigned properties'),
                    ),
                    for (final p in data.rows('properties'))
                      DropdownMenuItem(value: p['id'], child: Text(p['name'])),
                  ],
                  onChanged: (v) => setState(() {
                    propertyFilter = v == '' ? null : v;
                    search = '';
                  }),
                ),
              ),
      ),
    ],
  );

  IconData _navIcon(String name) => switch (name) {
    'Home' || 'Dashboard' => Icons.home_outlined,
    'Payments' || 'Finance' => Icons.receipt_long_outlined,
    'Services' || 'Operations' => Icons.grid_view_outlined,
    'Me' || 'Residents' => Icons.person_outline,
    'Properties' => Icons.apartment_outlined,
    'Bookings' => Icons.bed_outlined,
    'Reports' => Icons.bar_chart_outlined,
    _ => Icons.settings_outlined,
  };
  Widget heading(String title, String subtitle, {Widget? action}) => manager
      ? Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    IconButton(
                      tooltip: 'About this page',
                      icon: const Icon(Icons.info_outline_rounded, size: 19),
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        showDragHandle: true,
                        backgroundColor: Colors.white,
                        builder: (context) => SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                            child: Text(subtitle),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              ?action,
            ],
          ),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  if (action != null) ...[const SizedBox(width: 12), action],
                ],
              ),
              const SizedBox(height: 8),
              Text(subtitle, style: const TextStyle(color: Palette.muted)),
            ],
          ),
        );
  Widget addButton(String label, VoidCallback onTap) => FilledButton.icon(
    style: manager
        ? FilledButton.styleFrom(
            backgroundColor: Palette.mint,
            foregroundColor: Palette.forest,
            elevation: 0,
            minimumSize: const Size(48, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          )
        : null,
    onPressed: onTap,
    icon: const Icon(Icons.add, size: 18),
    label: Text(label),
  );
  Widget empty(String title, String text) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.inbox_outlined, color: Palette.forest, size: 30),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(text),
      ],
    ),
  );
  Widget buildPage() {
    if (serviceInfo.containsKey(current)) {
      return current == 'laundry' ? laundry() : recordPage(current);
    }
    return switch (current) {
      'More' => ManagerMore(onGo: go),
      'Home' => home(),
      'Dashboard' => dashboard(),
      'Payments' => payments(),
      'Finance' => finance(),
      'Services' || 'Operations' => services(),
      'Me' => me(),
      'Properties' => properties(),
      'Residents' => residents(),
      'Bookings' => bookings(),
      'Reports' => ReportsView(store: store, property: property),
      'Settings' => settings(),
      _ => home(),
    };
  }

  Widget home() {
    final stay = data.activeStay;
    final bed = stay == null ? null : data.find('beds', stay['bed_id']);
    final hostel = data.find('properties', profile['property_id']);
    final requests = data
        .rows('records')
        .where(
          (r) =>
              r['resident_id'] == profile['id'] &&
              ['ticket', 'leave', 'transfer'].contains(r['kind']) &&
              ![
                'closed',
                'returned',
                'cancelled',
                'resolved',
              ].contains(r['status']),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProfilePicture(profile: profile, store: store, size: 44),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(
                                text: 'Hey, ',
                                style: TextStyle(fontSize: 16),
                              ),
                              TextSpan(
                                text:
                                    '${'${profile['full_name'] ?? 'there'}'.split(' ').first}!',
                              ),
                            ],
                          ),
                          style: Theme.of(context).textTheme.headlineLarge
                              ?.copyWith(fontSize: 24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'A little more ease. A lot more home.',
                    style: TextStyle(color: Palette.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            const GreetingMascot(),
          ],
        ),
        const SizedBox(height: 8),
        PropertyHero(
          name: '${hostel?['name'] ?? 'Find your place'}',
          subtitle: stay != null
              ? 'Room ${bed?['room'] ?? '—'} · Bed ${bed?['label'] ?? '—'}'
              : '',
          description: stay != null
              ? 'Settled in since ${dateLabel(stay['started_at'])}'
              : 'Your next chapter starts here.',
          actionLabel: stay != null ? 'View my stay' : 'Request a bed',
          onAction: stay != null ? () => go('Me') : requestBooking,
          onCompleteProfile: stay == null ? () => go('Me') : null,
          summaryActions: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: homeStat(
                  'Due',
                  money(data.due),
                  'due',
                  () => go('Payments'),
                  actionLabel: data.due > 0 ? 'Pay now' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: homeStat(
                  'Requests',
                  '${requests.length}',
                  'requests',
                  () => go('ticket'),
                ),
              ),
            ],
          ),
        ),
        if (stay == null) ...[
          for (final booking in data.rows('bookings'))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SurfaceCard(
                child: rowTile(
                  'Accommodation request',
                  dateLabel(booking['preferred_date']),
                  booking['status'],
                  () => detail('bookings', booking),
                ),
              ),
            ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Everyday essentials',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: () => go('Services'),
              child: const Text('See all'),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in [
              ('laundry', 'Laundry'),
              ('ticket', 'Support'),
              ('leave', 'Leave'),
              ('content', 'Rules'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      onTap: () => go(item.$1),
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 10),
                        child: Column(
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final size =
                                    ((constraints.maxWidth - 16).clamp(0, 64) *
                                            .875)
                                        .toDouble();
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: size,
                                      height: size,
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(
                                          size * .3,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Palette.deepGreen.withValues(
                                              alpha: .12,
                                            ),
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: ServiceArtwork(
                                        id: item.$1,
                                        cacheWidth: 192,
                                        enhanceContrast: true,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 14,
                                      color: Palette.deepGreen,
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.$2,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (requests.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Your open requests',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              children: [
                for (final r in requests.take(3))
                  rowTile(
                    r['title'],
                    label(r['kind']),
                    r['status'],
                    () => detail('records', r),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget homeStat(
    String title,
    String value,
    String artworkId,
    VoidCallback tap, {
    String? actionLabel,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final horizontal =
          constraints.maxWidth >= 136 &&
          MediaQuery.textScalerOf(context).scale(12) <= 16;
      final text = Column(
        crossAxisAlignment: horizontal
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(color: Palette.muted, fontSize: 12),
                ),
              ),
              const SizedBox(width: 3),
              const ExcludeSemantics(
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 12,
                  color: Palette.forest,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          if (actionLabel != null)
            FilledButton(
              onPressed: tap,
              style: FilledButton.styleFrom(
                backgroundColor: Palette.mint,
                foregroundColor: Palette.forest,
                elevation: 0,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                textStyle: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(actionLabel),
            ),
        ],
      );
      return Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: horizontal
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox.square(
                        dimension: 48,
                        child: ServiceArtwork(
                          id: artworkId,
                          cacheWidth: 192,
                          enhanceContrast: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: text),
                    ],
                  )
                : Column(
                    children: [
                      SizedBox.square(
                        dimension: 48,
                        child: ServiceArtwork(
                          id: artworkId,
                          cacheWidth: 192,
                          enhanceContrast: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      text,
                    ],
                  ),
          ),
        ),
      );
    },
  );

  Widget rowTile(
    String title,
    String subtitle,
    String? status,
    VoidCallback tap,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 6),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: subtitle.isEmpty ? null : Text(subtitle),
    trailing: status == null
        ? const Icon(Icons.arrow_forward, size: 18)
        : StatusBadge(status),
    onTap: tap,
  );
  Widget serviceCard(String kind, {Color color = Palette.surface}) {
    final info = serviceInfo[kind]!;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => go(kind),
        child: SurfaceCard(
          color: color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FeatureIcon(
                info.$2,
                tint: kind == 'laundry'
                    ? Palette.lavender
                    : kind == 'ticket'
                    ? Palette.blue
                    : kind == 'leave'
                    ? Palette.peach
                    : Palette.limeTint,
              ),
              const SizedBox(height: 18),
              Text(info.$1, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(info.$3, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              const Icon(Icons.arrow_forward, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget services() {
    final kinds = staff
        ? [
            'task',
            'maintenance',
            'ticket',
            'laundry',
            'guest',
            'leave',
            'fingerprint',
            'content',
            'rating',
            'transfer',
            if (admin) 'deletion',
            if (admin) 'feedback',
          ]
        : [
            'laundry',
            'ticket',
            'leave',
            'rating',
            'guest',
            'content',
            'fingerprint',
            'transfer',
          ];
    if (!staff) {
      return ServicesCarousel(
        items: [
          for (final kind in kinds)
            ServiceChoice(
              kind,
              serviceInfo[kind]!.$1,
              serviceInfo[kind]!.$2,
              serviceInfo[kind]!.$3,
            ),
        ],
        onOpen: go,
      );
    }
    if (manager) return ManagerOperations(onGo: go);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          staff ? 'Daily operations' : 'Everyday living',
          staff
              ? 'Care for your property, one task at a time.'
              : 'Little things that make your stay easier.',
        ),
        LayoutBuilder(
          builder: (_, c) {
            final count = c.maxWidth > 850 ? 3 : 2;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final k in kinds)
                  SizedBox(
                    width: (c.maxWidth - (count - 1) * 14) / count,
                    child: serviceCard(k),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget dashboard() {
    final beds = rows('beds');
    final occupied = beds.where((b) => b['occupancy'] == 'occupied').length;
    final pending = rows('payments')
        .where(
          (p) => [
            'submitted',
            'under_review',
            'awaiting_admin',
          ].contains(p['status']),
        )
        .toList();
    if (manager) {
      final counts = rows('dashboard_counts');
      return ManagerHome(
        name: profile['full_name'] ?? 'there',
        propertyName: property != null
            ? data.property(property)
            : 'Your houses',
        beds: beds,
        payments: pending,
        tasks: records('task'),
        paymentCount: data.data.containsKey('dashboard_counts')
            ? counts.fold(0, (sum, r) => sum + integer(r['payment_reviews']))
            : pending.length,
        requestCount: data.data.containsKey('dashboard_counts')
            ? counts.fold(0, (sum, r) => sum + integer(r['open_requests']))
            : records('ticket')
                  .where((r) => !['closed', 'resolved'].contains(r['status']))
                  .length,
        arrivalCount: rows('bookings')
            .where(
              (b) =>
                  ['submitted', 'approved', 'reserved'].contains(b['status']),
            )
            .length,
        person: data.person,
        onGo: (next) {
          if (next == 'Finance') financeTab = 'Payments';
          go(next);
        },
        onOpen: detail,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          'Your house, at a glance.',
          admin
              ? 'Your properties, people and approvals.'
              : 'Here’s what needs your attention today.',
        ),
        LayoutBuilder(
          builder: (_, c) => Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final pair in [
                (
                  'Occupied beds',
                  '$occupied / ${beds.length}',
                  Icons.bed_outlined,
                ),
                (
                  'Payment reviews',
                  '${data.data.containsKey('dashboard_counts') ? rows('dashboard_counts').fold(0, (sum, r) => sum + integer(r['payment_reviews'])) : pending.length}',
                  Icons.receipt_long_outlined,
                ),
                (
                  'Open requests',
                  '${data.data.containsKey('dashboard_counts') ? rows('dashboard_counts').fold(0, (sum, r) => sum + integer(r['open_requests'])) : rows('records').where((r) => r['kind'] == 'ticket' && !['closed', 'resolved'].contains(r['status'])).length}',
                  Icons.chat_bubble_outline,
                ),
              ])
                SizedBox(
                  width: c.maxWidth > 750 ? (c.maxWidth - 28) / 3 : c.maxWidth,
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(pair.$3, color: Palette.forest),
                        const SizedBox(height: 16),
                        Text(
                          pair.$2,
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        Text(pair.$1),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        Text(
          'Approval desk',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (pending.isEmpty)
          empty('All caught up', 'New payment submissions will appear here.'),
        for (final p in pending.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: rowTile(
                '${data.person(p['resident_id'])} · ${money(p['amount'])}',
                p['reference'],
                p['status'],
                () => detail('payments', p),
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text(
          'Around the house',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        for (final r in records('task').take(3))
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: rowTile(
              r['title'],
              dateLabel(r['details']?['due_at'], time: true),
              r['status'],
              () => detail('records', r),
            ),
          ),
      ],
    );
  }

  Widget listPage(
    String title,
    String subtitle,
    List<JsonRow> items,
    String table, {
    VoidCallback? create,
    String createLabel = 'Add',
    String Function(JsonRow)? titleOf,
    String Function(JsonRow)? subtitleOf,
  }) {
    final filtered = items
        .where(
          (r) =>
              search.isEmpty ||
              '${r['title']} ${r['label']} ${r['full_name']} ${r['reference']} ${r['status']} ${r['name']}'
                  .toLowerCase()
                  .contains(search.toLowerCase()),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          title,
          subtitle,
          action: create == null ? null : addButton(createLabel, create),
        ),
        TextField(
          key: ValueKey('search-$current-$title'),
          decoration: const InputDecoration(
            hintText: 'Search this list',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => search = v),
        ),
        const SizedBox(height: 18),
        if (filtered.isEmpty)
          empty(
            'Nothing here yet',
            search.isEmpty
                ? 'New records will appear here.'
                : 'Try a different search.',
          ),
        if (!store.demo &&
            [
              'charges',
              'payments',
              'bookings',
              'expenses',
              'adjustments',
            ].contains(table) &&
            data.rows(table).length >= 200)
          TextButton.icon(
            onPressed: () async {
              try {
                await store.loadEntity(table);
              } catch (e) {
                message(readableError(e));
              }
            },
            icon: const Icon(Icons.expand_more),
            label: const Text('Load older records'),
          ),
        if (manager)
          for (final r in filtered) ...[
            ManagerRow(
              title:
                  titleOf?.call(r) ??
                  r['title'] ??
                  r['label'] ??
                  r['name'] ??
                  'Record',
              subtitle: subtitleOf?.call(r) ?? dateLabel(r['created_at']),
              status: r['status'] ?? r['occupancy'],
              onTap: () => detail(table, r),
            ),
            const Divider(height: 1, color: Palette.line),
          ],
        if (!manager)
          for (final r in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                child: rowTile(
                  titleOf?.call(r) ??
                      r['title'] ??
                      r['label'] ??
                      r['name'] ??
                      'Record',
                  subtitleOf?.call(r) ?? dateLabel(r['created_at']),
                  r['status'] ?? r['occupancy'],
                  () => detail(table, r),
                ),
              ),
            ),
      ],
    );
  }

  Widget payments() => ResidentPayments(
    balance: data.due,
    charges: data.rows('charges'),
    payments: data.rows('payments'),
    onSubmit: pay,
    onOpenPayment: (payment) => detail('payments', payment),
  );
  Widget finance() {
    final tabs = [
      'Payments',
      'Charges',
      'Expenses',
      if (admin) 'Salaries',
      'Adjustments',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(t),
                    selected: financeTab == t,
                    onSelected: (_) => setState(() {
                      financeTab = t;
                      search = '';
                    }),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: manager ? 14 : 24),
        switch (financeTab) {
          'Charges' => listPage(
            'Rent & deposits',
            'Balances include verified payments only.',
            rows('charges'),
            'charges',
            create: admin ? createCharge : null,
            titleOf: (c) => '${data.person(c['resident_id'])} · ${c['label']}',
            subtitleOf: (c) =>
                '${money(c['balance'])} due · ${dateLabel(c['due_on'])}',
          ),
          'Expenses' || 'Salaries' => listPage(
            financeTab,
            'Approval and external payment verification are separate steps.',
            rows('expenses')
                .where(
                  (e) =>
                      e['kind'] ==
                      (financeTab == 'Salaries' ? 'salary' : 'expense'),
                )
                .toList(),
            'expenses',
            create: () => createExpense(financeTab == 'Salaries'),
            titleOf: (e) => e['title'],
            subtitleOf: (e) =>
                '${money(e['amount'])} · Paid ${money(e['paid'])}',
          ),
          'Adjustments' => listPage(
            'Adjustments',
            'Corrections preserve the original financial record.',
            rows('adjustments'),
            'adjustments',
            create: admin ? createDepositAdjustment : null,
            titleOf: (a) => '${label(a['kind'])} · ${money(a['amount'])}',
            subtitleOf: (a) => a['reason'] ?? '',
          ),
          _ => listPage(
            'Payment desk',
            admin ? 'Check bank records before marking a payment verified.' : 'Review references and forward recommendations to administration.',
            rows('payments'),
            'payments',
            titleOf: (p) =>
                '${data.person(p['resident_id'])} · ${money(p['amount'])}',
            subtitleOf: (p) => '${p['reference']} · ${dateLabel(p['paid_on'])}',
          ),
        },
      ],
    );
  }

  Widget properties() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      listPage(
        'Our houses',
        'Room by room, a place to belong.',
        manager
            ? data
                  .rows('properties')
                  .where((p) => property == null || p['id'] == property)
                  .toList()
            : data.rows('properties'),
        'properties',
        create: admin ? createProperty : null,
        titleOf: (p) => p['name'],
        subtitleOf: (p) => p['locality'],
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: Text(
              'Rooms & beds',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          if (admin)
            addButton(
              'Add bed',
              () => form('Add a bed', 'bed.create', [
                propertyField(),
                const FormFieldSpec('room', 'Room label'),
                const FormFieldSpec('label', 'Bed label'),
              ]),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final b in rows('beds'))
            SizedBox(
              width: 135,
              child: InkWell(
                onTap: () => detail('beds', b),
                child: SurfaceCard(
                  color: b['occupancy'] == 'occupied'
                      ? const Color(0xFFE3EAD9)
                      : Palette.surface,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.bed_outlined, color: Palette.forest),
                      const SizedBox(height: 12),
                      Text(
                        '${b['room']} / ${b['label']}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      StatusBadge(b['occupancy'] ?? 'available'),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
  Widget residents() => listPage(
    manager ? 'Residents' : 'People, not room numbers.',
    'Admission, identity status and each resident’s stay.',
    rows('profiles').where((p) => p['role'] == 'resident').toList(),
    'profiles',
    create: invite,
    titleOf: (p) => p['full_name'],
    subtitleOf: (p) => manager
        ? 'ID ${p['identity_status']}'
        : '${p['email']} · ID ${p['identity_status']}',
    createLabel: 'Invite',
  );
  Widget bookings() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      listPage(
        'Arrivals & stays',
        'Reserve a bed, complete admission, and welcome someone home.',
        rows('bookings'),
        'bookings',
        titleOf: (b) => data.person(b['resident_id']),
        subtitleOf: (b) =>
            'Preferred arrival ${dateLabel(b['preferred_date'])}',
      ),
      const SizedBox(height: 24),
      Text(
        'Current allocations',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      for (final s in rows(
        'stays',
      ).where((s) => s['status'] == 'active' || s['status'] == 'reserved'))
        rowTile(
          data.person(s['resident_id']),
          '${data.find('beds', s['bed_id'])?['room']} / ${data.find('beds', s['bed_id'])?['label']}',
          s['status'],
          () => detail('stays', s),
        ),
    ],
  );
  Widget recordPage(String kind) {
    final info = serviceInfo[kind]!;
    if (kind == 'rating' && staff) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(
            'Resident voice',
            'Managers see privacy-protected summaries. Administrators see authors.',
          ),
          for (final rating in data.rows('ratings'))
            SurfaceCard(
              child: Text(
                '${data.property(rating['property_id'])} · ${rating['score']} / 5 · ${rating['responses']} responses',
              ),
            ),
          if (data.rows('ratings').isEmpty)
            empty(
              'Insufficient responses',
              'Manager scores appear after five distinct responses in a completed week.',
            ),
          if (admin) ...[
            const SizedBox(height: 24),
            for (final r in records('rating'))
              rowTile(
                '${data.person(r['resident_id'])} · ${r['details']?['score']} / 5',
                r['details']?['body'] ?? '',
                null,
                () => detail('records', r),
              ),
          ],
        ],
      );
    }
    final canCreate = staff
        ? !['rating', 'deletion'].contains(kind)
        : ['ticket', 'leave', 'rating', 'transfer'].contains(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        listPage(
          info.$1,
          info.$3,
          records(kind),
          'records',
          create: canCreate ? () => createRecord(kind) : null,
          createLabel: kind == 'ticket'
              ? 'New ticket'
              : kind == 'rating'
              ? 'Rate'
              : 'Add',
        ),
        if (!store.demo)
          TextButton(
            onPressed: () => store.loadMore(kind),
            child: const Text('Load more'),
          ),
      ],
    );
  }

  Widget laundry() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      heading(
        manager ? 'Laundry' : 'Book your wash.',
        'Today or tomorrow · Free 60-minute slots.',
        action: staff
            ? addButton(
                'Machine',
                () => form('Add washing machine', 'machine.create', [
                  propertyField(),
                  const FormFieldSpec('name', 'Machine name'),
                  const FormFieldSpec(
                    'start_hour',
                    'Opens at hour (0–23)',
                    type: 'number',
                    initial: '7',
                  ),
                  const FormFieldSpec(
                    'end_hour',
                    'Closes at hour (1–24)',
                    type: 'number',
                    initial: '22',
                  ),
                ]),
              )
            : null,
      ),
      LaundryBooking(store: store, propertyId: property),
    ],
  );

  Widget me() {
    final stay = data.activeStay;
    final bed = stay == null ? null : data.find('beds', stay['bed_id']);
    return ResidentProfile(
      profile: profile,
      store: store,
      propertyName: stay == null
          ? null
          : '${data.find('properties', stay['property_id'])?['name'] ?? 'Your hostel'}',
      room: stay == null
          ? null
          : 'Room ${bed?['room'] ?? '—'} · Bed ${bed?['label'] ?? '—'}',
      checkedIn: stay == null ? null : dateLabel(stay['started_at']),
      onEdit: editProfile,
      onUpload: () => upload('identity', profile['id']),
      attachments: attachmentButtons('identity', profile['id']),
      onNotifications: showNotifications,
      onEnablePush: () async {
        try {
          await store.enablePush();
          message('Notifications enabled on this device.');
        } catch (e) {
          message(readableError(e));
        }
      },
      onDeleteRequest: () => form(
        'Request account deletion',
        'record.create',
        const [
          FormFieldSpec(
            'body',
            'Additional information',
            type: 'multiline',
            required: false,
          ),
        ],
        initial: const {
          'kind': 'deletion',
          'title': 'Account deletion request',
        },
        description: 'Outstanding dues do not prevent a request. Staff will verify your identity and explain any retained business records.',
        transform: (v) => {
          'kind': 'deletion',
          'title': 'Account deletion request',
          'details': {'body': v['body']},
        },
      ),
      onSignOut: store.signOut,
    );
  }

  Widget settings() => manager
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading('Your account', ''),
            Text(
              profile['full_name'] ?? 'Manager',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              profile['email'] ?? '',
              style: const TextStyle(fontSize: 13, color: Palette.muted),
            ),
            const SizedBox(height: 20),
            ManagerRow(
              title: 'Notifications',
              subtitle: 'Updates from your properties',
              icon: Icons.notifications_none,
              onTap: showNotifications,
            ),
            const Divider(height: 1, color: Palette.line),
            ManagerRow(
              title: 'Assigned properties',
              subtitle: '${data.rows('properties').length} properties',
              icon: Icons.other_houses_outlined,
              onTap: () => go('Properties'),
            ),
            const SizedBox(height: 14),
            const Text(
              'Contact administration to change your role or property access.',
              style: TextStyle(fontSize: 12, color: Palette.muted),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: store.signOut,
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Sign out'),
              ),
            ),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading(
              'Keep the house in order.',
              'Account access and operating controls.',
            ),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Staff & access',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  if (admin) ...[
                    FilledButton.icon(
                      onPressed: invite,
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('Invite a resident or staff member'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          form('Assign a manager', 'manager.assign', [
                            FormFieldSpec(
                              'id',
                              'Manager',
                              type: 'choice',
                              choices: options(
                                'profiles',
                                'full_name',
                                where: (p) => p['role'] == 'manager',
                              ),
                            ),
                            propertyField(),
                            const FormFieldSpec(
                              'remove',
                              'Remove this assignment',
                              type: 'bool',
                              required: false,
                            ),
                          ]),
                      child: const Text('Manage property assignments'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => confirmCommand(
                        context,
                        store,
                        'Run daily reconciliation',
                        'billing.run',
                        {},
                        description: 'Create missing rent charges, expire reservations and generate laundry slots. Existing charges will not be duplicated.',
                      ),
                      child: const Text('Run daily reconciliation'),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Private storage',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      '${(integer(data.data['storage_bytes']) / 1000000).toStringAsFixed(1)} MB tracked · new uploads pause at 900 MB',
                    ),
                    const SizedBox(height: 20),
                    Text(
                      data.data['operations_status']?['policy']?['approved'] ==
                              true
                          ? 'Retention policy approved'
                          : 'Retention policy needs client approval',
                    ),
                    OutlinedButton(
                      onPressed: () => form(
                        'Client-approved retention',
                        'retention.configure',
                        [
                          for (final field in const {
                            'applicant_days': 'Unadmitted applicant ID',
                            'operations_days': 'Operational personal details',
                            'payment_proof_days': 'Payment / expense images',
                            'financial_days': 'Financial free text',
                            'audit_days': 'Audit detail',
                            'backup_days': 'Encrypted backup sets',
                          }.entries)
                            FormFieldSpec(
                              field.key,
                              '${field.value} · days',
                              type: 'number',
                            ),
                          const FormFieldSpec(
                            'approval_reference',
                            'Client approval reference',
                          ),
                          const FormFieldSpec(
                            'approved',
                            'Client approved these periods',
                            type: 'bool',
                          ),
                        ],
                        description: 'IDs expire 90 days after final checkout. Numeric ledger and audit references remain for reconciliation; these settings redact personal details and expire media. Backup deletion is performed by the named backup operator.',
                      ),
                      child: const Text('Configure retention policy'),
                    ),
                    OutlinedButton(
                      onPressed: () =>
                          form('Document a retention hold', 'retention.hold', [
                            FormFieldSpec(
                              'id',
                              'Resident',
                              type: 'choice',
                              choices: options(
                                'profiles',
                                'full_name',
                                where: (p) => p['role'] == 'resident',
                              ),
                            ),
                            const FormFieldSpec(
                              'until_date',
                              'Hold expires on',
                              type: 'date',
                            ),
                            const FormFieldSpec(
                              'note',
                              'Client authority and reason',
                              type: 'multiline',
                            ),
                          ]),
                      child: const Text('Record a retention hold'),
                    ),
                    const SizedBox(height: 20),
                    for (final p
                        in data
                            .rows('profiles')
                            .where((p) => p['role'] != 'resident'))
                      rowTile(
                        p['full_name'],
                        label(p['role']),
                        p['status'],
                        () => detail('profiles', p),
                      ),
                  ] else
                    const Text(
                      'Ask an administrator to change staff roles or property assignments.',
                    ),
                  const SizedBox(height: 20),
                  OutlinedButton(
                    onPressed: store.signOut,
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ],
        );

  Future<void> requestBooking() async {
    await form(
      'Request accommodation',
      'booking.request',
      [
        FormFieldSpec(
          'preferred_date',
          'Preferred move-in date',
          type: 'date',
          initial: dateInput(),
        ),
        const FormFieldSpec(
          'note',
          'Preferences / note',
          type: 'multiline',
          required: false,
        ),
      ],
      description: 'Your manager will confirm availability and allocate a bed.',
      button: 'Send request',
    );
  }

  Future<void> editProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ProfileEditor(store: store),
      ),
    );
  }

  Future<void> pay(JsonRow charge) async {
    final hostel = data.find('properties', charge['property_id']);
    await form(
      'Send payment details',
      'payment.submit',
      [
        FormFieldSpec(
          'amount',
          'Amount paid',
          type: 'money',
          initial: (integer(charge['balance']) / 100).toStringAsFixed(2),
        ),
        const FormFieldSpec('reference', 'UPI transaction reference'),
        FormFieldSpec(
          'paid_on',
          'Payment date',
          type: 'date',
          initial: dateInput(),
        ),
        FormFieldSpec(
          'payer',
          'Payer name / relationship',
          initial: profile['full_name'],
        ),
      ],
      initial: {'charge_id': charge['id']},
      description:
          'Pay ${hostel?['payee'] ?? 'the hostel'} at ${hostel?['upi_id'] ?? 'the hostel UPI ID'} in your UPI app first. This form sends details for manual bank verification. Do not send money to demo UPI IDs.',
      button: 'Send payment details',
    );
  }

  Future<void> createProperty() async {
    await form('Add a property', 'property.save', const [
      FormFieldSpec('name', 'Hostel name'),
      FormFieldSpec('locality', 'City / area'),
      FormFieldSpec('phone', 'Office phone'),
      FormFieldSpec('payee', 'UPI recipient name'),
      FormFieldSpec('upi_id', 'UPI ID'),
    ]);
  }

  Future<void> invite() async {
    await form(
      'Invite someone to Falimees',
      'invite',
      [
        const FormFieldSpec('full_name', 'Full name'),
        const FormFieldSpec('email', 'Email address', type: 'email'),
        FormFieldSpec(
          'role',
          'Role',
          type: 'choice',
          initial: 'resident',
          choices: admin
              ? const {
                  'resident': 'Resident',
                  'manager': 'Property manager',
                  'admin': 'Administrator',
                }
              : const {'resident': 'Resident'},
        ),
        propertyField(),
      ],
      description: store.demo
          ? 'Demo invitations create sample records only. No email is sent.'
          : 'An invitation email will be sent. Verify the email and property before continuing.',
      button: 'Send invitation',
      submit: (p) async {
        await store.invite(p);
        return {'ok': true};
      },
    );
  }

  Future<void> createCharge() async {
    await form('Add a charge / opening balance', 'charge.create', [
      residentField(),
      const FormFieldSpec(
        'kind',
        'Type',
        type: 'choice',
        choices: {
          'deposit': 'Deposit requirement',
          'fee': 'Additional fee',
          'opening_rent': 'Opening rent balance',
          'opening_deposit': 'Deposit already held',
        },
      ),
      const FormFieldSpec('label', 'Description / source reference'),
      const FormFieldSpec('amount', 'Amount', type: 'money'),
      FormFieldSpec(
        'due_on',
        'Due / effective date',
        type: 'date',
        initial: dateInput(),
      ),
    ]);
  }

  Future<void> createDepositAdjustment() async {
    await form(
      'Deposit refund or deduction',
      'finance.adjust',
      [
        propertyField(),
        residentField(),
        const FormFieldSpec(
          'kind',
          'Adjustment',
          type: 'choice',
          choices: {
            'refund': 'Refund paid externally',
            'deposit_deduction': 'Approved deposit deduction',
          },
        ),
        const FormFieldSpec('amount', 'Amount', type: 'money'),
        const FormFieldSpec(
          'reference',
          'External refund reference',
          required: false,
        ),
        const FormFieldSpec('note', 'Reason / verification', type: 'multiline'),
      ],
      description: 'A refund records money already paid outside Falimees. It does not transfer money.',
    );
  }

  Future<void> createExpense(bool salary) async {
    await form(
      salary ? 'Record salary' : 'Submit an expense',
      'expense.create',
      [
        propertyField(),
        const FormFieldSpec('title', 'Description'),
        FormFieldSpec(
          'category',
          'Category',
          initial: salary ? 'Salary' : null,
        ),
        const FormFieldSpec('amount', 'Amount', type: 'money'),
        FormFieldSpec(
          'incurred_on',
          'Date',
          type: 'date',
          initial: dateInput(),
        ),
        const FormFieldSpec('payee', 'Payee'),
      ],
      initial: {'kind': salary ? 'salary' : 'expense'},
      button: salary ? 'Save salary' : 'Submit expense',
    );
  }

  Future<void> createRecord(String kind) async {
    final fields = <FormFieldSpec>[
      if (staff) propertyField(),
      if (staff &&
          ['guest', 'fingerprint', 'transfer', 'ticket'].contains(kind))
        residentField(),
      if (kind != 'rating')
        FormFieldSpec(
          'title',
          kind == 'guest'
              ? 'Visitor name'
              : kind == 'fingerprint'
              ? 'Registration label'
              : 'Title',
        ),
    ];
    if ([
      'ticket',
      'content',
      'maintenance',
      'feedback',
      'transfer',
    ].contains(kind)) {
      fields.add(const FormFieldSpec('body', 'Details', type: 'multiline'));
    }
    if (kind == 'ticket') {
      fields.add(
        const FormFieldSpec(
          'admin_only',
          'Send privately to administration',
          type: 'bool',
          required: false,
          help:
              'Property managers cannot open a complaint submitted privately.',
        ),
      );
    }
    if (kind == 'content') {
      fields.add(
        const FormFieldSpec(
          'category',
          'Content type',
          type: 'choice',
          initial: 'Announcement',
          choices: {
            'Announcement': 'Announcement',
            'Rules': 'House rules',
            'FAQ': 'FAQ',
          },
        ),
      );
    }
    if (['task', 'maintenance'].contains(kind)) {
      fields.addAll([
        const FormFieldSpec('area', 'Area / location'),
        FormFieldSpec(
          'category',
          'Category',
          type: 'choice',
          choices: kind == 'task'
              ? const {
                  'Cleaning': 'Cleaning',
                  'Toilet cleaning': 'Toilet cleaning',
                  'Waste disposal': 'Waste disposal',
                }
              : const {
                  'Plumbing': 'Plumbing',
                  'Electrical': 'Electrical',
                  'Furniture': 'Furniture',
                  'Other': 'Other',
                },
        ),
      ]);
    }
    if (kind == 'task') {
      fields.add(
        const FormFieldSpec(
          'due_at',
          'Due date and time (IST)',
          type: 'datetime',
        ),
      );
    }
    if (kind == 'leave') {
      fields.addAll(const [
        FormFieldSpec(
          'departure',
          'Expected departure (IST)',
          type: 'datetime',
        ),
        FormFieldSpec('return', 'Expected return (IST)', type: 'datetime'),
        FormFieldSpec('reason', 'Reason', type: 'multiline'),
      ]);
    }
    if (kind == 'guest') {
      fields.addAll(const [
        FormFieldSpec('phone', 'Visitor contact', required: false),
        FormFieldSpec('purpose', 'Visit purpose'),
        FormFieldSpec(
          'expected_departure',
          'Expected departure (IST)',
          type: 'datetime',
        ),
      ]);
    }
    if (kind == 'rating') {
      fields.addAll(const [
        FormFieldSpec(
          'score',
          'Cleanliness rating',
          type: 'choice',
          choices: {
            '1': '1 · Needs attention',
            '2': '2 · Could be better',
            '3': '3 · Okay',
            '4': '4 · Good',
            '5': '5 · Lovely and clean',
          },
        ),
        FormFieldSpec(
          'body',
          'Your feedback',
          type: 'multiline',
          required: false,
        ),
      ]);
    }
    if (kind == 'fingerprint') {
      fields.add(
        const FormFieldSpec(
          'body',
          'Staff note',
          type: 'multiline',
          required: false,
        ),
      );
    }
    await form(
      kind == 'rating'
          ? 'How are we doing?'
          : 'New ${serviceInfo[kind]!.$1.toLowerCase()}',
      'record.create',
      fields,
      description: kind == 'rating'
          ? 'Administrators can see your name. Managers see summaries and reviewed comments. One response per week.'
          : null,
      transform: (v) => {
        'kind': kind,
        'title': v['title'] ?? 'Weekly cleanliness',
        'property_id': v['property_id'],
        'resident_id': v['resident_id'],
        'admin_only': v['admin_only'] ?? false,
        'details': {
          for (final e in v.entries)
            if (![
              'title',
              'property_id',
              'resident_id',
              'admin_only',
            ].contains(e.key))
              e.key: e.value,
        },
      },
      button: kind == 'rating' ? 'Send feedback' : 'Save request',
    );
  }

  Future<void> upload(String purpose, String parent) async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 12000000) {
        throw Exception('Choose an image smaller than 12 MB.');
      }
      final decoder = img.findDecoderForData(bytes);
      final info = decoder?.startDecode(bytes);
      if (info == null || info.width * info.height > 20000000) {
        throw Exception('Choose a JPEG or PNG below 20 megapixels.');
      }
      var image = img.decodeImage(bytes);
      if (image == null) {
        throw Exception('This image could not be read. Choose JPEG or PNG.');
      }
      image = img.bakeOrientation(image);
      image.exif = img.ExifData();
      if (image.width > 1600) image = img.copyResize(image, width: 1600);
      final limit = purpose == 'identity' ? 250000 : 200000;
      Uint8List output = img.encodeJpg(image, quality: 85);
      for (
        var quality = 75;
        output.length > limit && quality >= 45;
        quality -= 10
      ) {
        output = img.encodeJpg(image, quality: quality);
      }
      if (output.length > limit) {
        throw Exception(
          'Crop the image around the document and try again. Keep text readable.',
        );
      }
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Check the image'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Image.memory(output)),
                const SizedBox(height: 12),
                const Text(
                  'Make sure names and references are readable before uploading.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Choose again'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Upload privately'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
      await store.upload(purpose, parent, output);
      message('Image uploaded privately.');
    } catch (e) {
      message(readableError(e));
    }
  }

  Widget attachmentButtons(String purpose, String parent) => Wrap(
    spacing: 8,
    children: [
      for (final a
          in data
              .rows('attachments')
              .where(
                (a) => a['purpose'] == purpose && a['parent_id'] == parent,
              ))
        TextButton.icon(
          icon: const Icon(Icons.image_outlined, size: 18),
          label: const Text('View private image'),
          onPressed: () async {
            try {
              final bytes = await store.readMedia(a['id']);
              if (!mounted) return;
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Private document'),
                  content: Image.memory(bytes, fit: BoxFit.contain),
                  actions: [
                    if (purpose == 'identity' &&
                        data.find('profiles', parent)?['identity_status'] !=
                            'verified')
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          await form(
                            'Remove unreadable ID image',
                            'remove_media',
                            [
                              const FormFieldSpec(
                                'note',
                                'Reason for replacement',
                              ),
                            ],
                            initial: {'id': a['id']},
                            submit: (payload) async {
                              if (store.demo) {
                                throw Exception(
                                  'Document removal is available in a real account.',
                                );
                              }
                              final result = await store.api(
                                'remove_media',
                                payload,
                              );
                              await store.refresh();
                              return result;
                            },
                          );
                        },
                        child: const Text('Remove for replacement'),
                      ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            } catch (e) {
              message(readableError(e));
            }
          },
        ),
    ],
  );
  Future<void> detail(String table, JsonRow row) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.surface,
      constraints: const BoxConstraints(maxWidth: 760),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .82,
        minChildSize: .4,
        maxChildSize: .95,
        builder: (context, scroll) => ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final latest = store.snapshot?.find(table, row['id']);
            if (latest == null) {
              return const Center(
                child: Text('This record is no longer available.'),
              );
            }
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.all(24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        latest['title'] ??
                            latest['label'] ??
                            latest['full_name'] ??
                            latest['name'] ??
                            label(table),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                if (latest['status'] != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(latest['status']),
                  ),
                const SizedBox(height: 16),
                if (manager) ...[
                  if (latest['resident_id'] != null)
                    Text(
                      data.person(latest['resident_id']),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  if (latest['amount'] != null)
                    Text(
                      money(latest['amount']),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (latest['reference'] != null)
                    SelectableText(
                      'Reference: ${latest['reference']}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Record details'),
                    children: detailFacts(latest),
                  ),
                ] else
                  ...detailFacts(latest),
                const Divider(height: 28),
                ...detailActions(table, latest),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> detailFacts(JsonRow r) {
    final facts = <String, dynamic>{
      for (final key in [
        'email',
        'phone',
        'address',
        'emergency_contact',
        'guardian_name',
        'guardian_phone',
        'preferred_date',
        'due_on',
        'paid_on',
        'reference',
        'payer',
        'amount',
        'balance',
        'note',
        'payee',
        'upi_id',
        'locality',
      ])
        if (r[key] != null && '${r[key]}'.isNotEmpty) key: r[key],
      ...Map<String, dynamic>.from(r['details'] ?? {}),
    };
    return [
      if (r['resident_id'] != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            data.person(r['resident_id']),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      for (final entry in facts.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label(entry.key),
                style: const TextStyle(color: Palette.muted, fontSize: 12),
              ),
              const SizedBox(height: 3),
              SelectableText(
                ['amount', 'balance'].contains(entry.key)
                    ? money(entry.value)
                    : '${entry.value}',
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> detailActions(String table, JsonRow r) {
    final actions = <Widget>[];
    void action(String text, VoidCallback fn, {bool primary = false}) =>
        actions.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: primary
                ? FilledButton(onPressed: fn, child: Text(text))
                : OutlinedButton(onPressed: fn, child: Text(text)),
          ),
        );
    void change(String status, {bool guardian = false}) => form(
      label(status),
      'record.transition',
      [
        const FormFieldSpec('note', 'Note / reason', type: 'multiline'),
        if (r['kind'] == 'task' && status == 'completed') ...[
          const FormFieldSpec('worker', 'Staff name / worker reference'),
          const FormFieldSpec(
            'actual_at',
            'Actual completion time (IST)',
            type: 'datetime',
          ),
          const FormFieldSpec(
            'checklist',
            'Checklist results',
            type: 'multiline',
          ),
        ],
        if (guardian)
          const FormFieldSpec(
            'guardian_confirmation',
            'Guardian confirmation reference (required for minors)',
            required: false,
          ),
      ],
      initial: {'id': r['id'], 'version': r['version'], 'status': status},
      button: label(status),
    );
    if (table == 'bookings') {
      if (staff && r['status'] == 'submitted') {
        action(
          'Approve & reserve a bed',
          () => form(
            'Reserve a bed',
            'booking.approve',
            [
              FormFieldSpec(
                'bed_id',
                'Available bed',
                type: 'choice',
                choices: {
                  for (final b
                      in data
                          .rows('beds')
                          .where(
                            (b) =>
                                b['property_id'] == r['property_id'] &&
                                b['occupancy'] == 'available',
                          ))
                    b['id']: 'Room ${b['room']} · Bed ${b['label']}',
                },
              ),
            ],
            initial: {'id': r['id']},
            button: 'Reserve bed',
          ),
          primary: true,
        );
        action(
          'Reject request',
          () => confirmCommand(
            context,
            store,
            'Reject request',
            'booking.reject',
            {'id': r['id']},
            reason: true,
          ),
        );
      }
      if (['submitted', 'reserved'].contains(r['status'])) {
        action(
          'Cancel request',
          () => confirmCommand(
            context,
            store,
            'Cancel request',
            'booking.cancel',
            {'id': r['id']},
            reason: true,
          ),
        );
      }
    }
    if (table == 'stays' && staff) {
      if (r['status'] == 'reserved') {
        action(
          'Confirm check-in',
          () => confirmCommand(
            context,
            store,
            'Confirm check-in',
            'stay.check_in',
            {'id': r['id']},
            description: 'Admission and identity checks must be complete. Unpaid rent does not prevent check-in.',
          ),
          primary: true,
        );
      }
      if (r['status'] == 'active') {
        action(
          'Move to another bed',
          () => form(
            'Change bed',
            'stay.move',
            [
              FormFieldSpec(
                'bed_id',
                'Destination bed',
                type: 'choice',
                choices: {
                  for (final b
                      in data
                          .rows('beds')
                          .where(
                            (b) =>
                                b['occupancy'] == 'available' &&
                                (admin || b['property_id'] == r['property_id']),
                          ))
                    b['id']:
                        '${data.property(b['property_id'])} · ${b['room']} / ${b['label']}',
                },
              ),
              const FormFieldSpec('note', 'Reason'),
            ],
            initial: {'id': r['id']},
          ),
        );
        action(
          'Confirm permanent checkout',
          () => confirmCommand(
            context,
            store,
            'Confirm checkout',
            'stay.check_out',
            {'id': r['id']},
            description: 'Release the bed and stop future rent. Financial settlement remains separate.',
            reason: true,
          ),
        );
      }
    }
    if (table == 'beds' && staff) {
      action(
        r['blocked'] == true ? 'Unblock bed' : 'Block for maintenance',
        () => confirmCommand(
          context,
          store,
          'Change availability',
          'bed.block',
          {'id': r['id']},
          description: 'An allocated bed cannot be blocked.',
        ),
      );
    }
    if (table == 'properties' && admin) {
      action(
        'Edit property',
        () => form('Edit property', 'property.save', const [
          FormFieldSpec('name', 'Name'),
          FormFieldSpec('locality', 'Locality'),
          FormFieldSpec('phone', 'Office phone'),
          FormFieldSpec('payee', 'Payee name'),
          FormFieldSpec('upi_id', 'UPI ID'),
        ], initial: r),
      );
    }
    if (table == 'profiles') {
      if (admin && r['role'] == 'resident') {
        action(
          'Set rent & deposit',
          () => form(
            'Rent settings',
            'profile.rent',
            [
              FormFieldSpec(
                'amount',
                'Monthly rent',
                type: 'money',
                initial: (integer(r['monthly_rent']) / 100).toString(),
              ),
              FormFieldSpec(
                'deposit',
                'Required deposit',
                type: 'money',
                required: false,
                initial: integer(r['deposit_required']) == 0
                    ? ''
                    : (integer(r['deposit_required']) / 100).toString(),
              ),
            ],
            initial: {'id': r['id']},
            description: 'For an active stay, a new rent takes effect on the next cycle.',
          ),
        );
        actions.add(attachmentButtons('identity', r['id']));
        action(
          'Verify identity',
          () => confirmCommand(
            context,
            store,
            'Verify identity',
            'profile.verify_identity',
            {'id': r['id'], 'status': 'verified'},
            reason: true,
          ),
        );
        action(
          'Reject identity submission',
          () => confirmCommand(
            context,
            store,
            'Reject identity',
            'profile.verify_identity',
            {'id': r['id'], 'status': 'rejected'},
            reason: true,
          ),
        );
      }
      if (staff && r['role'] == 'resident') {
        action(
          'Record guardian admission consent',
          () => confirmCommand(
            context,
            store,
            'Confirm guardian',
            'profile.verify_guardian',
            {'id': r['id']},
            description: 'Verify the guardian contact outside the app. Record the confirmation method and reference.',
            reason: true,
          ),
        );
      }
      if (admin) {
        action(
          r['status'] == 'active' ? 'Suspend access' : 'Reactivate access',
          () => confirmCommand(
            context,
            store,
            'Change access',
            'profile.access',
            {
              'id': r['id'],
              'status': r['status'] == 'active' ? 'suspended' : 'active',
            },
            reason: true,
          ),
        );
      }
    }
    if (table == 'charges') {
      if (!staff && integer(r['balance']) > 0) {
        action('Send payment details', () => pay(r), primary: true);
      }
      if (admin && integer(r['balance']) > 0) {
        action(
          'Apply a credit / waiver',
          () => form(
            'Credit this charge',
            'finance.adjust',
            const [
              FormFieldSpec('amount', 'Credit amount', type: 'money'),
              FormFieldSpec('note', 'Reason', type: 'multiline'),
            ],
            initial: {'id': r['id'], 'kind': 'credit'},
          ),
        );
      }
    }
    if (table == 'payments') {
      actions.add(attachmentButtons('payment', r['id']));
      if (!staff && !['verified', 'reversed'].contains(r['status'])) {
        action('Add payment proof', () => upload('payment', r['id']));
      }
      if (!staff && r['status'] == 'submitted') {
        action(
          'Withdraw submission',
          () => confirmCommand(context, store, 'Withdraw', 'payment.withdraw', {
            'id': r['id'],
          }),
        );
      }
      if (!staff && ['needs_correction', 'rejected'].contains(r['status'])) {
        action(
          'Correct and resubmit',
          () => form(
            'Correct payment details',
            'payment.resubmit',
            [
              FormFieldSpec(
                'amount',
                'Amount',
                type: 'money',
                initial: (integer(r['amount']) / 100).toString(),
              ),
              FormFieldSpec('reference', 'Reference', initial: r['reference']),
              const FormFieldSpec('note', 'Correction note'),
            ],
            initial: {'id': r['id']},
          ),
        );
      }
      if (staff &&
          [
            'submitted',
            'under_review',
            'awaiting_admin',
          ].contains(r['status'])) {
        action(
          'Request a correction',
          () => confirmCommand(
            context,
            store,
            'Request correction',
            'payment.review',
            {'id': r['id'], 'status': 'needs_correction'},
            reason: true,
          ),
        );
        if (!admin) {
          action(
            'Forward recommendation',
            () => form(
              'Forward to administrator',
              'payment.review',
              const [
                FormFieldSpec(
                  'recommendation',
                  'Recommendation',
                  type: 'choice',
                  choices: {
                    'Approve': 'Recommend approval',
                    'Reject': 'Recommend rejection',
                  },
                ),
                FormFieldSpec('note', 'Review note', type: 'multiline'),
              ],
              initial: {'id': r['id'], 'status': 'awaiting_admin'},
              button: 'Forward for decision',
            ),
            primary: true,
          );
        }
        if (admin) {
          action(
            'Verify payment',
            () => form(
              'Verify bank transaction',
              'payment.decide',
              const [
                FormFieldSpec(
                  'bank_confirmed',
                  'I verified this transaction in the bank records',
                  type: 'bool',
                ),
                FormFieldSpec(
                  'note',
                  'Bank verification reference / note',
                  type: 'multiline',
                ),
              ],
              initial: {'id': r['id'], 'status': 'verified'},
              description: 'This will allocate the payment to its selected charge and reduce dues. Pending screenshots alone are not proof of settlement.',
              button: 'Verify payment',
            ),
            primary: true,
          );
          action(
            'Reject payment',
            () => confirmCommand(
              context,
              store,
              'Reject payment',
              'payment.decide',
              {'id': r['id'], 'status': 'rejected'},
              reason: true,
            ),
          );
        }
      }
      if (admin && r['status'] == 'verified') {
        action(
          'Reverse verified payment',
          () => confirmCommand(
            context,
            store,
            'Record reversal',
            'payment.reverse',
            {'id': r['id']},
            description:
                'This restores charge balances. It does not send a refund.',
            reason: true,
          ),
        );
      }
    }
    if (table == 'reservations' && r['status'] == 'reserved') {
      action(
        'Cancel reservation',
        () => confirmCommand(
          context,
          store,
          'Cancel reservation',
          'laundry.cancel',
          {'id': r['id']},
          reason: staff,
        ),
      );
    }
    if (table == 'records') {
      final kind = r['kind'], status = r['status'];
      if (kind == 'ticket') {
        for (final m
            in data.rows('messages').where((m) => m['record_id'] == r['id'])) {
          actions.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.person(m['author_id']),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(m['body']),
                    Text(
                      dateLabel(m['created_at'], time: true),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        action(
          'Write a reply',
          () => form(
            'Reply to this ticket',
            'record.message',
            const [FormFieldSpec('body', 'Message', type: 'multiline')],
            initial: {'id': r['id']},
          ),
        );
        if (staff && status != 'closed') {
          for (final s in ['acknowledged', 'in_progress', 'resolved']) {
            action(label(s), () => change(s));
          }
        }
        if (!staff) {
          if (status == 'resolved') {
            action('Confirm resolved', () => change('closed'));
          }
          if (['resolved', 'closed'].contains(status)) {
            action('Reopen ticket', () => change('reopened'));
          }
          if (r['admin_only'] != true) {
            action('Escalate to administration', () => change('escalated'));
          }
        }
      }
      if (['ticket', 'task', 'maintenance'].contains(kind)) {
        actions.add(attachmentButtons('record', r['id']));
        action('Add a photo', () => upload('record', r['id']));
      }
      if (kind == 'leave') {
        if (staff && status == 'submitted') {
          action(
            'Approve leave',
            () => change('approved', guardian: true),
            primary: true,
          );
          action('Reject leave', () => change('rejected'));
        }
        if (staff && status == 'approved') {
          action('Record departure', () => change('departed'));
        }
        if (staff && status == 'departed') {
          action('Record return', () => change('returned'));
        }
        if (['submitted', 'approved'].contains(status)) {
          action('Cancel request', () => change('cancelled'));
        }
      }
      if (staff && kind == 'task') {
        action(
          'Set recurrence',
          () => form(
            'Task recurrence',
            'task.repeat',
            [
              const FormFieldSpec(
                'cadence_days',
                'Repeat',
                type: 'choice',
                initial: '1',
                choices: {
                  '1': 'Every day',
                  '7': 'Every week',
                  '0': 'Stop repeating',
                },
              ),
            ],
            initial: {'id': r['details']?['source_id'] ?? r['id']},
            description: 'Creates dated occurrences automatically. Missed occurrences remain visible.',
          ),
        );
      }
      if (staff && kind == 'task' && status == 'scheduled') {
        action('Mark completed', () => change('completed'), primary: true);
        action('Cancel task', () => change('cancelled'));
      }
      if (staff && kind == 'maintenance') {
        for (final s in ['in_progress', 'resolved', 'reopened']) {
          action(label(s), () => change(s));
        }
      }
      if (staff && kind == 'guest' && status == 'checked_in') {
        action('Record departure', () => change('checked_out'));
      }
      if (staff && kind == 'fingerprint') {
        for (final s in ['pending', 'registered', 'failed']) {
          action('Mark $s', () => change(s));
        }
      }
      if (staff && kind == 'content') {
        for (final s in ['draft', 'published', 'archived']) {
          action(label(s), () => change(s));
        }
      }
      if (admin && kind == 'rating') {
        action('Publish redacted feedback', () => createRecord('feedback'));
      }
      if (admin && ['deletion', 'transfer'].contains(kind)) {
        action('Begin review', () => change('processing'));
        action('Request information', () => change('needs_information'));
        action('Reject request', () => change('rejected'));
        if (kind == 'transfer') {
          action('Confirm transfer completed', () => change('completed'));
        }
        if (kind == 'deletion' && status != 'completed') {
          action(
            'Process account deletion',
            () => form(
              'Erase resident account',
              'delete_account',
              [
                const FormFieldSpec(
                  'note',
                  'Identity confirmation and retained-record explanation',
                  type: 'multiline',
                ),
              ],
              initial: {'id': r['id']},
              description: 'Record checkout first. This revokes access, erases the login and anonymizes the profile. Retained business evidence follows the approved retention policy. Unpaid dues are preserved.',
              button: 'Erase account',
              submit: (payload) async {
                if (store.demo) {
                  throw Exception(
                    'Account erasure is available only in the live administrator workspace.',
                  );
                }
                final result = await store.api('delete_account', payload);
                await store.refresh();
                return result;
              },
            ),
          );
        }
      }
    }
    if (table == 'expenses') {
      actions.add(attachmentButtons('expense', r['id']));
      action('Add receipt', () => upload('expense', r['id']));
      if (admin && r['status'] == 'submitted') {
        for (final status in ['approved', 'rejected']) {
          action(
            label(status),
            () => confirmCommand(
              context,
              store,
              label(status),
              'expense.decide',
              {'id': r['id'], 'status': status},
              reason: true,
            ),
          );
        }
      }
      if (r['status'] == 'approved') {
        action(
          'Submit external payment evidence',
          () => form(
            'Record external disbursement',
            'expense.pay',
            [
              const FormFieldSpec('amount', 'Amount paid', type: 'money'),
              const FormFieldSpec('reference', 'Bank / payment reference'),
              FormFieldSpec(
                'paid_on',
                'Payment date',
                type: 'date',
                initial: dateInput(),
              ),
            ],
            initial: {'id': r['id']},
            description: 'An administrator must verify this evidence before it appears as paid.',
          ),
        );
      }
      for (final d
          in data
              .rows('disbursements')
              .where((d) => d['expense_id'] == r['id'])) {
        actions.add(
          rowTile(
            '${money(d['amount'])} · ${d['reference']}',
            dateLabel(d['paid_on']),
            d['status'],
            () => detail('disbursements', d),
          ),
        );
      }
    }
    if (table == 'disbursements' && admin) {
      for (final status
          in r['status'] == 'submitted'
              ? ['verified', 'rejected']
              : r['status'] == 'verified'
              ? ['reversed']
              : <String>[]) {
        action(
          label(status),
          () => confirmCommand(
            context,
            store,
            label(status),
            'expense.verify_payment',
            {'id': r['id'], 'status': status},
            reason: true,
          ),
        );
      }
    }
    return actions;
  }

  Future<void> showNotifications() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.surface,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .65,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Your updates',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            if (data.rows('notifications').isEmpty)
              const Text('You’re all caught up.'),
            for (final n in data.rows('notifications'))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(n['title']),
                subtitle: Text(
                  '${n['body']}\n${dateLabel(n['created_at'], time: true)}',
                ),
                trailing: n['read_at'] == null
                    ? const Icon(Icons.circle, size: 9, color: Palette.green)
                    : null,
                onTap: () async {
                  await store.command('notification.read', {'id': n['id']});
                  if (context.mounted) Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class ReportsView extends StatefulWidget {
  const ReportsView({super.key, required this.store, this.property});
  final FalimeesStore store;
  final String? property;
  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  late DateTime from = DateTime(DateTime.now().year, DateTime.now().month),
      to = DateTime.now();
  late Future<List<JsonRow>> report;
  late Future<JsonRow> activity;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant ReportsView old) {
    super.didUpdateWidget(old);
    if (old.property != widget.property) load();
  }

  void load() {
    activity = widget.store.activity(
      dateInput(from),
      dateInput(to),
      widget.property,
    );
    report = widget.store.report(
      dateInput(from),
      dateInput(to),
      widget.property,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        widget.store.admin ? 'A clearer picture' : 'Reports',
        style: Theme.of(context).textTheme.headlineLarge
            ?.copyWith(fontSize: widget.store.admin ? 32 : 26),
      ),
      const SizedBox(height: 8),
      const Text(
        'Verified collections and disbursements. Deposits stay separate.',
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                initialDateRange: DateTimeRange(start: from, end: to),
              );
              if (range != null) {
                setState(() {
                  from = range.start;
                  to = range.end;
                  load();
                });
              }
            },
            icon: const Icon(Icons.date_range),
            label: Text(
              '${dateLabel(dateInput(from))} — ${dateLabel(dateInput(to))}',
            ),
          ),
          IconButton(
            tooltip: 'Refresh report',
            onPressed: () => setState(load),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      const SizedBox(height: 20),
      FutureBuilder<List<JsonRow>>(
        future: report,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return SurfaceCard(child: Text(readableError(snapshot.error!)));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snapshot.data!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: rows.isEmpty
                      ? null
                      : () async {
                          try {
                            final fresh = await widget.store.report(
                              dateInput(from),
                              dateInput(to),
                              widget.property,
                              export: true,
                            );
                            final result = await exportCsv(
                              'falimees-report-${dateInput(to)}.csv',
                              fresh,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(SnackBar(content: Text(result)));
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(readableError(e))),
                              );
                            }
                          }
                        },
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Export CSV'),
                ),
              ),
              const SizedBox(height: 16),
              if (!widget.store.admin)
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          r['property'],
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Palette.mint,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Rent collected',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Palette.muted,
                                ),
                              ),
                              Text(
                                money(r['rent_collected']),
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${money(r['outstanding'])} outstanding',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text(
                            'Financial breakdown',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          children: [
                            for (final key in ['deposit_held', 'expenses_paid'])
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(label(key)),
                                trailing: Text(money(r[key])),
                              ),
                          ],
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text(
                            'Occupancy & operations',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          children: [
                            for (final fact in [
                              (
                                'Occupied beds',
                                '${r['occupied']} / ${r['serviceable_beds']}',
                              ),
                              ('Reserved beds', '${r['reserved']}'),
                              ('Tasks completed', '${r['tasks_completed']}'),
                              ('Open complaints', '${r['open_complaints']}'),
                              ('Open maintenance', '${r['open_maintenance']}'),
                            ])
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(fact.$1),
                                trailing: Text(fact.$2),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              if (widget.store.admin)
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r['property'],
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 30,
                            runSpacing: 20,
                            children: [
                              for (final key in [
                                'rent_collected',
                                'outstanding',
                                'deposit_held',
                                'expenses_paid',
                                if (widget.store.admin) 'salaries_paid',
                              ])
                                SizedBox(
                                  width: 190,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Eyebrow(label(key)),
                                      const SizedBox(height: 6),
                                      Text(
                                        money(r[key]),
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const Divider(height: 32),
                          Text(
                            'Current occupancy: ${r['occupied']} / ${r['serviceable_beds']} serviceable beds · ${r['reserved']} reserved',
                          ),
                          Text(
                            'Tasks completed: ${r['tasks_completed']} · Open complaints: ${r['open_complaints']} · Open maintenance: ${r['open_maintenance']}',
                          ),
                        ],
                      ),
                    ),
                  ),
              FutureBuilder<JsonRow>(
                future: activity,
                builder: (context, activitySnapshot) {
                  if (activitySnapshot.hasError) {
                    return Text(readableError(activitySnapshot.error!));
                  }
                  final activityData = activitySnapshot.data;
                  if (activityData == null) return const SizedBox.shrink();
                  if (!widget.store.admin) {
                    return ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'Monthly activity',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      children: [
                        for (final m in activityData['months'] ?? [])
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${m['property']} · ${m['month']}'),
                            subtitle: Text(
                              'Maintenance opened: ${m['maintenance_opened']}\nLate tasks: ${m['tasks_completed_late']} · Missed: ${m['tasks_missed']}',
                            ),
                          ),
                        if ((activityData['months'] as List? ?? []).isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text('No activity in this period.'),
                          ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final m in activityData['months'] ?? [])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SurfaceCard(
                            child: Text(
                              '${m['property']} · ${m['month']}\nMaintenance opened: ${m['maintenance_opened']} · Tasks completed late: ${m['tasks_completed_late']} · Tasks still missed: ${m['tasks_missed']}',
                            ),
                          ),
                        ),
                      if (widget.store.admin)
                        for (final m in activityData['managers'] ?? [])
                          ListTile(
                            title: Text(m['full_name']),
                            subtitle: Text(
                              '${m['entries']} operational entries · ${m['payments_reviewed']} payment reviews (by payment submission date)',
                            ),
                          ),
                    ],
                  );
                },
              ),
              const Text(
                'Occupancy is a current snapshot. Outstanding amounts reflect current verified allocations against charges due through the selected end date. These are operational summaries, not formal accounts.',
                style: TextStyle(color: Palette.muted, fontSize: 12),
              ),
            ],
          );
        },
      ),
    ],
  );
}
