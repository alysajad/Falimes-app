import 'package:flutter/material.dart';

/// The same bundled illustration is used for each service across the app.
class ServiceArtwork extends StatelessWidget {
  const ServiceArtwork({super.key, required this.id, this.cacheWidth = 720});
  final String id;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      'assets/illustrations/services/$id.png',
      fit: BoxFit.contain,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.medium,
    ),
  );
}
