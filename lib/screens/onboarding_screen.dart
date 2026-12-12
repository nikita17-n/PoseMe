import 'package:flutter/material.dart';

import '../models/pose_library.dart';
import '../models/scene_analysis.dart';
import '../theme/app_theme.dart';
import '../widgets/bear_mascot.dart';
import '../widgets/glass_panel.dart';
import '../widgets/pose_brand.dart';
import '../widgets/pose_icons.dart';
import '../widgets/pose_silhouette.dart';

/// Four calm, visual onboarding pages. The copy explains what is real:
/// on-device pose tracking, scene-aware suggestions and native gallery saving.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;

  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const _pages = <_OnboardingPage>[
    _OnboardingPage(
      title: 'Your pocket\npose coach',
      body:
          'Feel stuck in front of the camera? PoseMe suggests a pose that '
          'fits the moment and guides you into it, live.',
      accent: _Accent.bear,
    ),
    _OnboardingPage(
      title: 'Follow the soft\noutline',
      body:
          'An anatomically drawn blush outline shows exactly where to place '
          'your arms, hips and feet. Real on-device pose tracking checks your '
          'alignment as you move.',
      accent: _Accent.outline,
    ),
    _OnboardingPage(
      title: 'Made for the\nplace you are in',
      body:
          'PoseMe reads the scene and the light around you — a café corner, a '
          'blank wall, a beach — and ranks poses that actually work there.',
      accent: _Accent.scene,
    ),
    _OnboardingPage(
      title: 'Capture it,\nkeep it',
      body:
          'When you are aligned, one tap takes the photo and saves a clean, '
          'full-resolution copy to your camera roll. No outline, no interface.',
      accent: _Accent.capture,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _pages.length - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: AppColors.almondCream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
              child: Row(
                children: [
                  const PoseLogo(size: 30),
                  const SizedBox(width: 10),
                  Text(
                    'PoseMe',
                    style: AppTextStyles.title.copyWith(fontSize: 16),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onDone,
                    child: Text(
                      'Skip',
                      style: AppTextStyles.bodyStrong.copyWith(
                        color: AppColors.mutedBrown,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (value) => setState(() => _page = value),
                itemBuilder: (context, index) => _PageBody(
                  page: _pages[index],
                  index: index,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? AppColors.dustyRose
                                : AppColors.blushPetal,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  GestureDetector(
                    onTap: _next,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: AppColors.dustyRose,
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusButton,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.cardShadow,
                            blurRadius: 18,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isLast ? 'Start posing' : 'Next',
                            style: AppTextStyles.button,
                          ),
                          const SizedBox(width: 8),
                          PoseIcon(
                            isLast
                                ? PoseIconType.camera
                                : PoseIconType.chevronRight,
                            size: 17,
                            color: AppColors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageBody extends StatelessWidget {
  final _OnboardingPage page;
  final int index;

  const _PageBody({required this.page, required this.index});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Column(
        children: [
          SizedBox(
            height: 306,
            child: Center(child: _AccentArt(accent: page.accent)),
          ),
          const SizedBox(height: 8),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: AppTextStyles.display.copyWith(fontSize: 31, height: 1.12),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Text(
              page.body,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(fontSize: 14.5, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccentArt extends StatelessWidget {
  final _Accent accent;

  const _AccentArt({required this.accent});

  @override
  Widget build(BuildContext context) {
    switch (accent) {
      case _Accent.bear:
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.blushPetal.withValues(alpha: 0.9),
                    AppColors.blushPetal.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            const BearMascot(size: 236),
            const Positioned(
              top: 22,
              right: 20,
              child: Sparkle(size: 22),
            ),
            Positioned(
              bottom: 22,
              left: 6,
              child: GlassPill(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    PoseIcon(
                      PoseIconType.sparkle,
                      size: 13,
                      color: AppColors.dustyRose,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Live guidance',
                      style: TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.espressoBrown,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      case _Accent.outline:
        return _PhoneMock(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFE7D4C3), Color(0xFFBFA28D)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: PoseThumbnail(
                  pose: PoseLibrary.handOnHip,
                  color: AppColors.blushPetal,
                  edgeColor: AppColors.dustyRose,
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: GlassPanel.dark(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: const [
                      PoseIcon(
                        PoseIconType.check,
                        size: 14,
                        color: AppColors.white,
                      ),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Looking good — hold that',
                          style: TextStyle(
                            fontFamily: AppTextStyles.fontFamily,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case _Accent.scene:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const BearBubble(message: 'I can see a café corner with soft light.'),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final kind in [
                  SceneKind.cafe,
                  SceneKind.street,
                  SceneKind.beach,
                  SceneKind.minimalWall,
                ])
                  GlassPill(
                    tint: kind == SceneKind.cafe
                        ? AppColors.blushPetal.withValues(alpha: 0.85)
                        : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PoseIcon(
                          kind == SceneKind.beach
                              ? PoseIconType.exposure
                              : PoseIconType.scene,
                          size: 12,
                          color: AppColors.dustyRose,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          kind.label,
                          style: const TextStyle(
                            fontFamily: AppTextStyles.fontFamily,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.espressoBrown,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  PoseIcon(
                    PoseIconType.sparkle,
                    size: 14,
                    color: AppColors.dustyRose,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Café Chin Rest · best for this light',
                    style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.espressoBrown,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      case _Accent.capture:
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: -0.06,
              child: _PhoneMock(
                width: 176,
                height: 268,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE9C9C4), Color(0xFFB88A96)],
                    ),
                  ),
                  child: const Center(
                    child: PoseIcon(
                      PoseIconType.sparkle,
                      size: 34,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              right: 12,
              bottom: 4,
              child: _CaptureBadge(),
            ),
            Positioned(
              left: 8,
              top: 40,
              child: GlassPill(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    PoseIcon(
                      PoseIconType.save,
                      size: 12,
                      color: AppColors.dustyRose,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Saved to Photos',
                      style: TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.espressoBrown,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
    }
  }
}

class _CaptureBadge extends StatelessWidget {
  const _CaptureBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 82,
      height: 82,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.white,
        border: Border.all(color: AppColors.dustyRose, width: 3),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 62,
          height: 62,
          decoration: const BoxDecoration(
            color: AppColors.dustyRose,
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: PoseIcon(
              PoseIconType.capture,
              size: 26,
              color: AppColors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _PhoneMock extends StatelessWidget {
  final Widget child;
  final double width;
  final double height;

  const _PhoneMock({
    required this.child,
    this.width = 192,
    this.height = 292,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.espressoBrown,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 26,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: child,
      ),
    );
  }
}

enum _Accent { bear, outline, scene, capture }

class _OnboardingPage {
  final String title;
  final String body;
  final _Accent accent;

  const _OnboardingPage({
    required this.title,
    required this.body,
    required this.accent,
  });
}
