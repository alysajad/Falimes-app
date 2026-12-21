import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/falimees_theme.dart';

/// Keep system navigation space outside the floating surface.
class ResidentNavigation extends StatelessWidget {
  const ResidentNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.manager = false,
    this.admin = false,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool manager, admin;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: DecoratedBox(
            key: const ValueKey('resident-nav-surface'),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Palette.forest.withValues(alpha: .10),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: NavigationBar(
                height: 68,
                elevation: 0,
                backgroundColor: Colors.white,
                animationDuration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                indicatorShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                selectedIndex: selectedIndex,
                onDestinationSelected: onSelected,
                destinations: [
                  for (final item
                      in admin
                          ? const [
                              (
                                'Overview',
                                CupertinoIcons.house,
                                CupertinoIcons.house_fill,
                              ),
                              (
                                'Finance',
                                CupertinoIcons.creditcard,
                                CupertinoIcons.creditcard_fill,
                              ),
                              (
                                'People',
                                CupertinoIcons.person_2,
                                CupertinoIcons.person_2_fill,
                              ),
                              (
                                'More',
                                CupertinoIcons.ellipsis_circle,
                                CupertinoIcons.ellipsis_circle_fill,
                              ),
                            ]
                          : manager
                          ? const [
                              (
                                'Today',
                                CupertinoIcons.house,
                                CupertinoIcons.house_fill,
                              ),
                              (
                                'Residents',
                                CupertinoIcons.person_2,
                                CupertinoIcons.person_2_fill,
                              ),
                              (
                                'Tasks',
                                CupertinoIcons.square_grid_2x2,
                                CupertinoIcons.square_grid_2x2_fill,
                              ),
                              (
                                'More',
                                CupertinoIcons.ellipsis_circle,
                                CupertinoIcons.ellipsis_circle_fill,
                              ),
                            ]
                          : const [
                              (
                                'Home',
                                CupertinoIcons.house,
                                CupertinoIcons.house_fill,
                              ),
                              (
                                'Payments',
                                CupertinoIcons.creditcard,
                                CupertinoIcons.creditcard_fill,
                              ),
                              (
                                'Services',
                                CupertinoIcons.square_grid_2x2,
                                CupertinoIcons.square_grid_2x2_fill,
                              ),
                              (
                                'Me',
                                CupertinoIcons.person_crop_circle,
                                CupertinoIcons.person_crop_circle_fill,
                              ),
                            ])
                    NavigationDestination(
                      icon: Icon(item.$2, size: 23, color: Palette.muted),
                      selectedIcon: Icon(
                        item.$3,
                        size: 23,
                        color: Palette.forest,
                      ),
                      label: item.$1,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
