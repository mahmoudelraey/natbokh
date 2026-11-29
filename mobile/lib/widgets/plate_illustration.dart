import 'package:flutter/material.dart';

/// Simple flat plate drawing used until real food photos are added.
class PlateIllustration extends StatelessWidget {
  const PlateIllustration({
    super.key,
    required this.size,
    required this.baseColor,
    required this.toppingColor,
  });

  final double size;
  final Color baseColor;
  final Color toppingColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PlatePainter(baseColor, toppingColor),
    );
  }
}

class _PlatePainter extends CustomPainter {
  _PlatePainter(this.base, this.topping);

  final Color base;
  final Color topping;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    Offset o(double x, double y) => Offset(x * s, y * s);
    final paint = Paint()..isAntiAlias = true;

    canvas.drawCircle(o(60, 62), 56 * s, paint..color = const Color(0x1F000000));
    canvas.drawCircle(o(60, 58), 56 * s, paint..color = Colors.white);
    canvas.drawCircle(o(60, 58), 46 * s, paint..color = const Color(0xFFF1F0EA));
    canvas.drawCircle(o(60, 58), 40 * s, paint..color = base);

    canvas.drawOval(
      Rect.fromCenter(center: o(50, 50), width: 30 * s, height: 20 * s),
      paint..color = topping,
    );
    canvas.drawOval(
      Rect.fromCenter(center: o(72, 64), width: 26 * s, height: 18 * s),
      paint..color = Color.lerp(topping, Colors.black, 0.12)!,
    );

    paint.color = const Color(0xFF4E9A3A);
    canvas.drawCircle(o(44, 70), 3.5 * s, paint);
    canvas.drawCircle(o(76, 44), 3 * s, paint);
    paint.color = const Color(0xFFE04B2A);
    canvas.drawCircle(o(62, 78), 2.5 * s, paint);
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.base != base || old.topping != topping;
}
