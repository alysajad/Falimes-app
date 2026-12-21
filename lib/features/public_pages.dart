import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/release_config.dart';
import '../data/models.dart';
import '../theme/falimees_theme.dart';

class PolicyLinks extends StatelessWidget {
  const PolicyLinks({super.key, this.onDeleteRequest});
  final VoidCallback? onDeleteRequest;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const PublicPage(privacy: true),
          ),
        ),
        child: const Text('Privacy policy'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const PublicPage())),
        child: const Text('Support'),
      ),
      if (onDeleteRequest != null)
        TextButton(
          onPressed: onDeleteRequest,
          child: const Text('Account deletion'),
        ),
    ],
  );
}

/// The same content is used by the standalone, no-JavaScript public website.
class PublicPage extends StatefulWidget {
  const PublicPage({super.key, this.privacy = false, this.deletion = false});
  final bool privacy, deletion;

  @override
  State<PublicPage> createState() => _PublicPageState();
}

class _PublicPageState extends State<PublicPage> {
  late final content = rootBundle.loadString('assets/legal/public_pages.json');

  String resolve(String value) =>
      value.replaceAllMapped(RegExp(r'\{\{([A-Z_]+)\}\}'), (match) {
        final configured = ReleaseConfig.legalValues[match[1]];
        return configured == null || configured.isEmpty
            ? '[Awaiting operator configuration]'
            : match[1] == 'PRIVACY_LAST_UPDATED'
            ? dateLabel(configured)
            : configured;
      });

  Future<void> email() async {
    final uri = Uri(
      scheme: 'mailto',
      path: ReleaseConfig.supportEmail,
      query:
          'subject=${Uri.encodeComponent(widget.deletion ? 'Falimees account deletion request' : 'Falimees support')}',
    );
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {
      /* The selectable address remains available without an email app. */
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Copy the email address below and send your request using any email service.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Wordmark(size: 32)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: FutureBuilder<String>(
          future: content,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Unable to load this page. Please try again.'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final pages = jsonDecode(snapshot.data!) as Map<String, dynamic>;
            final page =
                pages[widget.privacy
                        ? 'privacy'
                        : widget.deletion
                        ? 'deletion'
                        : 'support']
                    as Map<String, dynamic>;
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  page['title'] as String,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                if (!ReleaseConfig.legalApproved)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Preview notice — operator details and retention terms need approval before publication.',
                    ),
                  ),
                for (final section in page['sections'] as List) ...[
                  const SizedBox(height: 20),
                  Text(
                    section['heading'] as String,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(resolve(section['body'] as String)),
                ],
                if (ReleaseConfig.supportEmail.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  SelectableText(ReleaseConfig.supportEmail),
                  TextButton.icon(
                    onPressed: email,
                    icon: const Icon(Icons.email_outlined),
                    label: Text(
                      widget.deletion
                          ? 'Email deletion request'
                          : 'Email support',
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  children: [
                    TextButton(
                      onPressed: () => context.go('/privacy'),
                      child: const Text('Privacy policy'),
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
                OutlinedButton(
                  onPressed: () => context.go('/'),
                  child: const Text('Back to Falimees'),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
