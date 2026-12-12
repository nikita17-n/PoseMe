import 'package:flutter/material.dart';

import '../services/scene_analysis_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bear_mascot.dart';
import '../widgets/glass_panel.dart';
import '../widgets/pose_icons.dart';

/// All user preferences. Every toggle writes through immediately, so the
/// camera can be closed at any moment without losing a setting.
class SettingsScreen extends StatelessWidget {
  final SettingsService settings;

  const SettingsScreen({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.almondCream,
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const PoseIcon(PoseIconType.back, size: 20),
        ),
      ),
      body: AnimatedBuilder(
        animation: settings,
        builder: (context, _) {
          final cloudConfigured = CloudSceneService().configured;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
            children: [
              _Section(
                title: 'GUIDANCE',
                children: [
                  _SwitchTile(
                    icon: PoseIconType.voice,
                    title: 'Voice guidance',
                    subtitle: 'Whisper alignment hints while you pose',
                    value: settings.voiceGuidance,
                    onChanged: settings.setVoiceGuidance,
                  ),
                  _SwitchTile(
                    icon: PoseIconType.sparkle,
                    title: 'Haptic feedback',
                    subtitle: 'A gentle tap when you are aligned',
                    value: settings.haptics,
                    onChanged: settings.setHaptics,
                  ),
                  _SliderTile(
                    icon: PoseIconType.poseMatch,
                    title: 'Guidance sensitivity',
                    subtitle: settings.sensitivity < 0.4
                        ? 'Relaxed — fewer corrections'
                        : settings.sensitivity > 0.7
                        ? 'Precise — closer alignment required'
                        : 'Balanced',
                    value: settings.sensitivity,
                    min: 0,
                    max: 1,
                    onChanged: settings.setSensitivity,
                  ),
                ],
              ),
              _Section(
                title: 'CAMERA',
                children: [
                  _SwitchTile(
                    icon: PoseIconType.grid,
                    title: 'Composition grid',
                    subtitle: 'Third-line guides for straighter framing',
                    value: settings.showGrid,
                    onChanged: settings.setShowGrid,
                  ),
                  _SwitchTile(
                    icon: PoseIconType.outline,
                    title: 'Pose outline',
                    subtitle: 'Blush silhouette showing the target pose',
                    value: settings.showSilhouette,
                    onChanged: settings.setShowSilhouette,
                  ),
                  if (settings.showSilhouette)
                    _SliderTile(
                      icon: PoseIconType.exposure,
                      title: 'Outline strength',
                      subtitle: 'How strongly the silhouette reads',
                      value: settings.outlineOpacity,
                      min: 0.16,
                      max: 0.62,
                      onChanged: settings.setOutlineOpacity,
                    ),
                  _SwitchTile(
                    icon: PoseIconType.body,
                    title: 'Live skeleton',
                    subtitle: 'Show the joints PoseMe can actually see',
                    value: settings.showSkeleton,
                    onChanged: settings.setShowSkeleton,
                  ),
                  _SwitchTile(
                    icon: PoseIconType.auto,
                    title: 'Auto-capture',
                    subtitle: 'Take the photo after you hold the pose briefly',
                    value: settings.autoCapture,
                    onChanged: settings.setAutoCapture,
                  ),
                  _SwitchTile(
                    icon: PoseIconType.flip,
                    title: 'Start with the front camera',
                    subtitle: 'For self-portraits and outfit checks',
                    value: settings.preferFrontCamera,
                    onChanged: settings.setPreferFrontCamera,
                  ),
                  _SwitchTile(
                    icon: PoseIconType.camera,
                    title: 'Mirror selfie photos',
                    subtitle: 'Save the same left-to-right view as the preview',
                    value: settings.mirrorFrontCamera,
                    onChanged: settings.setMirrorFrontCamera,
                  ),
                ],
              ),
              _Section(
                title: 'CAPTURE',
                children: [
                  _SwitchTile(
                    icon: PoseIconType.save,
                    title: 'Save to Photos',
                    subtitle: 'Keep a native copy in your camera roll',
                    value: settings.saveToGallery,
                    onChanged: settings.setSaveToGallery,
                  ),
                  _TimerTile(
                    value: settings.timerSeconds,
                    onChanged: settings.setTimerSeconds,
                  ),
                ],
              ),
              _Section(
                title: 'SCENE INTELLIGENCE',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PoseIcon(
                          PoseIconType.poseMatch,
                          size: 17,
                          color: AppColors.dustyRose,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Scenes are recognised on this device with ML Kit '
                            'image labels plus real frame lighting. Camera '
                            'frames never leave the phone unless you turn on '
                            'cloud refinement.',
                            style: AppTextStyles.caption.copyWith(height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _SwitchTile(
                    icon: PoseIconType.cloud,
                    title: 'Cloud scene refinement',
                    subtitle: cloudConfigured
                        ? 'Ask the PoseMe scene service to refine labels'
                        : 'Unavailable in this build — no endpoint configured',
                    value: settings.useCloudScene && cloudConfigured,
                    onChanged:
                        cloudConfigured ? settings.setUseCloudScene : null,
                  ),
                ],
              ),
              _Section(
                title: 'ABOUT',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 2),
                    child: Row(
                      children: [
                        const BearAvatar(size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PoseMe 1.0.0',
                                style: AppTextStyles.bodyStrong.copyWith(
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Pose suggestions are alignment guidance, never '
                                'a rating of your body.',
                                style: AppTextStyles.caption.copyWith(
                                  fontSize: 11,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final label in const [
                          'On-device pose tracking',
                          'No account required',
                          'Full-resolution saves',
                        ])
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: AppColors.hairline),
                            ),
                            child: Text(
                              label,
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.mutedBrown,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              title,
              style: AppTextStyles.label.copyWith(
                fontSize: 10,
                letterSpacing: 1.7,
                color: AppColors.mutedBrown,
              ),
            ),
          ),
          GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            tint: AppColors.white.withValues(alpha: 0.72),
            blur: 0,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(indent: 52, endIndent: 12, height: 1),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final PoseIconType icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          _TileIcon(icon: icon, enabled: enabled),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyStrong.copyWith(
                    fontSize: 13.5,
                    color: enabled ? AppColors.text : AppColors.mutedBrown,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyles.caption.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _SliderTile extends StatelessWidget {
  final PoseIconType icon;
  final String title;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  const _SliderTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = ((value - min) / (max - min)).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        children: [
          Row(
            children: [
              _TileIcon(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyStrong.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(
                '${(fraction * 100).round()}%',
                style: AppTextStyles.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dustyRose,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _TimerTile extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const _TimerTile({required this.value, required this.onChanged});

  static const _options = [0, 3, 5, 10];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              const _TileIcon(icon: PoseIconType.timer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Capture timer',
                      style: AppTextStyles.bodyStrong.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value == 0
                          ? 'Capture immediately'
                          : 'A spoken countdown before the photo',
                      style: AppTextStyles.caption.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final option in _options) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(option),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      margin: const EdgeInsets.only(right: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value == option
                            ? AppColors.espressoBrown
                            : AppColors.almondCream,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: value == option
                              ? AppColors.espressoBrown
                              : AppColors.hairline,
                        ),
                      ),
                      child: Text(
                        option == 0 ? 'Off' : '${option}s',
                        style: TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: value == option
                              ? AppColors.almondCream
                              : AppColors.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TileIcon extends StatelessWidget {
  final PoseIconType icon;
  final bool enabled;

  const _TileIcon({required this.icon, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: AppColors.blushPetal.withValues(alpha: enabled ? 0.65 : 0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: PoseIcon(
          icon,
          size: 18,
          color: enabled ? AppColors.dustyRose : AppColors.mutedBrown,
        ),
      ),
    );
  }
}
