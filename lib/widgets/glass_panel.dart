import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A frosted-glass surface used for camera controls and overlays.
///
/// The blur is real (`BackdropFilter`), but the tint and border keep text
/// readable over any camera scene. Panels are deliberately subtle: on a busy
/// background the content should lead, not the chrome.
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final double blur;
  final bool bordered;
  final bool shadow;
  final Gradient? gradient;

  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDimens.space3),
    this.radius = AppDimens.radiusButton,
    this.tint,
    this.blur = 18,
    this.bordered = true,
    this.shadow = false,
    this.gradient,
  });

  /// A darker variant for text that needs extra contrast over bright scenes.
  factory GlassPanel.dark({
    Key? key,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(AppDimens.space3),
    double radius = AppDimens.radiusButton,
    bool shadow = false,
    Gradient? gradient,
  }) {
    return GlassPanel(
      key: key,
      padding: padding,
      radius: radius,
      shadow: shadow,
      gradient: gradient,
      tint: AppColors.glassDark,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final fill = tint ?? AppColors.glassLight;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: gradient == null ? fill : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(radius),
            border: bordered
                ? Border.all(color: AppColors.glassBorder, width: 1)
                : null,
            boxShadow: shadow
                ? const [
                    BoxShadow(
                      color: AppColors.cardShadow,
                      blurRadius: 22,
                      offset: Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A soft glass pill used for status chips.
class GlassPill extends StatelessWidget {
  final Widget child;
  final Color? tint;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const GlassPill({
    super.key,
    required this.child,
    this.tint,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final panel = GlassPanel(
      padding: padding,
      radius: AppDimens.radiusChip,
      tint: tint,
      blur: 14,
      shadow: true,
      child: child,
    );
    if (onTap == null) return panel;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: panel,
    );
  }
}
