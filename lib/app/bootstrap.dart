import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/store.dart';
import '../features/auth_screen.dart';
import '../features/shell.dart';
import '../theme/falimees_theme.dart';

final storeProvider = Provider<FalimeesStore>(
  (ref) => throw StateError('Bootstrap must supply the store.'),
);
Future<void> bootstrap({bool staffPortal = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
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
  if (['resident', 'manager', 'admin'].contains(demoRole)) {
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
      GoRoute(path: '/', builder: (_, _) => const AppGate()),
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
    title: widget.staffPortal ? 'Falimees · Staff' : 'Falimees',
    debugShowCheckedModeBanner: false,
    theme: falimeesTheme(),
    routerConfig: router,
  );
}

class AppGate extends ConsumerWidget {
  const AppGate({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        if (!store.loggedIn) {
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

class PublicPage extends StatelessWidget {
  const PublicPage({super.key, this.privacy = false, this.deletion = false});
  final bool privacy, deletion;
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');
  static const legalEntity = String.fromEnvironment('LEGAL_ENTITY');
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Wordmark(size: 32)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              privacy
                  ? 'Your information'
                  : deletion
                  ? 'Request account deletion'
                  : 'How can we help?',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 24),
            Text(
              privacy
                  ? 'Falimees stores your admission information, stay, rent records and service requests. Only you and Falimees administrators can open your identity documents. Property managers see your verification status and the information needed to manage your stay. Ratings identify you to administrators; managers see summaries and reviewed comments.'
                  : deletion
                  ? 'Sign in and open Me → Request account deletion. If you cannot sign in, contact your hostel office and ask them to record an account-deletion request after verifying your identity. Outstanding dues do not prevent you from making this request. Administrators will explain any business records that must be retained.'
                  : 'For hostel matters, contact the office listed on your Home screen. For a service issue, open Services → Complaints & support. For account recovery, use the password-reset option or contact the hostel office.',
            ),
            const SizedBox(height: 24),
            if (legalEntity.isNotEmpty) Text('Operated by $legalEntity.'),
            if (supportEmail.isNotEmpty)
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri(
                    scheme: 'mailto',
                    path: supportEmail,
                    queryParameters: {
                      'subject': deletion
                          ? 'Falimees account deletion request'
                          : 'Falimees support',
                    },
                  ),
                ),
                icon: const Icon(Icons.email_outlined),
                label: Text(supportEmail),
              )
            else
              const Text(
                'Contact the office at your Falimees hostel for account help. Public support contact details are awaiting client configuration.',
              ),
            if (privacy)
              const Text(
                'Identity images are retained during your stay and for 90 days after final checkout, unless an authorized hold applies. Administrators explain the approved retention of other business records when processing deletion. Financial and audit references can remain after the login and personal profile are erased.',
              ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () => context.go('/'),
              child: const Text('Back to Falimees'),
            ),
          ],
        ),
      ),
    ),
  );
}
