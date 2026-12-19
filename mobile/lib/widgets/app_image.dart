import 'package:flutter/material.dart';

import '../services/api_client.dart';
import 'shimmer.dart';

/// A picture from any of the places the app gets them:
/// - "assets/…": bundled in the app,
/// - "/api/v1/images/…": a real photo uploaded from the admin (kept on the server),
/// - "http…": a full address.
/// Null for an empty or unknown value.
ImageProvider? appImageProvider(String? path) {
  if (path == null || path.isEmpty) return null;
  if (path.startsWith('assets/')) return AssetImage(path);
  if (path.startsWith('http://') || path.startsWith('https://')) return NetworkImage(path);
  if (path.startsWith('/')) return NetworkImage('$kApiBaseUrl$path');
  return null;
}

/// Shows [path] (see [appImageProvider]). While a photo downloads: a shimmer (the grey
/// moving shine other apps show), then the photo fades in. [fallback] only when there is no
/// photo, or it can't be loaded (offline).
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.path,
    required this.fallback,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
  });

  final String? path;
  final Widget fallback;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  /// Corners of the shimmer, when the photo sits in a rounded box.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final provider = appImageProvider(path);
    if (provider == null) return fallback;
    return Image(
      image: provider,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      gaplessPlayback: true,
      // A shimmer until the photo is ready, then it fades in.
      frameBuilder: (context, child, frame, sync) {
        if (sync) return child;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            if (frame == null)
              Positioned.fill(child: ShimmerBox(borderRadius: borderRadius)),
            AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 250),
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
