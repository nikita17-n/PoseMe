import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/camera_permission_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'services/gallery_service.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final settings = SettingsService();
  try {
    await settings.load();
  } catch (error) {
    debugPrint('Could not load settings: $error');
  }

  final gallery = GalleryService();
  unawaited(gallery.load());

  runApp(PoseMeApp(settings: settings, gallery: gallery));
}

/// PoseMe — a camera-first AI pose coach.
class PoseMeApp extends StatelessWidget {
  final SettingsService settings;
  final GalleryService gallery;

  const PoseMeApp({
    super.key,
    required this.settings,
    required this.gallery,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PoseMe',
      theme: AppTheme.light,
      home: _AppGate(settings: settings, gallery: gallery),
    );
  }
}

enum _GateStage { splash, onboarding, permission, camera }

const _gateKeys = {
  _GateStage.splash: ValueKey('splash'),
  _GateStage.onboarding: ValueKey('onboarding'),
  _GateStage.permission: ValueKey('permission'),
  _GateStage.camera: ValueKey('camera'),
};

/// Sends first-run users through onboarding and permission before revealing the
/// camera-first home. Returning users go straight to the permission check and
/// then the viewfinder.
class _AppGate extends StatefulWidget {
  final SettingsService settings;
  final GalleryService gallery;

  const _AppGate({required this.settings, required this.gallery});

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  _GateStage _stage = _GateStage.splash;

  void _finishSplash() {
    if (!mounted) return;
    setState(() {
      _stage = widget.settings.hasSeenOnboarding
          ? _GateStage.permission
          : _GateStage.onboarding;
    });
  }

  Future<void> _finishOnboarding() async {
    await widget.settings.setHasSeenOnboarding(true);
    if (!mounted) return;
    setState(() => _stage = _GateStage.permission);
  }

  void _cameraReady() {
    if (!mounted) return;
    setState(() => _stage = _GateStage.camera);
  }

  @override
  Widget build(BuildContext context) {
    final child = switch (_stage) {
      _GateStage.splash => SplashScreen(onFinished: _finishSplash),
      _GateStage.onboarding => OnboardingScreen(onDone: _finishOnboarding),
      _GateStage.permission => CameraPermissionScreen(
        onGranted: _cameraReady,
      ),
      _GateStage.camera => CameraScreen(
        settings: widget.settings,
        gallery: widget.gallery,
      ),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(key: _gateKeys[_stage], child: child),
    );
  }
}
