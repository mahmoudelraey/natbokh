import 'package:flutter/material.dart';

import '../models/dish.dart';
import 'app_image.dart';
import 'plate_illustration.dart';

/// The dish's top-down photo, or the drawn plate when there is no photo yet.
class DishCardImage extends StatelessWidget {
  const DishCardImage({super.key, required this.dish, required this.size});

  final Dish dish;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = PlateIllustration(
      size: size,
      baseColor: dish.baseColor,
      toppingColor: dish.toppingColor,
    );
    final path = dish.cardImage;
    if (path == null) return fallback;

    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: AppImage(
        path: path,
        width: size,
        height: size,
        fit: BoxFit.contain,
        fallback: fallback,
      ),
    );
  }
}
