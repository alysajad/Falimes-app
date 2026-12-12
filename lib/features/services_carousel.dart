import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  DateTime lastWheel = DateTime.fromMillisecondsSinceEpoch(0);
  bool get reduced => MediaQuery.disableAnimationsOf(context);
  Duration get duration =>
      reduced ? Duration.zero : const Duration(milliseconds: 420);

  void select(int index) {
    if (index < 0 || index >= widget.items.length || !pages.hasClients) return;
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
    if (thumbnails.hasClients) {
      final target =
          (index * 80 - (thumbnails.position.viewportDimension - 80) / 2).clamp(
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Row(
                    children: [
                      _arrow(
                        'Previous service',
                        Icons.chevron_left_rounded,
                        selected > 0 ? () => select(selected - 1) : null,
                      ),
                      Expanded(
                        child: Text(
                          'Everyday living',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: const Color(0xFF202820),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      _arrow(
                        'Next service',
                        Icons.chevron_right_rounded,
                        selected < widget.items.length - 1
                            ? () => select(selected + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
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
                    child: SizedBox(
                      height: 88,
                      child: ListView.builder(
                        key: const ValueKey('service-previews'),
                        controller: thumbnails,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: widget.items.length,
                        itemExtent: 80,
                        itemBuilder: (context, index) {
                          final choice = widget.items[index];
                          final active = selected == index;
                          return Semantics(
                            button: true,
                            selected: active,
                            label: 'Select ${choice.title}',
                            onTap: () => select(index),
                            child: ExcludeSemantics(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => select(index),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Column(
                                      children: [
                                        AnimatedOpacity(
                                          opacity: active ? 1 : .58,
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
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: active
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                            color: active
                                                ? const Color(0xFF202820)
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
                                            borderRadius: BorderRadius.circular(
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
                          );
                        },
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
                  padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () =>
                            widget.onOpen(widget.items[selected].id),
                        style: FilledButton.styleFrom(
                          backgroundColor: Palette.forest,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                'Open ${_shortTitle(widget.items[selected]).toLowerCase()}',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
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

  Widget _arrow(String label, IconData icon, VoidCallback? onPressed) =>
      Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: IconButton(
          onPressed: onPressed,
          style: IconButton.styleFrom(backgroundColor: Colors.transparent),
          icon: Icon(icon, semanticLabel: label),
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
