import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'app_image.dart';

/// Round outlined icon button (close, filters, undo...).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.size = 48,
    this.background,
    this.iconColor,
    this.bordered = true,
    this.glow,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final double size;
  final Color? background;
  final Color? iconColor;
  final bool bordered;

  /// Optional colored glow (used by the lime "like" button).
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: glow == null
              ? null
              : [BoxShadow(color: glow!, blurRadius: 28, spreadRadius: 1)],
        ),
        child: Material(
          color: background ?? Colors.transparent,
          shape: CircleBorder(
            side: bordered ? BorderSide(color: p.borderStrong) : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, color: iconColor ?? p.text, size: size * 0.42),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass circle button, used on top of photos.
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
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Material(
            color: const Color(0x40FFFFFF),
            shape: const CircleBorder(
              side: BorderSide(color: Color(0x4DFFFFFF)),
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
    final selBg = tone == PillTone.lime ? AppColors.lime : p.contrast;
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
            border: Border.all(color: selected ? selBg : p.border),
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
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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

/// Lime pill call-to-action with a glow, optional count badge,
/// and a round dark arrow at the end.
class PrimaryCta extends StatelessWidget {
  const PrimaryCta({
    super.key,
    required this.label,
    required this.onTap,
    this.badge,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;

  /// Small circle with a number shown after the label.
  final String? badge;

  /// Optional icon at the far end (e.g. the magic wand on Home).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onTap != null;
    final radius = BorderRadius.circular(40);

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: [AppColors.lime, Color(0xFFE2F6A2), AppColors.limeDark],
            stops: [0, 0.45, 1],
          ),
          border: Border.all(color: const Color(0x99FFFFFF), width: 1.5),
          boxShadow: enabled
              ? [
                  BoxShadow(color: p.limeGlow, blurRadius: 28, spreadRadius: -4, offset: const Offset(0, 8)),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              height: 72,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 10, end: 16),
                child: Row(
                  children: [
                    // Arrow in a dark ring, like the design.
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x33FFFFFF),
                        border: Border.all(color: AppColors.ink, width: 2.5),
                      ),
                      child: const Icon(Icons.east_rounded, color: AppColors.ink, size: 26),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Shrinks on narrow phones instead of "وريني الاقتراح…".
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              constraints: const BoxConstraints(minWidth: 28),
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.ink.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Text(
                                badge!,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Same width either way so the label stays centered.
                    SizedBox(
                      width: 28,
                      child: icon == null ? null : Icon(icon, color: AppColors.ink, size: 26),
                    ),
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

void showSoon(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
