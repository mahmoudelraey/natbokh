import 'package:flutter/material.dart';

import '../app/theme.dart';

/// The grey box with a moving shine that apps show while a photo loads.
/// Fills the space it is given; follows the light or dark theme.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({super.key, this.borderRadius});

  final BorderRadius? borderRadius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _shine =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = p.surface2;
    final light = Color.lerp(p.surface2, p.text, 0.08)!;
    // Shine moves the way the text reads (right to left in Arabic).
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: AnimatedBuilder(
        animation: _shine,
        builder: (context, _) {
          final t = rtl ? 1 - _shine.value : _shine.value;
          final x = -1.5 + 3 * t; // from off one side to off the other
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(x - 1, -0.3),
                end: Alignment(x + 1, 0.3),
                colors: [base, light, base],
                stops: const [0.25, 0.5, 0.75],
              ),
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}
