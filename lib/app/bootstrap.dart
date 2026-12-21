import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/store.dart';
import '../shared/calendar_localizations.dart';
import '../features/auth_screen.dart';
import '../features/discovery.dart';
import '../features/shell.dart';
import '../theme/falimees_theme.dart';
import '../features/public_pages.dart';
import 'release_config.dart';

final storeProvider = Provider<FalimeesStore>(
  (ref) => throw StateError('Bootstrap must supply the store.'),
);
Future<void> bootstrap({bool staffPortal = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!ReleaseConfig.productionReady) {
    runApp(
      MaterialApp(
        theme: falimeesTheme(),
        home: const Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This release is not configured. Please contact your hostel office.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  SupabaseClient? client;
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, publishableKey: key);
    client = Supabase.instance.client;
  }
  final store = FalimeesStore(client);
  runApp(
    ProviderScope(
      overrides: [storeProvider.overrideWithValue(store)],
      child: FalimeesApp(staffPortal: staffPortal),
    ),
  );
  final demoRole = Uri.base.queryParameters['demo'];
  if (store.demoEnabled &&
      ['resident', 'manager', 'admin'].contains(demoRole)) {
    await store.enterDemo(demoRole!);
  } else {
    await store.refresh();
  }
}

class FalimeesApp extends StatefulWidget {
  const FalimeesApp({super.key, this.staffPortal = false});
  final bool staffPortal;
  @override
  State<FalimeesApp> createState() => _FalimeesAppState();
}

class _FalimeesAppState extends State<FalimeesApp> {
  late final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => AppGate(discover: !widget.staffPortal),
      ),
      GoRoute(path: '/reset-password', builder: (_, _) => const AppGate()),
      GoRoute(path: '/support', builder: (_, _) => const PublicPage()),
      GoRoute(
        path: '/privacy',
        builder: (_, _) => const PublicPage(privacy: true),
      ),
      GoRoute(
        path: '/delete-account',
        builder: (_, _) => const PublicPage(deletion: true),
      ),
    ],
  );
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    localizationsDelegates: const [HostelCalendarDelegate()],
    title: widget.staffPortal ? 'Falimees · Staff' : 'Falimees',
    debugShowCheckedModeBanner: false,
    theme: falimeesTheme(),
    routerConfig: router,
  );
}

class AppGate extends ConsumerWidget {
  const AppGate({super.key, this.discover = false});
  final bool discover;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        if (!store.loggedIn) {
          if (discover) return Discovery(store: store);
          return AuthScreen(key: const ValueKey('login'), store: store);
        }
        if (store.needsPassword) {
          return AuthScreen(
            key: const ValueKey('password'),
            store: store,
            mode: 'password',
          );
        }
        if (store.needsMfa) {
          return AuthScreen(
            key: const ValueKey('mfa'),
            store: store,
            mode: 'mfa',
          );
        }
        if (store.snapshot != null) return AppShell(store: store);
        return Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Wordmark(),
                    const SizedBox(height: 32),
                    if (store.loading)
                      const CircularProgressIndicator()
                    else ...[
                      Text(
                        store.error ??
                            'No access has been assigned to this account.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: store.refresh,
                        child: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: store.signOut,
                        child: const Text('Sign out'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
