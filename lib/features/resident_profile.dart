import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/falimees_theme.dart';

class ResidentProfile extends StatelessWidget {
  const ResidentProfile({
    super.key,
    required this.profile,
    required this.onEdit,
    required this.onUpload,
    required this.attachments,
    required this.onFingerprint,
    required this.onNotifications,
    required this.onEnablePush,
    required this.onDeleteRequest,
    required this.onSignOut,
    this.propertyName,
    this.room,
    this.checkedIn,
  });

  final JsonRow profile;
  final String? propertyName, room, checkedIn;
  final Widget attachments;
  final VoidCallback onEdit,
      onUpload,
      onFingerprint,
      onNotifications,
      onEnablePush,
      onDeleteRequest,
      onSignOut;

  static const secondary = TextStyle(
    fontSize: 12,
    color: Palette.muted,
    height: 1.5,
  );
  static const titleStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    final name = '${profile['full_name'] ?? ''}'.trim();
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Palette.mint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        name.isEmpty
                            ? 'F'
                            : name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? 'My profile' : name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text('${profile['email'] ?? ''}', style: secondary),
                        TextButton.icon(
                          onPressed: onEdit,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(48, 44),
                            foregroundColor: Palette.deepGreen,
                            alignment: Alignment.centerLeft,
                            textStyle: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          label: const Text('Edit profile'),
                          icon: const Icon(CupertinoIcons.pencil, size: 14),
                          iconAlignment: IconAlignment.end,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (propertyName != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Palette.mint.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Icon(
                        CupertinoIcons.house,
                        size: 21,
                        color: Palette.deepGreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Your stay', style: secondary),
                          const SizedBox(height: 3),
                          Text(
                            propertyName!,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (room != null)
                            Text(room!, style: const TextStyle(fontSize: 13)),
                          if (checkedIn != null) ...[
                            const SizedBox(height: 4),
                            Text('Checked in $checkedIn', style: secondary),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              const Text(
                'Your stay details will appear after check-in.',
                style: secondary,
              ),
            const SizedBox(height: 24),
            const Text(
              'Your details',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            _expand(
              icon: CupertinoIcons.doc_text,
              title: 'Identity documents',
              subtitle:
                  '${label('${profile['identity_status'] ?? 'pending'}')} · Private files',
              children: [
                const Text(
                  'Only you and Falimees administrators can view these files. Your manager sees verification status.',
                  style: secondary,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onUpload,
                    icon: const Icon(CupertinoIcons.arrow_up_doc, size: 17),
                    label: const Text('Upload ID image'),
                  ),
                ),
                attachments,
              ],
            ),
            _row(
              icon: CupertinoIcons.person_2,
              title: 'Guardian & emergency contact',
              subtitle:
                  '${profile['emergency_contact'] ?? 'Add a contact'}'
                  '${profile['guardian_verified'] == true ? ' · Guardian verified' : ''}',
              onTap: onEdit,
            ),
            _row(
              icon: Icons.fingerprint_rounded,
              title: 'Fingerprint registration',
              subtitle: 'Check your registration status',
              onTap: onFingerprint,
            ),
            const SizedBox(height: 24),
            const Text(
              'Preferences',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            _expand(
              icon: CupertinoIcons.bell,
              title: 'Notifications',
              subtitle: 'Updates & device alerts',
              children: [
                _row(
                  icon: CupertinoIcons.tray,
                  title: 'View notifications',
                  onTap: onNotifications,
                ),
                _row(
                  icon: CupertinoIcons.device_phone_portrait,
                  title: 'Enable mobile notifications',
                  subtitle: 'Optional updates on this device',
                  onTap: onEnablePush,
                ),
              ],
            ),
            _expand(
              icon: CupertinoIcons.person_crop_circle,
              title: 'Account options',
              subtitle: 'Sign out or request deletion',
              children: [
                _row(
                  icon: CupertinoIcons.square_arrow_right,
                  title: 'Sign out',
                  onTap: onSignOut,
                ),
                _row(
                  icon: CupertinoIcons.trash,
                  title: 'Request account deletion',
                  subtitle: 'Send a request to administration',
                  onTap: onDeleteRequest,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? subtitle,
  }) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Palette.line)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 21, color: Palette.deepGreen),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: titleStyle),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(subtitle, style: secondary),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              CupertinoIcons.chevron_right,
              size: 13,
              color: Palette.muted,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _expand({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) => ExpansionTile(
    key: PageStorageKey('profile-$title'),
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(left: 8, right: 8, bottom: 14),
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    shape: const Border(bottom: BorderSide(color: Palette.line)),
    collapsedShape: const Border(bottom: BorderSide(color: Palette.line)),
    iconColor: Palette.deepGreen,
    collapsedIconColor: Palette.muted,
    leading: Icon(icon, size: 21, color: Palette.deepGreen),
    title: Text(title, style: titleStyle),
    subtitle: Text(subtitle, style: secondary),
    children: children,
  );
}
