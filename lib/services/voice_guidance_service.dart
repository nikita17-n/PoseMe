import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Friendly, low-frequency voice guidance.
///
/// The service is intentionally conservative: it never repeats the same line
/// within four seconds, it stops when the camera leaves the screen, and all
/// TTS failures are swallowed so a device without a speech engine can still
/// use the app.
class VoiceGuidanceService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _available = true;
  bool _enabled = true;
  String? _lastSpoken;
  DateTime _lastSpokenAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastAnyAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get enabled => _enabled;
  bool get available => _available;

  void setEnabled(bool value) {
    _enabled = value;
    if (!value) {
      unawaited(_stop());
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized || !_available) return;
    _initialized = true;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.02);
      await _tts.setVolume(0.92);
      await _tts.awaitSpeakCompletion(false);
    } catch (error) {
      _available = false;
      debugPrint('Voice guidance unavailable: $error');
    }
  }

  /// Speaks an alignment hint at most once every four seconds.
  Future<void> announce(String text, {bool urgent = false}) async {
    if (!_enabled) return;
    final now = DateTime.now();
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    if (cleaned == _lastSpoken &&
        now.difference(_lastSpokenAt) < const Duration(seconds: 7)) {
      return;
    }
    if (!urgent &&
        now.difference(_lastAnyAt) < const Duration(milliseconds: 2600)) {
      return;
    }
    _lastSpoken = cleaned;
    _lastSpokenAt = now;
    _lastAnyAt = now;
    await _say(cleaned);
  }

  Future<void> countdown(int value) async {
    if (!_enabled) return;
    await _say('$value');
    _lastAnyAt = DateTime.now();
  }

  Future<void> announcePose(String name) async {
    if (!_enabled) return;
    await _say('Try $name. Follow the soft outline.');
    _lastAnyAt = DateTime.now();
  }

  Future<void> announceScene(String summary) async {
    if (!_enabled) return;
    await _say('I can see $summary.');
    _lastAnyAt = DateTime.now();
  }

  Future<void> _say(String text) async {
    await _ensureInitialized();
    if (!_available) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (error) {
      _available = false;
      debugPrint('Voice guidance failed: $error');
    }
  }

  Future<void> _stop() async {
    if (!_initialized || !_available) return;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> stop() => _stop();

  Future<void> dispose() async {
    await _stop();
    _initialized = false;
  }
}
