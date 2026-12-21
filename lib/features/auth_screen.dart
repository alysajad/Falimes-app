import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/store.dart';
import '../data/models.dart';
import '../theme/falimees_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.store, this.mode = 'login'});
  final FalimeesStore store;
  final String mode;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController(),
      password = TextEditingController(),
      code = TextEditingController();
  bool busy = false;
  String? error, notice;
  @override
  void initState() {
    super.initState();
    if (widget.mode == 'mfa') {
      Future.microtask(() => work(widget.store.prepareMfa));
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> work(Future<void> Function() task) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) setState(() => error = readableError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final login = widget.mode == 'login', mfa = widget.mode == 'mfa';
    final form = SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Eyebrow(
            mfa
                ? 'A little extra protection'
                : login
                ? 'Welcome back'
                : 'Your account',
          ),
          const SizedBox(height: 12),
          Text(
            mfa
                ? 'Verify it’s you'
                : login
                ? 'Welcome home'
                : 'Set your password',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 12),
          Text(
            mfa
                ? 'Use your authenticator to unlock administrator access.'
                : login
                ? 'Sign in with the email invited by your hostel.'
                : 'Choose a password of at least 12 characters.',
          ),
          const SizedBox(height: 24),
          if (login) ...[
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email address'),
            ),
            const SizedBox(height: 16),
          ],
          if (!mfa)
            TextField(
              controller: password,
              obscureText: true,
              autofillHints: [
                login ? AutofillHints.password : AutofillHints.newPassword,
              ],
              decoration: const InputDecoration(labelText: 'Password'),
              onSubmitted: (_) => work(
                () => login
                    ? widget.store.signIn(email.text, password.text)
                    : widget.store.setPassword(password.text),
              ),
            ),
          if (mfa) ...[
            if (widget.store.mfaSecret != null) ...[
              const Text('Add this setup key to your authenticator app:'),
              const SizedBox(height: 12),
              SelectableText(widget.store.mfaSecret!),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: '6-digit authentication code',
              ),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(error!, style: const TextStyle(color: Palette.error)),
            ),
          ],
          if (notice != null) ...[
            const SizedBox(height: 16),
            Text(notice!, style: const TextStyle(color: Palette.forest)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy
                ? null
                : () => work(
                    () => mfa
                        ? widget.store.verifyMfa(code.text)
                        : login
                        ? widget.store.signIn(email.text, password.text)
                        : widget.store.setPassword(password.text),
                  ),
            child: busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    mfa
                        ? 'Verify code'
                        : login
                        ? 'Sign in'
                        : 'Save password',
                  ),
          ),
          if (login) ...[
            TextButton(
              onPressed: busy
                  ? null
                  : () => work(() async {
                      if (email.text.trim().isEmpty) {
                        throw Exception('Enter your email address first.');
                      }
                      await widget.store.resetPassword(email.text);
                      if (mounted) {
                        setState(
                          () => notice = 'If an account exists, you will receive a reset link.',
                        );
                      }
                    }),
              child: const Text('Forgot password?'),
            ),
            if (widget.store.demoEnabled) ...[
              const Divider(height: 32),
              const Eyebrow('Take a look around'),
              const SizedBox(height: 8),
              const Text('Explore a separate demo. No real data or payments.'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final role in ['resident', 'manager', 'admin'])
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => widget.store.enterDemo(role),
                      child: Text('${label(role)} demo'),
                    ),
                ],
              ),
            ],
          ] else
            TextButton(
              onPressed: widget.store.signOut,
              child: const Text('Sign out'),
            ),
        ],
      ),
    );
    return FreshBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Center(
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Padding(
                      padding: EdgeInsets.all(wide ? 48 : 24),
                      child: Flex(
                        direction: wide ? Axis.horizontal : Axis.vertical,
                        crossAxisAlignment: wide
                            ? CrossAxisAlignment.center
                            : CrossAxisAlignment.stretch,
                        children: [
                          if (wide)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 48),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Wordmark(size: 40),
                                    const SizedBox(height: 20),
                                    const Eyebrow('A place to belong'),
                                    const SizedBox(height: 24),
                                    Text(
                                      'Your home,\naway from home.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineLarge
                                          ?.copyWith(fontSize: 46),
                                    ),
                                    const SizedBox(height: 24),
                                    const FalimeesArt(height: 300),
                                    const SizedBox(height: 20),
                                    const Text(
                                      'Your stay, shared spaces and everyday moments.\nA little more organized. A lot more home.',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!wide) ...[
                            const Wordmark(size: 32),
                            const SizedBox(height: 8),
                            const Eyebrow('A place to belong'),
                            const FalimeesArt(height: 165),
                          ],
                          SizedBox(width: wide ? 420 : null, child: form),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 20,
            children: [
              TextButton(
                onPressed: () => context.go('/privacy'),
                child: const Text('Privacy'),
              ),
              TextButton(
                onPressed: () => context.go('/support'),
                child: const Text('Support'),
              ),
              TextButton(
                onPressed: () => context.go('/delete-account'),
                child: const Text('Account deletion'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
