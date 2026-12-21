import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme/falimees_theme.dart';
import 'auth_screen.dart';
import 'forms.dart';
import 'public_pages.dart';

List<String> _parts(dynamic value, [String separator = ',']) =>
    (value as String? ?? '')
        .split(separator)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

Future<void> applyForHostel(
  BuildContext context,
  FalimeesStore store,
  JsonRow? hostel, {
  String? propertyId,
}) async {
  final referral = hostel == null;
  final waiting = !referral && hostel['available'] == 0;
  final requestId = const Uuid().v4();
  final rooms = _parts(hostel?['rooms']);
  final result = await showCommandForm(
    context,
    store,
    title: referral
        ? 'Refer a resident'
        : waiting
        ? 'Join the waiting list'
        : 'Apply to ${hostel['name']}',
    action: 'apply',
    description:
        (store.sampleCatalogue ? 'Demo only. No emails will be sent.\n' : '') +
        (waiting
            ? 'When a bed opens you’ll have 24 hours to confirm interest.'
            : 'The administrator reviews all applications. Your manager confirms the bed separately.'),
    fields: [
      if (referral)
        FormFieldSpec(
          'property_id',
          'Hostel',
          type: 'choice',
          initial: propertyId,
          choices: {
            for (final h in store.snapshot!.rows('properties'))
              h['id']: h['name'],
          },
        ),
      const FormFieldSpec('full_name', 'Full name'),
      const FormFieldSpec('phone', 'Mobile number'),
      const FormFieldSpec('email', 'Email address', type: 'email'),
      FormFieldSpec(
        'preferred_date',
        'Preferred move-in date',
        type: 'date',
        initial: dateInput(hostelDay(DateTime.now())),
      ),
      FormFieldSpec(
        'room_type',
        'Room preference',
        type: rooms.isEmpty ? 'text' : 'choice',
        choices: {for (final room in rooms) room: room},
        required: false,
      ),
      const FormFieldSpec(
        'note',
        'Additional requirements',
        type: 'multiline',
        required: false,
      ),
      FormFieldSpec(
        'consent',
        referral
            ? 'The applicant agreed to share these details under our privacy policy.'
            : 'I have read the privacy policy and agree to share my details for admission.',
        type: 'bool',
      ),
    ],
    button: referral
        ? 'Send for approval'
        : waiting
        ? 'Join waiting list'
        : 'Send application',
    submit: (p) {
      if (p['consent'] != true) {
        throw const FormatException('Please acknowledge the privacy policy.');
      }
      if (!RegExp(
        r'^\d{7,15}$',
      ).hasMatch((p['phone'] as String).replaceAll(RegExp(r'[+ ()-]'), ''))) {
        throw const FormatException('Enter a valid phone number.');
      }
      if ((p['preferred_date'] as String).compareTo(
            dateInput(hostelDay(DateTime.now())),
          ) <
          0) {
        throw const FormatException('Choose today or a future date.');
      }
      return store.admission(referral ? 'refer' : 'apply', {
        ...p,
        'request_id': requestId,
        if (!referral) 'property_id': hostel['property_id'],
      });
    },
  );
  if (result == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        result['status'] == 'waiting'
            ? 'On the waiting list'
            : 'Application received',
      ),
      content: SelectableText(
        'Reference\n${result['id']}\n\n${store.sampleCatalogue
            ? 'Demo only. This request stays on this device until reload.'
            : result['status'] == 'waiting'
            ? 'We’ll email the applicant when a bed opens. Confirm interest within 24 hours.'
            : 'We’ll email the applicant after review. No bed has been reserved.'}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class Discovery extends StatefulWidget {
  const Discovery({super.key, required this.store});
  final FalimeesStore store;
  @override
  State<Discovery> createState() => _DiscoveryState();
}

class _DiscoveryState extends State<Discovery> {
  final search = TextEditingController();
  final scroll = ScrollController();
  List<JsonRow> items = [];
  String? area, room, selected, error;
  int? budget;
  bool login = false, busy = false;
  late final Timer timer;
  late final AppLifecycleListener lifecycle;
  bool active = true;

  @override
  void initState() {
    super.initState();
    refresh();
    lifecycle = AppLifecycleListener(
      onPause: () => active = false,
      onResume: () {
        active = true;
        refresh();
      },
    );
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (active && !login) refresh();
    });
  }

  @override
  void dispose() {
    timer.cancel();
    lifecycle.dispose();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (busy) return;
    busy = true;
    try {
      final rows = await widget.store.catalogue();
      rows.sort((a, b) {
        final aOpen = a['accepting'] == true && integer(a['available']) > 0;
        final bOpen = b['accepting'] == true && integer(b['available']) > 0;
        return aOpen == bOpen
            ? (a['name'] as String).compareTo(b['name'])
            : aOpen
            ? -1
            : 1;
      });
      if (!mounted) return;
      setState(() {
        items = rows;
        error = null;
        if (!items.any((e) => e['property_id'] == selected)) selected = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = readableError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void back() => setState(() {
    if (!login) selected = null;
    login = false;
  });
  Future<void> respond() async {
    final result = await showCommandForm(
      context,
      widget.store,
      title: 'Application code',
      action: 'respond',
      description: 'Use the private code in your Falimees email. Withdrawing removes your application and releases any hold.',
      fields: const [
        FormFieldSpec('token', 'Private code'),
        FormFieldSpec(
          'response',
          'Your decision',
          type: 'choice',
          choices: {
            'confirm': 'Confirm interest in an offer',
            'withdraw': 'Decline or withdraw',
          },
        ),
      ],
      button: 'Send decision',
      submit: (p) {
        if (!RegExp(r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$')
            .hasMatch(p['token'])) {
          throw const FormatException(
            'Copy the complete code from your email.',
          );
        }
        return widget.store.admission('respond', {
          'token': p['token'],
          'confirm_interest': p['response'] == 'confirm',
        });
      },
    );
    if (!mounted || result == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result['status'] == 'confirmed'
              ? 'Interest confirmed. Your application is awaiting review.'
              : 'Application withdrawn.',
        ),
      ),
    );
    refresh();
  }

  Widget filter(
    String name,
    String? value,
    Iterable<String> choices,
    ValueChanged<String?> update,
  ) {
    return PopupMenuButton<String>(
      tooltip: name,
      onSelected: (v) => setState(() => update(v.isEmpty ? null : v)),
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text('Any ${name.toLowerCase()}')),
        for (final item in choices.toSet())
          PopupMenuItem(value: item, child: Text(item)),
      ],
      child: Chip(
        backgroundColor: value == null ? Palette.surface : Palette.limeTint,
        label: Text(value ?? name),
        avatar: const Icon(Icons.keyboard_arrow_down, size: 18),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = items.where((e) => e['property_id'] == selected).firstOrNull;
    return PopScope(
      canPop: h == null && !login,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: login
          ? Scaffold(
              appBar: AppBar(leading: BackButton(onPressed: back)),
              body: AuthScreen(store: widget.store),
            )
          : Scaffold(
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: h == null ? 1050 : 700,
                    ),
                    child: _content(h),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _content(JsonRow? h) => RefreshIndicator(
    onRefresh: refresh,
    child: ListView(
      key: ValueKey(selected),
      controller: scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 48),
      children: [
        Row(
          children: [
            if (h != null) BackButton(onPressed: back),
            const Expanded(child: Wordmark(size: 26)),
            TextButton(
              onPressed: () => setState(() => login = true),
              child: const Text('Sign in'),
            ),
          ],
        ),
        if (widget.store.sampleCatalogue)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Preview · Sample properties and prices',
              style: TextStyle(color: Palette.muted),
            ),
          ),
        if (error != null)
          SurfaceCard(
            child: Column(
              children: [
                Text(error!),
                TextButton(onPressed: refresh, child: const Text('Try again')),
              ],
            ),
          ),
        const SizedBox(height: 22),
        if (h == null) ..._searchResults() else ..._details(h),
        const SizedBox(height: 18),
        const PolicyLinks(),
      ],
    ),
  );
  List<Widget> _searchResults() {
    final matches = items
        .where(
          (e) =>
              "${e['name']} ${e['locality']}".toLowerCase().contains(
                search.text.trim().toLowerCase(),
              ) &&
              (area == null || e['locality'] == area) &&
              (budget == null || integer(e['rent']) <= budget!) &&
              (room == null || _parts(e['rooms']).contains(room)),
        )
        .toList();
    final budgets = {
      for (final n in [500000, 750000, 1000000, 1500000, 2000000]) money(n): n,
    };
    final type = Theme.of(context).textTheme;
    return [
      Text('Find your hostel\nin Kochi', style: type.headlineLarge),
      const SizedBox(height: 18),
      TextField(
        controller: search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded),
          hintText: 'Search by hostel or area',
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () => setState(search.clear),
                  icon: const Icon(Icons.close),
                ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        children: [
          filter(
            'Area',
            area,
            items
                .map((e) => e['locality'] as String)
                .where((s) => s.isNotEmpty),
            (v) => area = v,
          ),
          filter(
            'Budget',
            budget == null ? null : money(budget),
            budgets.keys,
            (v) => budget = budgets[v],
          ),
          filter(
            'Room type',
            room,
            items.expand((e) => _parts(e['rooms'])),
            (v) => room = v,
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: Text(
              '${matches.length} ${matches.length == 1 ? 'hostel' : 'hostels'}',
              style: type.titleLarge,
            ),
          ),
          TextButton(onPressed: respond, child: const Text('Application code')),
        ],
      ),
      if (busy && items.isEmpty)
        const LinearProgressIndicator()
      else if (matches.isEmpty && error == null)
        SurfaceCard(
          child: Column(
            children: [
              Text(
                items.isEmpty
                    ? 'No hostels are listed yet.'
                    : 'No hostels match your search.',
              ),
              if (items.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() {
                    area = room = null;
                    budget = null;
                    search.clear();
                  }),
                  child: const Text('Clear filters'),
                ),
            ],
          ),
        ),
      LayoutBuilder(
        builder: (_, c) {
          final cols = c.maxWidth > 950
              ? 3
              : c.maxWidth > 615
              ? 2
              : 1;
          return Wrap(
            spacing: 16,
            runSpacing: 18,
            children: [
              for (final item in matches)
                SizedBox(
                  width: (c.maxWidth - (cols - 1) * 16) / cols,
                  child: _card(item),
                ),
            ],
          );
        },
      ),
    ];
  }

  Widget _card(JsonRow item) => Semantics(
    container: true,
    child: SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Gallery(item),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Summary(item, stale: error != null),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      scroll.jumpTo(0);
                      setState(() => selected = item['property_id']);
                      refresh();
                    },
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('View details'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  List<Widget> _details(JsonRow h) {
    final type = Theme.of(context).textTheme;
    return [
      _Gallery(h, detail: true),
      const SizedBox(height: 18),
      _Summary(h, stale: error != null),
      const SizedBox(height: 12),
      Text(h['description'], style: type.bodyLarge),
      if (_map(h) != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.map_outlined),
            label: const Text('Open map'),
            onPressed: () async {
              if (!await launchUrl(
                    _map(h)!,
                    mode: LaunchMode.externalApplication,
                  ) &&
                  mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Map unavailable.')),
                );
              }
            },
          ),
        ),
      const SizedBox(height: 16),
      SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final pair in [
              ('Rooms', h['rooms']),
              ('Deposit', money(h['deposit'])),
              ('Amenities', h['amenities']),
              ('House rules', h['rules']),
            ]) ...[
              Text(pair.$1, style: type.titleLarge),
              Text(pair.$2),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: h['accepting'] == true && error == null
            ? () => applyForHostel(context, widget.store, h)
            : null,
        child: Text(
          h['accepting'] != true
              ? 'Applications paused'
              : h['available'] == 0
              ? 'Join waiting list'
              : 'Apply now',
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Availability can change. The hostel manager confirms your bed after approval.',
        textAlign: TextAlign.center,
      ),
    ];
  }

  Uri? _map(JsonRow h) => Uri.tryParse(h['map_url'] ?? '')?.scheme == 'https'
      ? Uri.parse(h['map_url'])
      : null;
}

class _Summary extends StatelessWidget {
  const _Summary(this.item, {required this.stale});
  final JsonRow item;
  final bool stale;
  @override
  Widget build(BuildContext context) {
    final n = item['available'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item['name'], style: Theme.of(context).textTheme.headlineMedium),
        Text(item['locality'], style: const TextStyle(color: Palette.muted)),
        const SizedBox(height: 8),
        Text(
          'From ${money(item['rent'])} / month',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: n == 0 ? Palette.peach : Palette.limeTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              stale
                  ? 'Refresh availability'
                  : item['accepting'] != true
                  ? 'Applications paused'
                  : n == 0
                  ? 'Full · Waiting list open'
                  : '$n ${n == 1 ? 'bed' : 'beds'} available',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery(this.item, {this.detail = false});
  final JsonRow item;
  final bool detail;
  @override
  Widget build(BuildContext context) {
    final photos = _parts(item['photos'], '\n');
    final fallback = ColoredBox(
      color: item['name'] == 'Lake House' ? Palette.blue : Palette.limeTint,
      child: Image.asset(
        'assets/illustrations/green-hostel.png',
        fit: BoxFit.contain,
        semanticLabel: 'Hostel illustration',
      ),
    );
    Widget frame(int i) => ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: photos.isEmpty
          ? fallback
          : Image.network(
              photos[i],
              fit: BoxFit.cover,
              semanticLabel: "${item['name']} photo ${i + 1}",
              errorBuilder: (_, _, _) => fallback,
            ),
    );
    return AspectRatio(
      aspectRatio: 1.8,
      child: detail && photos.length > 1
          ? CarouselView.weighted(
              flexWeights: const [6, 1],
              itemSnapping: true,
              children: [for (int i = 0; i < photos.length; i++) frame(i)],
            )
          : frame(0),
    );
  }
}
