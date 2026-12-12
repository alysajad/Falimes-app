import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../theme/falimees_theme.dart';

class ServiceChoice {
  const ServiceChoice(this.id, this.title, this.icon, this.description);
  final String id, title, description;
  final IconData icon;
}

/// An edge-to-edge service gallery with synchronized artwork and copy.
class ServicesCarousel extends StatefulWidget {
  const ServicesCarousel({
    super.key,
    required this.items,
    required this.onOpen,
  });
  final List<ServiceChoice> items;
  final ValueChanged<String> onOpen;

  @override
  State<ServicesCarousel> createState() => _ServicesCarouselState();
}

class _ServicesCarouselState extends State<ServicesCarousel> {
  final pages = PageController();
  final thumbnails = ScrollController();
  final focus = FocusNode();
  int selected = 0;
  bool previewDragging = false;
  DateTime lastWheel = DateTime.fromMillisecondsSinceEpoch(0);
  bool get reduced => MediaQuery.disableAnimationsOf(context);
  Duration get duration =>
      reduced ? Duration.zero : const Duration(milliseconds: 420);

  void select(int index) {
    if (index < 0 || index >= widget.items.length || !pages.hasClients) return;
    if (index == selected) {
      centerPreview(index);
      return;
    }
    if (reduced) {
      pages.jumpToPage(index);
    } else {
      pages.animateToPage(
        index,
        duration: duration,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void changed(int index) {
    setState(() => selected = index);
    if (!previewDragging) centerPreview(index);
  }

  void centerPreview(int index) {
    if (!thumbnails.hasClients) return;
    final target = (index * 80.0).clamp(
      0.0,
      thumbnails.position.maxScrollExtent,
    );
    if (reduced) {
      thumbnails.jumpTo(target);
    } else {
      thumbnails.animateTo(
        target,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool previewScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
            notification.dragDetails != null ||
        notification is UserScrollNotification &&
            notification.direction != ScrollDirection.idle) {
      previewDragging = true;
    }
    if (notification is ScrollEndNotification && previewDragging) {
      previewDragging = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !thumbnails.hasClients) return;
        select(
          (thumbnails.offset / 80).round().clamp(0, widget.items.length - 1),
        );
      });
    }
    return false;
  }

  void scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    if (delta.abs() < 2) return;
    final next = selected + (delta > 0 ? 1 : -1);
    if (next < 0 || next >= widget.items.length) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final now = DateTime.now();
      if (now.difference(lastWheel).inMilliseconds < 450) return;
      lastWheel = now;
      select(next);
    });
  }

  @override
  void dispose() {
    pages.dispose();
    thumbnails.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const ValueKey('services-white-screen'),
    color: Colors.white,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final minimumHeight = 530.0 + math.max(0.0, textScale - 1) * 160;
        final height = math.max(
          constraints.hasBoundedHeight ? constraints.maxHeight : 620.0,
          minimumHeight,
        );
        return SingleChildScrollView(
          child: SizedBox(
            height: height,
            child: Column(
              children: [
                Expanded(
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                          select(selected - 1),
                      const SingleActivator(
                        LogicalKeyboardKey.arrowRight,
                      ): () =>
                          select(selected + 1),
                    },
                    child: Focus(
                      focusNode: focus,
                      child: Listener(
                        onPointerDown: (_) => focus.requestFocus(),
                        onPointerSignal: scroll,
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: {
                              PointerDeviceKind.touch,
                              PointerDeviceKind.mouse,
                              PointerDeviceKind.stylus,
                              PointerDeviceKind.trackpad,
                            },
                          ),
                          child: PageView.builder(
                            key: const ValueKey('service-stage'),
                            controller: pages,
                            onPageChanged: changed,
                            itemCount: widget.items.length,
                            itemBuilder: (context, index) {
                              final item = widget.items[index];
                              return AnimatedBuilder(
                                animation: pages,
                                builder: (context, child) {
                                  final page =
                                      pages.hasClients &&
                                          pages.position.hasContentDimensions
                                      ? pages.page ?? selected.toDouble()
                                      : selected.toDouble();
                                  final distance = (page - index).abs().clamp(
                                    0.0,
                                    1.0,
                                  );
                                  return Opacity(
                                    opacity: reduced ? 1 : 1 - distance * .65,
                                    child: child,
                                  );
                                },
                                child: LayoutBuilder(
                                  builder: (context, pageConstraints) =>
                                      SingleChildScrollView(
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            minHeight:
                                                pageConstraints.maxHeight,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              28,
                                              8,
                                              28,
                                              20,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                SizedBox(
                                                  height:
                                                      (pageConstraints
                                                                  .maxHeight -
                                                              140)
                                                          .clamp(140.0, 360.0),
                                                  child: Center(
                                                    child: ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                            maxWidth: 360,
                                                          ),
                                                      child: _ServiceArtwork(
                                                        id: item.id,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  item.title,
                                                  textAlign: TextAlign.center,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .headlineSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: const Color(
                                                          0xFF202820,
                                                        ),
                                                      ),
                                                ),
                                                const SizedBox(height: 8),
                                                ConstrainedBox(
                                                  constraints:
                                                      const BoxConstraints(
                                                        maxWidth: 340,
                                                      ),
                                                  child: Text(
                                                    item.description,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: Palette.muted,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: LayoutBuilder(
                      builder: (context, bounds) => SizedBox(
                        height: 116,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: previewScroll,
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context).copyWith(
                              dragDevices: {
                                PointerDeviceKind.touch,
                                PointerDeviceKind.mouse,
                                PointerDeviceKind.stylus,
                                PointerDeviceKind.trackpad,
                              },
                            ),
                            child: ListView.builder(
                              key: const ValueKey('service-previews'),
                              controller: thumbnails,
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.symmetric(
                                horizontal: math.max(
                                  0,
                                  (bounds.maxWidth - 80) / 2,
                                ),
                              ),
                              itemCount: widget.items.length,
                              itemExtent: 80,
                              itemBuilder: (context, index) {
                                final choice = widget.items[index];
                                final active = selected == index;
                                return AnimatedBuilder(
                                  animation: thumbnails,
                                  builder: (context, child) {
                                    final distance =
                                        ((index * 80 -
                                                    (thumbnails.hasClients
                                                        ? thumbnails.offset
                                                        : 0)) /
                                                80)
                                            .abs()
                                            .clamp(0.0, 2.5);
                                    final drop = 6 * distance * distance;
                                    return Transform.translate(
                                      key: ValueKey('service-arc-${choice.id}'),
                                      offset: Offset(0, drop),
                                      child: child,
                                    );
                                  },
                                  child: Semantics(
                                    button: true,
                                    selected: active,
                                    label: 'Select ${choice.title}',
                                    onTap: () => select(index),
                                    child: ExcludeSemantics(
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => select(index),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                            child: Column(
                                              children: [
                                                AnimatedOpacity(
                                                  opacity: active ? 1 : .60,
                                                  duration: duration,
                                                  child: SizedBox(
                                                    height: 48,
                                                    width: 56,
                                                    child: _ServiceArtwork(
                                                      id: choice.id,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  _shortTitle(choice),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: active
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                    color: active
                                                        ? const Color(
                                                            0xFF202820,
                                                          )
                                                        : Palette.muted,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                AnimatedContainer(
                                                  duration: duration,
                                                  height: 2,
                                                  width: active ? 18 : 0,
                                                  decoration: BoxDecoration(
                                                    color: Palette.forest,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          2,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  label:
                      '${widget.items[selected].title}, service ${selected + 1} of ${widget.items.length}',
                  child: ExcludeSemantics(
                    child: Text(
                      'Swipe to explore · ${selected + 1} / ${widget.items.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 10, 28, 12),
                  child: OutlinedButton(
                    onPressed: () => widget.onOpen(widget.items[selected].id),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Palette.forest,
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      side: const BorderSide(color: Palette.line),
                      shape: const StadiumBorder(),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Open ${_shortTitle(widget.items[selected]).toLowerCase()}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_outward_rounded, size: 15),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  String _shortTitle(ServiceChoice item) => switch (item.id) {
    'ticket' => 'Support',
    'leave' => 'Leave',
    'rating' => 'Cleanliness',
    'guest' => 'Guests',
    'content' => 'Rules',
    'fingerprint' => 'Fingerprint',
    'transfer' => 'Transfers',
    _ => item.title,
  };
}

class _ServiceArtwork extends StatelessWidget {
  const _ServiceArtwork({required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      'assets/illustrations/services/$id.png',
      fit: BoxFit.contain,
      cacheWidth: 720,
      filterQuality: FilterQuality.medium,
    ),
  );
}
