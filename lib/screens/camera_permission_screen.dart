import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../theme/app_theme.dart';
import '../widgets/bear_mascot.dart';
import '../widgets/glass_panel.dart';
import '../widgets/pose_icons.dart';

/// Explains and requests camera access before the camera-first home appears.
class CameraPermissionScreen extends StatefulWidget {
  final VoidCallback onGranted;

  const CameraPermissionScreen({super.key, required this.onGranted});

  @override
  State<CameraPermissionScreen> createState() =>
      _CameraPermissionScreenState();
}

enum _PermissionState { checking, denied, permanent, granted, error }

class _CameraPermissionScreenState extends State<CameraPermissionScreen>
    with WidgetsBindingObserver {
  _PermissionState _state = _PermissionState.checking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _state != _PermissionState.granted &&
        _state != _PermissionState.checking) {
      unawaited(_refreshStatus());
    }
  }

  /// Re-reads the permission after the user returns from system Settings.
  /// Unlike [_check] this never triggers a new permission prompt.
  Future<void> _refreshStatus() async {
    try {
      final status = await Permission.camera.status;
      if (status.isGranted || status.isLimited) {
        _grant();
        return;
      }
      if (!mounted) return;
      setState(() {
        _state = status.isPermanentlyDenied
            ? _PermissionState.permanent
            : _PermissionState.denied;
      });
    } catch (_) {
      if (mounted) setState(() => _state = _PermissionState.error);
    }
  }

  Future<void> _check() async {
    try {
      final status = await Permission.camera.status;
      if (status.isGranted || status.isLimited) {
        _grant();
        return;
      }
      if (status.isPermanentlyDenied) {
        if (mounted) setState(() => _state = _PermissionState.permanent);
        return;
      }
      await _request();
    } catch (_) {
      if (mounted) setState(() => _state = _PermissionState.error);
    }
  }

  Future<void> _request() async {
    try {
      final status = await Permission.camera.request();
      if (status.isGranted || status.isLimited) {
        _grant();
      } else if (mounted) {
        setState(
          () => _state = status.isPermanentlyDenied
              ? _PermissionState.permanent
              : _PermissionState.denied,
        );
      }
    } catch (_) {
      if (mounted) setState(() => _state = _PermissionState.error);
    }
  }

  void _grant() {
    if (!mounted) return;
    setState(() => _state = _PermissionState.granted);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onGranted();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPermanent = _state == _PermissionState.permanent;
    final isDenied =
        _state == _PermissionState.denied || _state == _PermissionState.error;
    return Scaffold(
      backgroundColor: AppColors.almondCream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.screenPadding,
          ),
          child: Column(
            children: [
              const Spacer(flex: 2),
              const BearMascot(size: 186),
              const SizedBox(height: 18),
              Text(
                'Let’s open\nthe camera',
                textAlign: TextAlign.center,
                style: AppTextStyles.display.copyWith(fontSize: 31, height: 1.14),
              ),
              const SizedBox(height: 12),
              Text(
                'PoseMe needs camera access to show the live pose outline and '
                'take photos. Pose tracking runs entirely on your device — no '
                'camera frames are uploaded.',
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(fontSize: 14, height: 1.55),
              ),
              const SizedBox(height: 24),
              GlassPanel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    _PermissionRow(
                      icon: PoseIconType.camera,
                      title: 'Live camera preview',
                      body: 'Required for the camera-first experience.',
                    ),
                    const SizedBox(height: 12),
                    _PermissionRow(
                      icon: PoseIconType.poseMatch,
                      title: 'On-device pose tracking',
                      body: 'ML Kit reads your body shape locally.',
                    ),
                    const SizedBox(height: 12),
                    _PermissionRow(
                      icon: PoseIconType.save,
                      title: 'Photos you choose to take',
                      body: 'Only captures are saved to your gallery.',
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 2),
              if (_state == _PermissionState.checking)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                )
              else if (_state == _PermissionState.granted)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      PoseIcon(
                        PoseIconType.check,
                        size: 20,
                        color: AppColors.dustyRose,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Camera ready',
                        style: AppTextStyles.bodyStrong,
                      ),
                    ],
                  ),
                )
              else ...[
                if (isPermanent)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Camera access is turned off for PoseMe. Enable it in '
                      'Settings to continue.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.dustyRose,
                      ),
                    ),
                  )
                else if (isDenied)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Without the camera PoseMe cannot guide your pose. You '
                      'can grant access whenever you are ready.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption,
                    ),
                  ),
                GestureDetector(
                  onTap: isPermanent
                      ? () => openAppSettings()
                      : _request,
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
                          isPermanent ? 'Open settings' : 'Allow camera',
                          style: AppTextStyles.button,
                        ),
                        const SizedBox(width: 8),
                        PoseIcon(
                          isPermanent
                              ? PoseIconType.settings
                              : PoseIconType.camera,
                          size: 17,
                          color: AppColors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final PoseIconType icon;
  final String title;
  final String body;

  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.blushPetal.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: PoseIcon(icon, size: 18, color: AppColors.dustyRose),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.bodyStrong),
              const SizedBox(height: 2),
              Text(body, style: AppTextStyles.caption),
            ],
          ),
        ),
      ],
    );
  }
}
