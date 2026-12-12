import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences, persisted with [SharedPreferences].
///
/// The service is a [ChangeNotifier] so screens can rebuild when a setting
/// changes. Every setter writes through immediately; the app never loses a
/// preference because it was killed mid-session.
class SettingsService extends ChangeNotifier {
  static const _kOnboarding = 'onboarding.seen';
  static const _kVoice = 'guidance.voice';
  static const _kHaptics = 'guidance.haptics';
  static const _kGrid = 'camera.grid';
  static const _kAutoCapture = 'camera.autoCapture';
  static const _kSkeleton = 'camera.liveSkeleton';
  static const _kSilhouette = 'camera.silhouette';
  static const _kSaveToGallery = 'capture.saveToGallery';
  static const _kTimer = 'capture.timerSeconds';
  static const _kOutlineOpacity = 'camera.outlineOpacity';
  static const _kSensitivity = 'guidance.sensitivity';
  static const _kFrontCamera = 'camera.preferFront';
  static const _kMirrorFront = 'camera.mirrorFront';
  static const _kLastPose = 'pose.last';
  static const _kCloudScene = 'scene.cloud';

  bool _hasSeenOnboarding = false;
  bool _voiceGuidance = true;
  bool _haptics = true;
  bool _showGrid = false;
  bool _autoCapture = false;
  bool _showSkeleton = true;
  bool _showSilhouette = true;
  bool _saveToGallery = true;
  int _timerSeconds = 0;
  double _outlineOpacity = 0.30;
  double _sensitivity = 0.6;
  bool _preferFrontCamera = false;
  bool _mirrorFrontCamera = true;
  bool _useCloudScene = false;
  String? _lastPoseId;
  bool _loaded = false;

  bool get hasSeenOnboarding => _hasSeenOnboarding;
  bool get voiceGuidance => _voiceGuidance;
  bool get haptics => _haptics;
  bool get showGrid => _showGrid;
  bool get autoCapture => _autoCapture;
  bool get showSkeleton => _showSkeleton;
  bool get showSilhouette => _showSilhouette;
  bool get saveToGallery => _saveToGallery;
  int get timerSeconds => _timerSeconds;
  double get outlineOpacity => _outlineOpacity;
  double get sensitivity => _sensitivity;
  bool get preferFrontCamera => _preferFrontCamera;
  bool get mirrorFrontCamera => _mirrorFrontCamera;
  bool get useCloudScene => _useCloudScene;
  String? get lastPoseId => _lastPoseId;
  bool get loaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _hasSeenOnboarding = prefs.getBool(_kOnboarding) ?? false;
    _voiceGuidance = prefs.getBool(_kVoice) ?? true;
    _haptics = prefs.getBool(_kHaptics) ?? true;
    _showGrid = prefs.getBool(_kGrid) ?? false;
    _autoCapture = prefs.getBool(_kAutoCapture) ?? false;
    _showSkeleton = prefs.getBool(_kSkeleton) ?? true;
    _showSilhouette = prefs.getBool(_kSilhouette) ?? true;
    _saveToGallery = prefs.getBool(_kSaveToGallery) ?? true;
    _timerSeconds = prefs.getInt(_kTimer) ?? 0;
    _outlineOpacity = (prefs.getDouble(_kOutlineOpacity) ?? 0.30)
        .clamp(0.16, 0.62);
    _sensitivity = (prefs.getDouble(_kSensitivity) ?? 0.6).clamp(0.0, 1.0);
    _preferFrontCamera = prefs.getBool(_kFrontCamera) ?? false;
    _mirrorFrontCamera = prefs.getBool(_kMirrorFront) ?? true;
    _useCloudScene = prefs.getBool(_kCloudScene) ?? false;
    _lastPoseId = prefs.getString(_kLastPose);
    _loaded = true;
    notifyListeners();
  }

  Future<void> _write(Future<void> Function(SharedPreferences) action) async {
    final prefs = await SharedPreferences.getInstance();
    await action(prefs);
    notifyListeners();
  }

  Future<void> setHasSeenOnboarding(bool value) async {
    _hasSeenOnboarding = value;
    await _write((p) => p.setBool(_kOnboarding, value));
  }

  Future<void> setVoiceGuidance(bool value) async {
    _voiceGuidance = value;
    await _write((p) => p.setBool(_kVoice, value));
  }

  Future<void> setHaptics(bool value) async {
    _haptics = value;
    await _write((p) => p.setBool(_kHaptics, value));
  }

  Future<void> setShowGrid(bool value) async {
    _showGrid = value;
    await _write((p) => p.setBool(_kGrid, value));
  }

  Future<void> setAutoCapture(bool value) async {
    _autoCapture = value;
    await _write((p) => p.setBool(_kAutoCapture, value));
  }

  Future<void> setShowSkeleton(bool value) async {
    _showSkeleton = value;
    await _write((p) => p.setBool(_kSkeleton, value));
  }

  Future<void> setShowSilhouette(bool value) async {
    _showSilhouette = value;
    await _write((p) => p.setBool(_kSilhouette, value));
  }

  Future<void> setSaveToGallery(bool value) async {
    _saveToGallery = value;
    await _write((p) => p.setBool(_kSaveToGallery, value));
  }

  Future<void> setTimerSeconds(int value) async {
    _timerSeconds = value;
    await _write((p) => p.setInt(_kTimer, value));
  }

  Future<void> setOutlineOpacity(double value) async {
    _outlineOpacity = value.clamp(0.16, 0.62);
    await _write((p) => p.setDouble(_kOutlineOpacity, _outlineOpacity));
  }

  Future<void> setSensitivity(double value) async {
    _sensitivity = value.clamp(0.0, 1.0);
    await _write((p) => p.setDouble(_kSensitivity, _sensitivity));
  }

  Future<void> setPreferFrontCamera(bool value) async {
    _preferFrontCamera = value;
    await _write((p) => p.setBool(_kFrontCamera, value));
  }

  Future<void> setMirrorFrontCamera(bool value) async {
    _mirrorFrontCamera = value;
    await _write((p) => p.setBool(_kMirrorFront, value));
  }

  Future<void> setUseCloudScene(bool value) async {
    _useCloudScene = value;
    await _write((p) => p.setBool(_kCloudScene, value));
  }

  Future<void> setLastPoseId(String? value) async {
    _lastPoseId = value;
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(_kLastPose);
    } else {
      await prefs.setString(_kLastPose, value);
    }
    notifyListeners();
  }
}
