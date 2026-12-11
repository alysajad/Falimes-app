import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/falimees_theme.dart';

class ServiceChoice {
  const ServiceChoice(this.id, this.title, this.icon, this.description);
  final String id, title, description;
  final IconData icon;
}

/// A focused service picker: swipe the stage or choose a smaller preview.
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
  final pages = PageController(viewportFraction: .82);
  final thumbnails = ScrollController();
  final focus = FocusNode();
  int selected = 0;
  DateTime lastWheel = DateTime.fromMillisecondsSinceEpoch(0);
  bool get reduced => MediaQuery.disableAnimationsOf(context);
  Duration get duration =>
      reduced ? Duration.zero : const Duration(milliseconds: 320);

  void select(int index) {
    if (index < 0 || index >= widget.items.length || !pages.hasClients) return;
    if (reduced) {
      pages.jumpToPage(index);
    } else {
      pages.animateToPage(
        index,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void changed(int index) {
    setState(() => selected = index);
    if (thumbnails.hasClients) {
      final target =
          (index * 84 - (thumbnails.position.viewportDimension - 84) / 2).clamp(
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
      if (now.difference(lastWheel).inMilliseconds < 340) return;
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
  Widget build(BuildContext context) {
    final item = widget.items[selected];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .82),
            borderRadius: BorderRadius.circular(36),
            boxShadow: [
              BoxShadow(
                color: Palette.forest.withValues(alpha: .06),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous service',
                        onPressed: selected == 0
                            ? null
                            : () => select(selected - 1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          'Explore services',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next service',
                        onPressed: selected == widget.items.length - 1
                            ? null
                            : () => select(selected + 1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final height = (constraints.maxWidth * .60).clamp(
                      160.0,
                      220.0,
                    );
                    return CallbackShortcuts(
                      bindings: {
                        const SingleActivator(
                          LogicalKeyboardKey.arrowLeft,
                        ): () =>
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
                          child: SizedBox(
                            height: height,
                            child: ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context)
                                  .copyWith(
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
                                itemCount: widget.items.length,
                                onPageChanged: changed,
                                itemBuilder: (context, index) =>
                                    AnimatedBuilder(
                                      animation: pages,
                                      builder: (context, _) {
                                        final page =
                                            pages.hasClients &&
                                                pages
                                                    .position
                                                    .hasContentDimensions
                                            ? pages.page ?? selected.toDouble()
                                            : selected.toDouble();
                                        final distance = (page - index)
                                            .abs()
                                            .clamp(0.0, 1.0);
                                        return Transform.scale(
                                          scale: 1 - distance * .22,
                                          child: Opacity(
                                            opacity: 1 - distance * .65,
                                            child: ExcludeSemantics(
                                              child: _ServiceMedallion(
                                                icon: widget.items[index].icon,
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
                    );
                  },
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      children: [
                        Text(
                          item.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 88,
                  child: ListView.builder(
                    key: const ValueKey('service-previews'),
                    controller: thumbnails,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: widget.items.length,
                    itemExtent: 84,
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
                            type: MaterialType.transparency,
                            child: InkWell(
                              onTap: () => select(index),
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                child: Column(
                                  children: [
                                    AnimatedContainer(
                                      duration: duration,
                                      width: 56,
                                      height: 56,
                                      decoration: BoxDecoration(
                                        color: active
                                            ? Palette.limeTint
                                            : Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: active
                                              ? Palette.deepGreen
                                              : Palette.line,
                                          width: active ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Icon(
                                        choice.icon,
                                        size: 25,
                                        color: active
                                            ? Palette.forest
                                            : Palette.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _shortTitle(choice),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: active
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: active
                                            ? Palette.forest
                                            : Palette.muted,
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.swipe_rounded,
                        size: 14,
                        color: Palette.muted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Swipe to explore · ${selected + 1} / ${widget.items.length}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Palette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => widget.onOpen(item.id),
                      style: FilledButton.styleFrom(
                        backgroundColor: Palette.forest,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'Open ${_shortTitle(item).toLowerCase()}',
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
              ],
            ),
          ),
        ),
      ),
    );
  }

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

class _ServiceMedallion extends StatelessWidget {
  const _ServiceMedallion({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Palette.mint],
            ),
            border: Border.all(color: Colors.white, width: 5),
            boxShadow: [
              BoxShadow(
                color: Palette.forest.withValues(alpha: .14),
                blurRadius: 18,
                offset: const Offset(6, 12),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Palette.limeTint, Color(0xFFB8DC90)],
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: Icon(
                    icon,
                    size: constraints.maxWidth * .56,
                    color: Palette.forest,
                    shadows: [
                      Shadow(
                        color: Colors.white.withValues(alpha: .85),
                        offset: const Offset(-1, -2),
                      ),
                      Shadow(
                        color: Palette.deepGreen.withValues(alpha: .18),
                        offset: const Offset(2, 5),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
