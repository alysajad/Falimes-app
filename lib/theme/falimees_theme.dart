import 'dart:math' as math;

import 'package:flutter/material.dart';

abstract final class Palette {
  static const paper = Color(0xFFF4EEDD), card = Color(0xFFFBF7EE);
  static const ink = Color(0xFF1E211C), pink = Color(0xFFEC4D89);
  static const forest = Color(0xFF356447), blush = Color(0xFFEBC8CC);
  static const darkPink = Color(0xFFAA2458), muted = Color(0xFF606357);
  static const line = Color(0xFFD8CEBC), error = Color(0xFFA52D36);
}

ThemeData falimeesTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'DMSans',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.forest,
      surface: Palette.paper,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: Palette.paper,
    textTheme: base.textTheme
        .apply(bodyColor: Palette.ink, displayColor: Palette.ink)
        .copyWith(
          headlineLarge: const TextStyle(
            fontFamily: 'BarlowCondensed',
            fontWeight: FontWeight.w800,
            fontSize: 44,
            height: 1.0,
            color: Palette.ink,
          ),
          headlineMedium: const TextStyle(
            fontFamily: 'BarlowCondensed',
            fontWeight: FontWeight.w800,
            fontSize: 32,
            color: Palette.ink,
          ),
          titleLarge: const TextStyle(
            fontFamily: 'BarlowCondensed',
            fontWeight: FontWeight.w800,
            fontSize: 25,
            color: Palette.ink,
          ),
          bodyLarge: const TextStyle(
            fontFamily: 'DMSans',
            fontSize: 16,
            height: 1.5,
            color: Palette.ink,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'DMSans',
            fontSize: 14,
            height: 1.45,
            color: Palette.ink,
          ),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.paper,
      foregroundColor: Palette.ink,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: Palette.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Palette.muted),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Palette.forest, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.pink,
        foregroundColor: Palette.ink,
        minimumSize: const Size(48, 50),
        textStyle: const TextStyle(
          fontFamily: 'DMSans',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.forest,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: Palette.forest),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.darkPink,
        minimumSize: const Size(48, 48),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Palette.paper,
      indicatorColor: Palette.blush,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'DMSans',
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? Palette.darkPink
              : Palette.ink,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Palette.ink,
      contentTextStyle: TextStyle(color: Palette.card),
    ),
  );
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 50});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Falimees',
    excludeSemantics: true,
    child: Text(
      'falimees',
      maxLines: 1,
      style: TextStyle(
        fontFamily: 'Fraunces',
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w900,
        fontSize: size,
        height: 1.1,
        color: Palette.pink,
        letterSpacing: -2,
        shadows: const [Shadow(color: Palette.forest, offset: Offset(2, 3))],
      ),
    ),
  );
}

class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.color = Palette.card,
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
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Palette.line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D1E211C),
          offset: Offset(0, 3),
          blurRadius: 0,
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = Palette.forest});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 2,
      color: color,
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bad
            ? const Color(0xFFFAE6E4)
            : good
            ? const Color(0xFFE7EFE5)
            : const Color(0xFFF7EAC8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: bad
              ? Palette.error
              : good
              ? Palette.forest
              : const Color(0xFF785014),
        ),
      ),
    );
  }
}

/// Original vector illustration: a small courtyard hostel, plants and sunshine.
/// No reference-image pixels or runtime asset requests are used.
class HostelDrawing extends StatelessWidget {
  const HostelDrawing({super.key, this.height = 160});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _HostelPainter()),
    ),
  );
}

class _HostelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 380, size.height / 170);
    final pen = Paint()
      ..color = Palette.forest
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final fill = Paint()..color = Palette.card;
    canvas.drawCircle(const Offset(306, 36), 23, Paint()..color = Palette.pink);
    final building = Path()
      ..moveTo(90, 155)
      ..lineTo(90, 59)
      ..lineTo(172, 24)
      ..lineTo(254, 59)
      ..lineTo(254, 155)
      ..close();
    canvas.drawPath(building, fill);
    canvas.drawPath(building, pen);
    canvas.drawLine(const Offset(82, 61), const Offset(172, 21), pen);
    canvas.drawLine(const Offset(172, 21), const Offset(263, 61), pen);
    canvas.drawRect(const Rect.fromLTWH(109, 65, 126, 89), pen);
    for (var floor = 0; floor < 2; floor++) {
      for (var col = 0; col < 4; col++) {
        final x = 116.0 + col * 29, y = 73.0 + floor * 38;
        canvas.drawRect(
          Rect.fromLTWH(x, y, 17, 24),
          Paint()
            ..color = col == 2 && floor == 1
                ? Palette.blush
                : const Color(0xFFDCE4D6),
        );
        canvas.drawRect(Rect.fromLTWH(x, y, 17, 24), pen);
        canvas.drawLine(Offset(x + 8, y), Offset(x + 8, y + 24), pen);
        canvas.drawLine(Offset(x, y + 12), Offset(x + 17, y + 12), pen);
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(163, 116, 24, 39),
        const Radius.circular(12),
      ),
      Paint()..color = Palette.forest,
    );
    for (var i = 0; i < 8; i++) {
      canvas.drawLine(
        Offset(94 + i * 10, 56 - i * 4.1),
        Offset(94 + i * 10, 149),
        pen..color = Palette.forest.withValues(alpha: .18),
      );
    }
    pen.color = Palette.forest;
    canvas.drawLine(const Offset(35, 156), const Offset(350, 156), pen);
    for (final x in [51.0, 68.0, 281.0, 307.0, 326.0]) {
      final h = 25 + (x % 4) * 9;
      canvas.drawLine(Offset(x, 155), Offset(x - 4, 155 - h), pen);
      for (var j = 0; j < 3; j++) {
        final y = 147 - j * 9.0;
        final path = Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x - 20, y - 18, x - 15, y - 21)
          ..quadraticBezierTo(x, y - 20, x, y)
          ..moveTo(x, y - 4)
          ..quadraticBezierTo(x + 20, y - 23, x + 13, y - 24)
          ..quadraticBezierTo(x, y - 18, x, y - 4);
        canvas.drawPath(
          path,
          Paint()..color = Palette.forest.withValues(alpha: .18),
        );
        canvas.drawPath(path, pen);
      }
    }
    final random = math.Random(9);
    for (var i = 0; i < 80; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble() * 380, random.nextDouble() * 170),
        .4,
        Paint()..color = Palette.forest.withValues(alpha: .14),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
