import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/falimees_theme.dart';

/// The existing mascot, animated as body and waving-arm render layers.
class GreetingMascot extends StatefulWidget {
  const GreetingMascot({super.key});
  @override
  State<GreetingMascot> createState() => _GreetingMascotState();
}

class _GreetingMascotState extends State<GreetingMascot>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController motion;
  Timer? nextGreeting;
  bool reducedMotion = false, visible = true, foreground = true;
  bool get canAnimate => !reducedMotion && visible && foreground;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    motion =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2200),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && canAnimate) {
            nextGreeting?.cancel();
            nextGreeting = Timer(const Duration(seconds: 6), greet);
          }
        });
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
    if (!canAnimate) {
      nextGreeting?.cancel();
      nextGreeting = null;
      motion.stop();
      motion.value = 0;
    } else if (!motion.isAnimating && nextGreeting == null) {
      greet();
    }
  }

  void greet() {
    nextGreeting?.cancel();
    nextGreeting = null;
    if (mounted && canAnimate) motion.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    nextGreeting?.cancel();
    motion.dispose();
    super.dispose();
  }

  double hop(double t, double start, double end, double height) =>
      t <= start || t >= end
      ? 0
      : math.sin(math.pi * (t - start) / (end - start)) * height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: reducedMotion ? 'Falimees mascot' : 'Say hi',
    button: !reducedMotion,
    image: reducedMotion,
    child: InkResponse(
      onTap: reducedMotion ? null : greet,
      radius: 42,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      splashColor: Colors.transparent,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            width: 84,
            height: 84,
            child: AnimatedBuilder(
              animation: motion,
              builder: (context, _) {
                final t = motion.value;
                final jump = hop(t, .12, .44, 10) + hop(t, .5, .76, 6);
                final wave = t > .08 && t < .88
                    ? math.sin((t - .08) / .8 * math.pi * 6) *
                          math.sin((t - .08) / .8 * math.pi) *
                          .36
                    : 0.0;
                final hello = t > .08 && t < .86
                    ? math.sin((t - .08) / .78 * math.pi).clamp(0.0, 1.0)
                    : 0.0;
                const art = Image(
                  image: ResizeImage(
                    AssetImage('assets/illustrations/house-buddy.png'),
                    width: 384,
                  ),
                  width: 72,
                  height: 72,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                );
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      bottom: 3,
                      left: 27,
                      child: Transform.scale(
                        scaleX: 1 - jump * .025,
                        child: Container(
                          width: 30,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Palette.forest.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Transform.translate(
                        key: const ValueKey('mascot-hop'),
                        offset: Offset(0, -jump),
                        child: Transform.rotate(
                          angle:
                              math.sin(t * math.pi * 2) *
                              math.sin(t * math.pi) *
                              .035,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ClipPath(
                                clipper: const _MascotLayer(arm: false),
                                child: art,
                              ),
                              Transform.rotate(
                                key: const ValueKey('mascot-wave'),
                                angle: wave,
                                alignment: const Alignment(.5, .26),
                                child: ClipPath(
                                  clipper: const _MascotLayer(arm: true),
                                  child: art,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -4,
                      top: 2,
                      child: Opacity(
                        opacity: hello,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Hi!',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Palette.deepGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

/// Both layers use the unmodified image; only the raised arm rotates at its shoulder.
class _MascotLayer extends CustomClipper<Path> {
  const _MascotLayer({required this.arm});
  final bool arm;
  @override
  Path getClip(Size s) {
    final hand = Path()
      ..moveTo(s.width * .746, s.height * .591)
      ..lineTo(s.width * .777, s.height * .566)
      ..quadraticBezierTo(
        s.width * .772,
        s.height * .493,
        s.width * .815,
        s.height * .477,
      )
      ..lineTo(s.width * .855, s.height * .45)
      ..lineTo(s.width, s.height * .45)
      ..lineTo(s.width, s.height * .72)
      ..lineTo(s.width * .746, s.height * .72)
      ..close();
    return arm
        ? hand
        : Path.combine(
            PathOperation.difference,
            Path()..addRect(Offset.zero & s),
            hand,
          );
  }

  @override
  bool shouldReclip(_MascotLayer oldClipper) => oldClipper.arm != arm;
}
