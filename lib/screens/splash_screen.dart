import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/bear_mascot.dart';
import '../widgets/pose_brand.dart';

/// The first frame of the app: calm brand animation over the almond background.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _timer = Timer(const Duration(milliseconds: 2050), widget.onFinished);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return Scaffold(
      backgroundColor: AppColors.almondCream,
      body: Stack(
        children: [
          // Soft blush glow behind the mascot.
          Positioned(
            top: -120,
            right: -100,
            child: _Glow(size: 360, color: AppColors.blushPetal),
          ),
          Positioned(
            bottom: -160,
            left: -120,
            child: _Glow(
              size: 340,
              color: AppColors.blushPetal.withValues(alpha: 0.55),
            ),
          ),
          Center(
            child: FadeTransition(
              opacity: curve,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(curve),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PoseLogo(size: 62),
                    const SizedBox(height: 18),
                    BearMascot(size: 208),
                    const SizedBox(height: 14),
                    Text(
                      'PoseMe',
                      style: AppTextStyles.display.copyWith(
                        fontSize: 40,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Find your pose. Capture your moment.',
                      style: AppTextStyles.body.copyWith(
                        fontSize: 13.5,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 38,
            child: FadeTransition(
              opacity: curve,
              child: Column(
                children: [
                  const Sparkle(size: 16),
                  const SizedBox(height: 8),
                  Text(
                    'ON-DEVICE AI',
                    style: AppTextStyles.label.copyWith(
                      fontSize: 9.5,
                      letterSpacing: 2.4,
                      color: AppColors.mutedBrown,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final double size;
  final Color color;

  const _Glow({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.75), color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
