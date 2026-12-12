import '../models/pose_library.dart';
import '../models/scene_analysis.dart';
import '../models/target_pose.dart';

/// A scored pose suggestion with a short, human-readable reason.
class PoseRecommendation {
  final TargetPose pose;
  final double score;
  final String reason;

  const PoseRecommendation({
    required this.pose,
    required this.score,
    required this.reason,
  });
}

/// Deterministic, explainable pose ranking.
///
/// The ranking combines the real on-device scene labels, the measured lighting
/// and a little variety bias. It never uses random values, so the same scene
/// always produces the same top recommendations.
class RecommendationService {
  const RecommendationService();

  List<PoseRecommendation> recommend({
    required SceneAnalysis scene,
    String? currentPoseId,
    int limit = 10,
  }) {
    final tags = scene.recommendationTags.toSet();
    final results = <PoseRecommendation>[];

    for (final pose in PoseLibrary.poses) {
      var score = 0.0;
      final matchedTags = <String>[];

      for (final tag in pose.sceneTags) {
        if (tags.contains(tag)) {
          score += 0.32;
          matchedTags.add(tag);
        }
      }

      // Direct category affinity.
      final category = pose.category.toLowerCase();
      switch (scene.kind) {
        case SceneKind.cafe:
          if (category.contains('café') || category.contains('seated')) {
            score += 1.1;
          }
        case SceneKind.street:
          if (category.contains('street') || category.contains('editorial')) {
            score += 1.2;
          }
        case SceneKind.garden:
          if (category.contains('playful') || category.contains('travel')) {
            score += 0.9;
          }
        case SceneKind.beach:
          if (category.contains('travel') || category.contains('playful')) {
            score += 1.0;
          }
        case SceneKind.mountain:
          if (category.contains('travel')) score += 1.15;
        case SceneKind.minimalWall:
          if (category.contains('editorial')) score += 1.1;
        case SceneKind.stairs:
          if (category.contains('seated') || category.contains('street')) {
            score += 1.25;
          }
        case SceneKind.indoor:
          if (category.contains('portrait') || category.contains('seated')) {
            score += 0.9;
          }
        case SceneKind.unknown:
          score += 0.15;
      }

      // Low light: avoid huge open poses that need more light, and lean on
      // compact portrait shapes.
      if (scene.stats.isLowLight || scene.stats.isDim) {
        if (pose.sceneTags.contains('lowlight')) score += 0.55;
        if (pose.horizontalExtent > 0.75) score -= 0.35;
      }
      if (scene.stats.isBright && pose.horizontalExtent > 0.7) {
        score += 0.18;
      }

      // Safety: prefer grounded poses around roads.
      if (scene.hazardDetected) {
        if (pose.isSeated) score += 0.4;
        if (pose.horizontalExtent > 0.9) score -= 0.5;
      }

      // Variety: gently push the current pose down the list.
      if (currentPoseId != null && pose.id == currentPoseId) {
        score -= 0.9;
      }

      // A tiny stable tie-breaker: shorter names read better in a carousel
      // and poses earlier in the library are the safest defaults.
      final index = PoseLibrary.poses.indexOf(pose);
      score += (PoseLibrary.poses.length - index) * 0.004;

      final clipped = score.clamp(0.0, 3.0);
      results.add(
        PoseRecommendation(
          pose: pose,
          score: clipped,
          reason: _reason(scene, pose, matchedTags),
        ),
      );
    }

    results.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.pose.name.compareTo(b.pose.name);
    });

    return results.take(limit).toList(growable: false);
  }

  String _reason(
    SceneAnalysis scene,
    TargetPose pose,
    List<String> matchedTags,
  ) {
    if (scene.hazardDetected && pose.isSeated) {
      return 'Grounded and safe for this spot';
    }
    if ((scene.stats.isLowLight || scene.stats.isDim) &&
        pose.sceneTags.contains('lowlight')) {
      return 'Works with this soft, low light';
    }
    switch (scene.kind) {
      case SceneKind.cafe:
        if (pose.category == 'Café' || pose.category == 'Seated') {
          return 'Made for café corners';
        }
      case SceneKind.street:
        if (pose.category == 'Street') return 'Reads well against architecture';
      case SceneKind.garden:
        if (pose.category == 'Playful') return 'Playful in greenery';
      case SceneKind.beach:
        if (pose.category == 'Travel') return 'Lovely with open water';
      case SceneKind.mountain:
        if (pose.category == 'Travel') return 'Wide enough for a big view';
      case SceneKind.minimalWall:
        if (pose.category == 'Editorial') return 'Clean line for a blank wall';
      case SceneKind.stairs:
        if (pose.isSeated) return 'Uses the steps naturally';
      case SceneKind.indoor:
        if (pose.category == 'Portrait') return 'Soft portrait shape';
      case SceneKind.unknown:
        break;
    }
    if (matchedTags.isNotEmpty) {
      return 'Matches the ${scene.kind.label.toLowerCase()} setting';
    }
    return 'A safe, flattering shape for this scene';
  }
}
