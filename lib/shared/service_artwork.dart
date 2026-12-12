import 'package:flutter/material.dart';

/// The same bundled illustration is used for each service across the app.
class ServiceArtwork extends StatelessWidget {
  const ServiceArtwork({
    super.key,
    required this.id,
    this.cacheWidth = 720,
    this.enhanceContrast = false,
  });
  final String id;
  final int cacheWidth;
  final bool enhanceContrast;

  @override
  Widget build(BuildContext context) {
    final artwork = Image.asset(
      'assets/illustrations/services/$id.png',
      fit: BoxFit.contain,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.medium,
    );
    return ExcludeSemantics(
      child: enhanceContrast
          ? ColorFiltered(
              // Strengthen midtones at thumbnail size; preserve transparency.
              colorFilter: const ColorFilter.matrix([
                1.12,
                0,
                0,
                0,
                -27,
                0,
                1.12,
                0,
                0,
                -27,
                0,
                0,
                1.12,
                0,
                -27,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: artwork,
            )
          : artwork,
    );
  }
}
