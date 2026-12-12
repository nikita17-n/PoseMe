import 'package:flutter_test/flutter_test.dart';
import 'package:poseme/models/scene_analysis.dart';
import 'package:poseme/services/recommendation_service.dart';

SceneAnalysis _scene(
  SceneKind kind, {
  double brightness = 0.5,
  bool hazard = false,
}) {
  return SceneAnalysis(
    kind: kind,
    lighting: 'Soft natural light',
    mood: 'Calm',
    labels: const ['test'],
    stats: FrameStats(
      brightness: brightness,
      warmth: 0,
      colorfulness: 0.2,
      leftBrightness: brightness,
      rightBrightness: brightness,
      capturedAt: DateTime(2026, 1, 1),
    ),
    onDevice: true,
    fromCloud: false,
    hazardDetected: hazard,
    analyzedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  const service = RecommendationService();

  group('RecommendationService', () {
    test('returns the requested number of descending, unique poses', () {
      final results = service.recommend(scene: _scene(SceneKind.cafe), limit: 6);

      expect(results, hasLength(6));
      expect(results.map((item) => item.pose.id).toSet(), hasLength(6));
      for (var i = 1; i < results.length; i++) {
        expect(
          results[i - 1].score,
          greaterThanOrEqualTo(results[i].score),
        );
      }
      expect(results.every((item) => item.reason.isNotEmpty), isTrue);
    });

    test('ranking is deterministic for the same scene', () {
      final first = service.recommend(scene: _scene(SceneKind.garden));
      final second = service.recommend(scene: _scene(SceneKind.garden));

      expect(
        first.map((item) => item.pose.id),
        orderedEquals(second.map((item) => item.pose.id)),
      );
      expect(first.first.score, second.first.score);
    });

    test('current pose is pushed down the list', () {
      final scene = _scene(SceneKind.street);
      final baseline = service.recommend(scene: scene);
      final current = baseline.first.pose.id;
      final withCurrent = service.recommend(
        scene: scene,
        currentPoseId: current,
      );

      final baselineIndex = baseline.indexWhere(
        (item) => item.pose.id == current,
      );
      final currentIndex = withCurrent.indexWhere(
        (item) => item.pose.id == current,
      );
      expect(currentIndex, greaterThan(baselineIndex));
    });

    test('low light raises a lowlight-friendly pose above its neutral score', () {
      final neutral = service.recommend(
        scene: _scene(SceneKind.garden, brightness: 0.5),
        limit: 15,
      );
      final dim = service.recommend(
        scene: _scene(SceneKind.garden, brightness: 0.12),
        limit: 15,
      );

      final lowlight = neutral.firstWhere(
        (item) => item.pose.sceneTags.contains('lowlight'),
      );
      final neutralScore =
          neutral.firstWhere((item) => item.pose.id == lowlight.pose.id).score;
      final dimScore =
          dim.firstWhere((item) => item.pose.id == lowlight.pose.id).score;

      expect(dimScore, greaterThan(neutralScore));
    });

    test('a hazard favours a seated, grounded pose', () {
      final neutral = service.recommend(
        scene: _scene(SceneKind.street),
        limit: 15,
      );
      final hazard = service.recommend(
        scene: _scene(SceneKind.street, hazard: true),
        limit: 15,
      );

      final seated = hazard.firstWhere(
        (item) => item.pose.isSeated && item.pose.horizontalExtent <= 0.9,
      );
      final neutralSeated =
          neutral.firstWhere((item) => item.pose.id == seated.pose.id);

      expect(seated.score, greaterThan(neutralSeated.score));
      expect(seated.reason, 'Grounded and safe for this spot');
    });
  });
}
