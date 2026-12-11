import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/falimees_theme.dart';

/// A small continuous float, isolated from the card's layout and tap targets.
class AnimatedPropertyArt extends StatefulWidget {
  const AnimatedPropertyArt({super.key, required this.height});
  final double height;
  @override
  State<AnimatedPropertyArt> createState() => _AnimatedPropertyArtState();
}

class _AnimatedPropertyArtState extends State<AnimatedPropertyArt>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController motion;
  bool reducedMotion = false, visible = true, foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    motion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reducedMotion = MediaQuery.disableAnimationsOf(context);
    visible = TickerMode.valuesOf(context).enabled;
    syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    syncMotion();
  }

  void syncMotion() {
    if (reducedMotion || !visible || !foreground) {
      motion.stop();
      motion.value = 0;
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: motion,
      child: FalimeesArt(height: widget.height, alignment: Alignment.topCenter),
      builder: (context, child) {
        final phase = motion.value * math.pi * 2;
        final lift = (1 - math.cos(phase)) * 2;
        return Transform.translate(
          key: const ValueKey('property-float'),
          offset: Offset(0, -lift),
          child: Transform.rotate(
            angle: math.sin(phase) * .012,
            child: Transform.scale(scale: 1 + lift * .002, child: child),
          ),
        );
      },
    ),
  );
}
