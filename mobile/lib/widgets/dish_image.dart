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
        borderRadius: BorderRadius.circular(size),
      ),
    );
  }
}

/// The dish as a photo that fills its box: the wide photo, else the card
/// photo on the dish color, else the drawn plate on that color.
class DishPhoto extends StatelessWidget {
  const DishPhoto({super.key, required this.dish, this.platePosition = Alignment.center});

  final Dish dish;

  /// Where the plate/card photo sits (higher on tall cards, to leave room for text).
  final Alignment platePosition;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final side = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 200.0;
      final plate = ColoredBox(
        color: dish.cardColor,
        child: Align(
          alignment: platePosition,
          child: PlateIllustration(
            size: side * 0.72,
            baseColor: dish.baseColor,
            toppingColor: dish.toppingColor,
          ),
        ),
      );
      final card = dish.cardImage == null
          ? plate
          : ColoredBox(
              color: dish.cardColor,
              child: Align(
                alignment: platePosition,
                child: SizedBox.square(
                  dimension: side * 0.85,
                  child: AppImage(path: dish.cardImage, fit: BoxFit.contain, fallback: plate),
                ),
              ),
            );
      return AppImage(path: dish.heroImage, fit: BoxFit.cover, fallback: card);
    });
  }
}

/// Square photo of a dish with rounded corners, for list rows.
class DishThumb extends StatelessWidget {
  const DishThumb({super.key, required this.dish, this.size = 64, this.overlay});

  /// Null when the dish isn't available any more: a plain colored square.
  final Dish? dish;
  final double size;

  /// Drawn on top (e.g. a number or a check), over a light dark tint.
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (dish != null)
              DishPhoto(dish: dish!)
            else
              const ColoredBox(
                color: Color(0xFF3DAA6B),
                child: Icon(Icons.restaurant_rounded, color: Colors.white),
              ),
            if (overlay != null) ...[
              const ColoredBox(color: Color(0x66000000)),
              Center(child: overlay),
            ],
          ],
        ),
      ),
    );
  }
}
