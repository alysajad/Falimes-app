import 'package:flutter/material.dart';

import '../theme/falimees_theme.dart';

/// A curved white stay card with artwork raised above its upper edge.
class PropertyHero extends StatelessWidget {
  const PropertyHero({
    super.key,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.actionLabel,
    required this.onAction,
    required this.summaryActions,
    this.onCompleteProfile,
  });
  final String name, subtitle, description, actionLabel;
  final VoidCallback onAction;
  final Widget summaryActions;
  final VoidCallback? onCompleteProfile;
  static const textColor = Color(0xFF202020);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 560;
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: textColor),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(color: textColor, fontSize: 14),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            description,
            style: const TextStyle(color: textColor, fontSize: 13),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(foregroundColor: textColor),
            onPressed: onAction,
            child: Text(actionLabel),
          ),
          if (onCompleteProfile != null)
            TextButton(
              onPressed: onCompleteProfile,
              child: const Text('Complete profile'),
            ),
        ],
      );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: 22,
            child: PhysicalShape(
              clipper: const _ArcTopClipper(),
              color: Colors.white,
              shadowColor: Colors.black.withValues(alpha: .08),
              elevation: 2,
              child: const SizedBox.expand(),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              wide ? 30 : 20,
              72,
              wide ? 24 : 12,
              28,
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: details,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: Column(
                        children: [
                          SizedBox(
                            height: wide ? 160 : 128,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned(
                                  top: -64,
                                  left: 0,
                                  right: 0,
                                  child: FalimeesArt(
                                    height: wide ? 210 : 128,
                                    alignment: Alignment.topCenter,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (wide) ...[
                            const SizedBox(height: 8),
                            summaryActions,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (!wide) ...[const SizedBox(height: 12), summaryActions],
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _ArcTopClipper extends CustomClipper<Path> {
  const _ArcTopClipper();
  @override
  Path getClip(Size size) {
    const rise = 54.0, radius = 28.0;
    return Path()
      ..moveTo(0, rise)
      ..quadraticBezierTo(size.width / 2, -rise, size.width, rise)
      ..lineTo(size.width, size.height - radius)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - radius,
        size.height,
      )
      ..lineTo(radius, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - radius)
      ..close();
  }

  @override
  bool shouldReclip(_ArcTopClipper oldClipper) => false;
}
