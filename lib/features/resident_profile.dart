import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../shared/profile_picture.dart';
import '../theme/falimees_theme.dart';
import 'public_pages.dart';

class ResidentProfile extends StatelessWidget {
  const ResidentProfile({
    super.key,
    required this.profile,
    required this.onEdit,
    required this.onUpload,
    required this.attachments,
    required this.onNotifications,
    required this.onEnablePush,
    required this.onDeleteRequest,
    required this.onSignOut,
    this.store,
    this.propertyName,
    this.room,
    this.checkedIn,
  });

  final JsonRow profile;
  final FalimeesStore? store;
  final String? propertyName, room, checkedIn;
  final Widget attachments;
  final VoidCallback onEdit,
      onUpload,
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
            LayoutBuilder(
              builder: (context, bounds) {
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProfilePicture(profile: profile, store: store, size: 48),
                    const SizedBox(height: 10),
                    Text(
                      name.isEmpty ? 'My profile' : name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text('${profile['email'] ?? ''}', style: secondary),
                    TextButton.icon(
                      onPressed: onEdit,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 44),
                        alignment: Alignment.centerLeft,
                        textStyle: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const Icon(CupertinoIcons.pencil, size: 13),
                      iconAlignment: IconAlignment.end,
                      label: const Text('Edit profile'),
                    ),
                  ],
                );
                final stay = Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Palette.mint.withValues(alpha: .65),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your stay',
                        style: TextStyle(fontSize: 10, color: Palette.muted),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        propertyName ?? 'Not checked in',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (room != null) ...[
                        const SizedBox(height: 5),
                        Text(room!, style: const TextStyle(fontSize: 11)),
                      ],
                      if (checkedIn != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          'Since $checkedIn',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Palette.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
                if (MediaQuery.textScalerOf(context).scale(12) > 17 ||
                    bounds.maxWidth < 270) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [details, const SizedBox(height: 8), stay],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 3, child: details),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: stay),
                  ],
                );
              },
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
                if (store == null || store!.pushEnabled)
                  _row(
                    icon: CupertinoIcons.device_phone_portrait,
                    title: 'Enable mobile notifications',
                    subtitle: 'Optional updates on this device',
                    onTap: onEnablePush,
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onSignOut,
                icon: const Icon(CupertinoIcons.square_arrow_right, size: 17),
                label: const Text('Sign out'),
              ),
            ),
            const SizedBox(height: 12),
            const PolicyLinks(),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onDeleteRequest,
                style: TextButton.styleFrom(
                  foregroundColor: Palette.error,
                  textStyle: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(CupertinoIcons.trash, size: 16),
                label: const Text('Request account deletion'),
              ),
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
