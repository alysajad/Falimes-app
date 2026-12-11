import 'package:flutter/material.dart';

import '../theme/falimees_theme.dart';

/// A resident's real stay, balance and requests in a compact, swipeable overview.
class StayShowcase extends StatefulWidget {
  const StayShowcase({
    super.key,
    required this.propertyName,
    required this.roomLabel,
    required this.balance,
    required this.requestCount,
    required this.checkedIn,
    required this.onStay,
    required this.onPayments,
    required this.onRequests,
  });
  final String propertyName, roomLabel, balance;
  final int requestCount;
  final bool checkedIn;
  final VoidCallback onStay, onPayments, onRequests;
  @override
  State<StayShowcase> createState() => _StayShowcaseState();
}

class _StayShowcaseState extends State<StayShowcase> {
  final controller = PageController();
  int selected = 0;
  static const labels = ['My stay', 'Rent', 'Requests'];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void select(int value) {
    final next = (value + labels.length) % labels.length;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(next);
    } else {
      controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (selected) {
      0 => widget.propertyName,
      1 => widget.balance,
      _ => '${widget.requestCount} open requests',
    };
    final subtitle = switch (selected) {
      0 => widget.roomLabel,
      1 => 'Outstanding balance',
      _ => 'Support, leave and transfer updates',
    };
    final action = switch (selected) {
      0 => widget.checkedIn ? 'View my stay' : 'Request a bed',
      1 => 'View payments',
      _ => 'View services',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                child: Semantics(
                  selected: i == selected,
                  child: Transform.rotate(
                    angle: i == selected ? -.065 : 0,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: i == selected
                            ? Palette.ink
                            : Palette.muted,
                        backgroundColor: i == selected
                            ? Palette.accent
                            : Palette.soft,
                        minimumSize: const Size(64, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => select(i),
                      child: Text(labels[i]),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxWidth < 360 ? 224.0 : 272.0;
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 25),
                      child: ClipPath(
                        clipper: const _ShowcaseClipper(),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFFE4E4E7),
                                Color(0xFFF1F1F3),
                                Color(0xFFFAFAFB),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  PageView(
                    controller: controller,
                    onPageChanged: (value) => setState(() => selected = value),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 30),
                        child: FalimeesArt(height: height),
                      ),
                      const _OverviewSymbol(
                        icon: Icons.receipt_long_outlined,
                        label: 'Rent & payments',
                      ),
                      const _OverviewSymbol(
                        icon: Icons.forum_outlined,
                        label: 'Here to help',
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    bottom: 25,
                    child: IconButton(
                      tooltip: 'Previous overview',
                      onPressed: () => select(selected - 1),
                      icon: const Icon(Icons.arrow_back_rounded, size: 21),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 25,
                    child: IconButton(
                      tooltip: 'Next overview',
                      onPressed: () => select(selected + 1),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 21),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: Palette.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Palette.accent.withValues(alpha: .35)),
            boxShadow: [
              BoxShadow(
                color: Palette.ink.withValues(alpha: .035),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxWidth >= 300 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              final details = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                ],
              );
              final button = FilledButton(
                style: compact
                    ? FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        textStyle: const TextStyle(
                          fontFamily: 'DMSans',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
                onPressed: switch (selected) {
                  0 => widget.onStay,
                  1 => widget.onPayments,
                  _ => widget.onRequests,
                },
                child: Text(action),
              );
              return compact
                  ? Row(
                      children: [
                        Expanded(child: details),
                        const SizedBox(width: 12),
                        button,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [details, const SizedBox(height: 12), button],
                    );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < labels.length; i++)
              Semantics(
                label: '${labels[i]} overview',
                selected: i == selected,
                button: true,
                child: InkWell(
                  onTap: () => select(i),
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: i == selected ? 24 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          color: i == selected ? Palette.accent : Palette.line,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _OverviewSymbol extends StatelessWidget {
  const _OverviewSymbol({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Transform.rotate(
          angle: -.12,
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Palette.surface,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Palette.ink.withValues(alpha: .08),
                  blurRadius: 24,
                  offset: const Offset(10, 14),
                ),
              ],
            ),
            child: Icon(icon, size: 68, color: Palette.accentInk),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'BarlowCondensed',
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _ShowcaseClipper extends CustomClipper<Path> {
  const _ShowcaseClipper();
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * .46, 5)
    ..quadraticBezierTo(s.width * .5, 0, s.width * .54, 5)
    ..lineTo(s.width - 14, s.height * .22)
    ..quadraticBezierTo(s.width, s.height * .25, s.width, s.height * .31)
    ..lineTo(s.width, s.height * .69)
    ..quadraticBezierTo(s.width, s.height * .75, s.width - 14, s.height * .78)
    ..lineTo(s.width * .54, s.height - 5)
    ..quadraticBezierTo(s.width * .5, s.height, s.width * .46, s.height - 5)
    ..lineTo(14, s.height * .78)
    ..quadraticBezierTo(0, s.height * .75, 0, s.height * .69)
    ..lineTo(0, s.height * .31)
    ..quadraticBezierTo(0, s.height * .25, 14, s.height * .22)
    ..close();
  @override
  bool shouldReclip(_ShowcaseClipper oldClipper) => false;
}
