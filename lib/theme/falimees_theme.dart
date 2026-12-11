import 'package:flutter/material.dart';

abstract final class Palette {
  static const background = Color(0xFFEDF7E9), surface = Color(0xFFFCFFF9);
  static const ink = Color(0xFF18351A), forest = Color(0xFF193B18);
  static const green = Color(0xFF68C332), deepGreen = Color(0xFF307516);
  static const limeTint = Color(0xFFDDF0BA), mint = Color(0xFFE4F3E6);
  static const lavender = Color(0xFFE9E0FA), peach = Color(0xFFFFE8C7);
  static const blue = Color(0xFFE0EDFF), muted = Color(0xFF637260);
  static const line = Color(0xFFDAE6D4), error = Color(0xFFAD3442);
}

ThemeData falimeesTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.deepGreen,
      surface: Palette.surface,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: Palette.background,
    textTheme: base.textTheme
        .apply(bodyColor: Palette.ink, displayColor: Palette.ink)
        .copyWith(
          headlineLarge: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w800,
            fontSize: 32,
            height: 1.12,
            color: Palette.ink,
          ),
          headlineMedium: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w800,
            fontSize: 26,
            height: 1.18,
            color: Palette.ink,
          ),
          titleLarge: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w800,
            fontSize: 20,
            height: 1.2,
            color: Palette.ink,
          ),
          bodyLarge: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w500,
            fontSize: 16,
            height: 1.45,
            color: Palette.ink,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w500,
            fontSize: 14,
            height: 1.45,
            color: Palette.ink,
          ),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Palette.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: Palette.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Palette.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Palette.deepGreen, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: Palette.green,
            foregroundColor: Palette.forest,
            disabledBackgroundColor: Palette.line,
            disabledForegroundColor: Palette.muted,
            minimumSize: const Size(48, 50),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            textStyle: const TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            shadowColor: Palette.deepGreen.withValues(alpha: .3),
          ).copyWith(
            elevation: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.pressed) ||
                      states.contains(WidgetState.disabled)
                  ? 0
                  : 3,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.forest,
        backgroundColor: Palette.surface.withValues(alpha: .7),
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: Palette.line),
        textStyle: const TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.deepGreen,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: Palette.forest,
        backgroundColor: Palette.surface.withValues(alpha: .72),
        padding: const EdgeInsets.all(12),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: Palette.surface,
      indicatorColor: Palette.limeTint,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Nunito',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? Palette.forest
              : Palette.muted,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Palette.forest
              : Palette.surface.withValues(alpha: .8),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Palette.surface
              : Palette.forest,
        ),
        side: const WidgetStatePropertyAll(BorderSide(color: Palette.line)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Palette.surface,
      selectedColor: Palette.limeTint,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(
        fontFamily: 'Nunito',
        fontWeight: FontWeight.w700,
        color: Palette.ink,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Palette.forest,
      contentTextStyle: const TextStyle(
        color: Palette.surface,
        fontFamily: 'Nunito',
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

class FreshBackdrop extends StatelessWidget {
  const FreshBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFDDEFAD), Color(0xFFEAF5DF), Palette.background],
        stops: [0, .42, 1],
      ),
    ),
    child: child,
  );
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 34});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Falimees',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Palette.green,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.home_rounded,
              color: Palette.forest,
              size: size * .65,
            ),
          ),
          const SizedBox(width: 9),
          Text(
            'falimees',
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w900,
              fontSize: size,
              height: 1.1,
              color: Palette.forest,
              letterSpacing: -1.2,
            ),
          ),
        ],
      ),
    ),
  );
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.color = Palette.surface,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(
        color: color == Palette.forest
            ? Palette.forest
            : Colors.white.withValues(alpha: .65),
      ),
      boxShadow: [
        BoxShadow(
          color: Palette.forest.withValues(alpha: .035),
          offset: const Offset(0, 5),
          blurRadius: 18,
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = Palette.muted});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: color,
    ),
  );
}

class FeatureIcon extends StatelessWidget {
  const FeatureIcon(
    this.icon, {
    super.key,
    this.tint = Palette.limeTint,
    this.color = Palette.deepGreen,
    this.size = 52,
  });
  final IconData icon;
  final Color tint, color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(Colors.white, tint, .45)!, tint],
      ),
      borderRadius: BorderRadius.circular(size * .3),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: .12),
          offset: const Offset(0, 3),
          blurRadius: 0,
        ),
      ],
    ),
    child: Icon(icon, color: color, size: size * .52),
  );
}

class FalimeesArt extends StatelessWidget {
  const FalimeesArt({
    super.key,
    this.mascot = false,
    this.height = 160,
    this.width,
    this.alignment = Alignment.center,
  });
  final bool mascot;
  final double height;
  final double? width;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      'assets/illustrations/${mascot ? 'house-buddy' : 'green-hostel'}.png',
      height: height,
      width: width,
      fit: BoxFit.contain,
      alignment: alignment,
      cacheWidth: mascot ? 384 : 768,
      filterQuality: FilterQuality.medium,
    ),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final good = [
      'verified',
      'active',
      'approved',
      'completed',
      'registered',
      'published',
      'available',
      'paid',
      'returned',
      'checked_in',
    ].contains(status);
    final bad = [
      'rejected',
      'failed',
      'suspended',
      'overdue',
      'reversed',
    ].contains(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bad
            ? const Color(0xFFFFE7E8)
            : good
            ? Palette.mint
            : Palette.peach,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: bad
              ? Palette.error
              : good
              ? Palette.deepGreen
              : const Color(0xFF79530A),
        ),
      ),
    );
  }
}
