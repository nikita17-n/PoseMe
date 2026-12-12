import 'package:flutter_test/flutter_test.dart';
import 'package:poseme/main.dart';
import 'package:poseme/services/gallery_service.dart';
import 'package:poseme/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('splash appears and then first-run onboarding', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await settings.load();
    final gallery = GalleryService();

    await tester.pumpWidget(
      PoseMeApp(settings: settings, gallery: gallery),
    );

    expect(find.text('PoseMe'), findsOneWidget);
    expect(find.text('Find your pose. Capture your moment.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2200));
    // A decorative sparkle animates forever, so pump a fixed duration for the
    // AnimatedSwitcher instead of waiting for all animations to settle.
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('pocket'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
  });
}
