import 'package:flutter_test/flutter_test.dart';
import 'package:poseme/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('loads sensible defaults', () async {
    final settings = SettingsService();
    await settings.load();

    expect(settings.loaded, isTrue);
    expect(settings.hasSeenOnboarding, isFalse);
    expect(settings.voiceGuidance, isTrue);
    expect(settings.saveToGallery, isTrue);
    expect(settings.mirrorFrontCamera, isTrue);
    expect(settings.timerSeconds, 0);
    expect(settings.sensitivity, 0.6);
    expect(settings.outlineOpacity, 0.30);
    expect(settings.lastPoseId, isNull);
  });

  test('writes settings through and reloads them', () async {
    final settings = SettingsService();
    await settings.load();

    await settings.setHasSeenOnboarding(true);
    await settings.setVoiceGuidance(false);
    await settings.setTimerSeconds(5);
    await settings.setOutlineOpacity(0.9);
    await settings.setSensitivity(-1);
    await settings.setLastPoseId('soft_stand');

    final reloaded = SettingsService();
    await reloaded.load();

    expect(reloaded.hasSeenOnboarding, isTrue);
    expect(reloaded.voiceGuidance, isFalse);
    expect(reloaded.timerSeconds, 5);
    expect(reloaded.outlineOpacity, 0.62);
    expect(reloaded.sensitivity, 0.0);
    expect(reloaded.lastPoseId, 'soft_stand');
  });

  test('clearing the last pose removes the stored value', () async {
    final settings = SettingsService();
    await settings.load();
    await settings.setLastPoseId('wave_hello');
    await settings.setLastPoseId(null);

    final reloaded = SettingsService();
    await reloaded.load();
    expect(reloaded.lastPoseId, isNull);
  });
}
