import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/dish.dart';
import 'app_image.dart';

/// Header icon button (close, back, filters, undo…): a rounded square,
/// filled with the surface color. (Name kept from the old round version.)
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.size = 46,
    this.background,
    this.iconColor,
    this.bordered = true,
    this.glow,
    this.round = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final double size;
  final Color? background;
  final Color? iconColor;
  final bool bordered;

  /// Optional colored glow.
  final Color? glow;

  /// A round action button (play, next step…) instead of a header square.
  final bool round;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Big old sizes (56–60) were for round buttons; squares look right smaller.
    final side = round || size <= 50 ? size : 48.0;
    final radius = BorderRadius.circular(round ? side / 2 : side * 0.3);
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: glow == null ? null : [BoxShadow(color: glow!, blurRadius: 24, spreadRadius: 1)],
        ),
        child: Material(
          color: background ?? p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: bordered ? BorderSide(color: p.border) : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              width: side,
              height: side,
              child: Icon(icon,
                  color: onTap == null ? p.borderStrong : (iconColor ?? p.text), size: side * 0.46),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass rounded-square button, used on top of photos.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.size = 52,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.3),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Material(
            color: const Color(0x4D0F1320),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(size * 0.3),
              side: const BorderSide(color: Color(0x40FFFFFF)),
            ),
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(icon, color: AppColors.white, size: size * 0.46),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass pill badge (on colored cards and photos).
class GlassPill extends StatelessWidget {
  const GlassPill({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: const Color(0x38FFFFFF),
            border: Border.all(color: const Color(0x55FFFFFF)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: AppColors.white),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum PillTone { lime, contrast }

/// Selectable pill (ingredient chips, moods).
class SelectPill extends StatelessWidget {
  const SelectPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.leadingImage,
    this.icon,
    this.tone = PillTone.lime,
    this.height = 44,
    this.compact = false,
  });

  /// Tighter padding/text for pills that share a row (moods).
  final bool compact;

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Emoji shown before the label.
  final String? leading;

  /// Real photo shown before the label instead of [leading] (falls back to it).
  final String? leadingImage;
  final IconData? icon;
  final PillTone tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final selBg = tone == PillTone.lime ? p.accent : p.contrast;
    final selFg = tone == PillTone.lime ? AppColors.ink : p.onContrast;

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: height,
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16),
          decoration: BoxDecoration(
            color: selected ? selBg : p.surface2,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: selected && tone == PillTone.lime && p.isDark
                ? [BoxShadow(color: p.accent.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 4))]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leadingImage != null) ...[
                ClipOval(
                  child: AppImage(
                    path: leadingImage,
                    width: height - 14,
                    height: height - 14,
                    fallback: leading == null
                        ? SizedBox(width: height - 14, height: height - 14)
                        : Center(child: Text(leading!, style: const TextStyle(fontSize: 17))),
                  ),
                ),
                const SizedBox(width: 6),
              ] else if (leading != null) ...[
                Text(leading!, style: const TextStyle(fontSize: 17)),
                const SizedBox(width: 6),
              ],
              if (icon != null) ...[
                Icon(icon,
                    size: compact ? 16 : 18,
                    color: selected ? selFg : p.muted),
                SizedBox(width: compact ? 4 : 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 14 : 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? selFg : p.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The main action of a screen: solid lime with dark icon and text and a
/// soft glow. Gray when disabled.
class PrimaryCta extends StatelessWidget {
  const PrimaryCta({
    super.key,
    required this.label,
    required this.onTap,
    this.badge,
    this.icon,
    this.compact = false,
    this.color,
  });

  final String label;
  final VoidCallback? onTap;

  /// Small number shown after the label.
  final String? badge;

  /// Icon before the label.
  final IconData? icon;

  /// A bit shorter, for a row with another button.
  final bool compact;

  /// Button color (the theme's lime by default).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onTap != null;
    final radius = BorderRadius.circular(18);
    final color = this.color ?? p.accent;
    final bg = enabled ? color : p.surface2;
    // Dark text on lime; white on any darker color passed in.
    final fg = !enabled ? p.faint : (color.computeLuminance() > 0.5 ? AppColors.ink : AppColors.white);

    return Semantics(
      button: true,
      enabled: enabled,
      label: badge == null ? label : '$label ($badge)',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: enabled
              ? [BoxShadow(color: color.withValues(alpha: p.isDark ? 0.22 : 0.45), blurRadius: 20, offset: const Offset(0, 8))]
              : null,
        ),
        child: Material(
          color: bg,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              height: compact ? 56 : 58,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: fg, size: 22),
                      const SizedBox(width: 8),
                    ],
                    // Shrinks on narrow phones instead of cutting the label.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(fontSize: compact ? 16 : 17, fontWeight: FontWeight.w700, color: fg),
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        constraints: const BoxConstraints(minWidth: 26),
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(badge!,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: fg)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A standard card: surface color, rounded corners, soft border; a soft
/// shadow in light mode only.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 22});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.border),
        boxShadow: p.shadow,
      ),
      child: child,
    );
  }
}

/// Section title: a small icon, the title, and an optional action at the end.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.icon, this.trailing, this.size = 19});

  final String title;
  final IconData? icon;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 22, color: p.text),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: p.text)),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.size = 14});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(fontSize: size, color: context.palette.muted),
    );
  }
}

void showSoon(BuildContext context, String message) => showMessage(context, message);

/// Every message at the bottom of the screen goes through here: it closes by
/// itself after [duration] (also when it has a button, which Flutter would
/// otherwise keep on screen until tapped) and always has × to close it now.
void showMessage(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: duration,
      persist: false,
      showCloseIcon: true,
      action: actionLabel == null || onAction == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction),
    ));
}

/// All kinds of meals in one row, icon over label so five fit on a small phone.
class MealPicker extends StatelessWidget {
  const MealPicker({super.key, required this.selected, required this.onChanged});

  final Meal selected;
  final ValueChanged<Meal> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        for (final m in Meal.values) ...[
          if (m != Meal.values.first) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              button: true,
              selected: m == selected,
              child: GestureDetector(
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: m == selected ? p.accent : p.surface2,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(m.icon, size: 20, color: m == selected ? AppColors.ink : p.muted),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          m.label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: m == selected ? AppColors.ink : p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
