import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The PoseMe bear mascot, cropped from the supplied illustration.
///
/// The mascot is used on onboarding, empty states and permission prompts. It is
/// intentionally always rendered with a transparent background so it sits on
/// any of the brand surfaces.
class BearMascot extends StatelessWidget {
  final double size;
  final bool mirrored;
  final double opacity;

  const BearMascot({
    super.key,
    this.size = 160,
    this.mirrored = false,
    this.opacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Transform.flip(
        flipX: mirrored,
        child: Image.asset(
          'assets/images/bear_mascot.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          semanticLabel: 'PoseMe bear mascot',
        ),
      ),
    );
  }
}

/// A small circular bear avatar used in chips and app bars.
class BearAvatar extends StatelessWidget {
  final double size;
  final Color? ringColor;

  const BearAvatar({super.key, this.size = 40, this.ringColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.blushPetal.withValues(alpha: 0.55),
        border: Border.all(
          color: ringColor ?? AppColors.white.withValues(alpha: 0.85),
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/bear_face.png',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

/// A friendly speech bubble with a small bear face.
class BearBubble extends StatelessWidget {
  final String message;
  final Widget? trailing;

  const BearBubble({super.key, required this.message, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.hairline),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BearAvatar(size: 34),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              message,
              style: AppTextStyles.bodyStrong.copyWith(fontSize: 12.5),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
