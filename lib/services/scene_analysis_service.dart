import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:http/http.dart' as http;

import '../models/scene_analysis.dart';

/// On-device scene labelling with ML Kit.
///
/// ML Kit returns a list of generic image labels ("Cafe", "Table", "Plant").
/// [SceneAnalysisService] converts those labels into the app's scene kinds and
/// recommendation tags. No network call is made here.
class SceneLabeler {
  ImageLabeler? _labeler;
  bool _unavailable = false;

  bool get available => !_unavailable;

  ImageLabeler? _getLabeler() {
    if (_unavailable) return null;
    try {
      return _labeler ??= ImageLabeler(
        options: ImageLabelerOptions(confidenceThreshold: 0.52),
      );
    } catch (error) {
      debugPrint('Scene labeler unavailable: $error');
      _unavailable = true;
      return null;
    }
  }

  /// Returns a list of lower-case labels, or `null` when the labeler is not
  /// available on this device.
  Future<List<String>?> labelsFor(InputImage image) async {
    final labeler = _getLabeler();
    if (labeler == null) return null;
    try {
      final labels = await labeler.processImage(image);
      return [
        for (final label in labels)
          if (label.label.trim().isNotEmpty) label.label.toLowerCase(),
      ];
    } catch (error) {
      debugPrint('Scene labelling failed: $error');
      return null;
    }
  }

  Future<void> dispose() async {
    try {
      await _labeler?.close();
    } catch (_) {}
    _labeler = null;
  }
}

/// Combines ML Kit labels with real per-frame lighting statistics.
class SceneAnalysisService {
  SceneAnalysisService._();

  static SceneAnalysis fromLabels({
    required List<String> labels,
    required FrameStats stats,
    bool cloud = false,
    String? note,
  }) {
    final kind = SceneLabelHeuristics.classify(labels);
    return SceneAnalysis(
      kind: kind,
      lighting: stats.lightingLabel,
      mood: SceneLabelHeuristics.moodFor(kind, stats),
      labels: labels,
      stats: stats,
      onDevice: true,
      fromCloud: cloud,
      hazardDetected: SceneLabelHeuristics.hasHazard(labels),
      analyzedAt: DateTime.now(),
      note: note,
    );
  }

  static SceneAnalysis lightingOnly(FrameStats stats) {
    final kind = SceneKind.unknown;
    return SceneAnalysis(
      kind: kind,
      lighting: stats.lightingLabel,
      mood: SceneLabelHeuristics.unknownMood(stats),
      labels: const [],
      stats: stats,
      onDevice: true,
      fromCloud: false,
      hazardDetected: false,
      analyzedAt: DateTime.now(),
      note: 'Lighting-only scene estimate',
    );
  }

  /// Merge a lighting update into an existing label-based analysis so the
  /// scene kind stays stable while the light changes as the user moves.
  static SceneAnalysis withStats(SceneAnalysis base, FrameStats stats) {
    return base.copyWith(
      stats: stats,
      lighting: stats.lightingLabel,
      analyzedAt: DateTime.now(),
    );
  }
}

/// Optional, disabled-by-default cloud vision refinement.
///
/// Configure at build time:
///
/// ```sh
/// flutter run \
///   --dart-define=POSEME_SCENE_ENDPOINT=https://your-server.example/scene \
///   --dart-define=POSEME_SCENE_TOKEN=...
/// ```
///
/// The endpoint receives `{ "image": "<base64 jpeg>", "lighting": {...} }` and
/// must return `{ "labels": ["cafe", "table"], "kind": "cafe" }`. The app never
/// sends photos automatically; the user has to tap "Refine scene" and the
/// setting has to be enabled.
class CloudSceneService {
  static const String endpoint = String.fromEnvironment(
    'POSEME_SCENE_ENDPOINT',
  );
  static const String token = String.fromEnvironment('POSEME_SCENE_TOKEN');

  bool get configured => endpoint.isNotEmpty;

  Future<SceneAnalysis?> analyzeJpeg({
    required Uint8List jpeg,
    required FrameStats stats,
  }) async {
    if (!configured) return null;
    try {
      final response = await http
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              if (token.isNotEmpty) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'image': base64Encode(jpeg),
              'lighting': {
                'brightness': stats.brightness,
                'warmth': stats.warmth,
                'colorfulness': stats.colorfulness,
              },
            }),
          )
          .timeout(const Duration(seconds: 14));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;

      final labels = <String>[
        for (final item in (decoded['labels'] as List? ?? const []))
          if (item is String && item.trim().isNotEmpty)
            item.trim().toLowerCase(),
      ];
      if (labels.isEmpty) return null;

      final kindName = decoded['kind'];
      SceneKind kind = SceneLabelHeuristics.classify(labels);
      if (kindName is String) {
        for (final candidate in SceneKind.values) {
          if (candidate.name == kindName) {
            kind = candidate;
            break;
          }
        }
      }
      return SceneAnalysis(
        kind: kind,
        lighting: stats.lightingLabel,
        mood: SceneLabelHeuristics.moodFor(kind, stats),
        labels: labels,
        stats: stats,
        onDevice: false,
        fromCloud: true,
        hazardDetected: SceneLabelHeuristics.hasHazard(labels),
        analyzedAt: DateTime.now(),
        note: 'Refined by the PoseMe scene service',
      );
    } catch (error) {
      debugPrint('Cloud scene analysis failed: $error');
      return null;
    }
  }
}
