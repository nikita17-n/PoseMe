import 'dart:math' as math;

/// Environment categories understood by the scene layer.
enum SceneKind {
  cafe,
  street,
  garden,
  beach,
  mountain,
  minimalWall,
  stairs,
  indoor,
  unknown,
}

extension SceneKindX on SceneKind {
  String get label {
    switch (this) {
      case SceneKind.cafe:
        return 'Café corner';
      case SceneKind.street:
        return 'Street & architecture';
      case SceneKind.garden:
        return 'Garden & greenery';
      case SceneKind.beach:
        return 'Beach & water';
      case SceneKind.mountain:
        return 'Mountain landscape';
      case SceneKind.minimalWall:
        return 'Minimal wall';
      case SceneKind.stairs:
        return 'Stairs & steps';
      case SceneKind.indoor:
        return 'Indoor space';
      case SceneKind.unknown:
        return 'Versatile setting';
    }
  }

  List<String> get tags {
    switch (this) {
      case SceneKind.cafe:
        return ['cafe', 'restaurant', 'indoor', 'table', 'candid'];
      case SceneKind.street:
        return ['street', 'urban', 'architecture', 'outdoor', 'walking'];
      case SceneKind.garden:
        return ['garden', 'park', 'nature', 'outdoor', 'playful'];
      case SceneKind.beach:
        return ['beach', 'water', 'outdoor', 'natural', 'airy'];
      case SceneKind.mountain:
        return ['mountain', 'nature', 'outdoor', 'travel', 'editorial'];
      case SceneKind.minimalWall:
        return ['wall', 'minimal', 'indoor', 'editorial', 'portrait'];
      case SceneKind.stairs:
        return ['stairs', 'urban', 'seated', 'editorial'];
      case SceneKind.indoor:
        return ['indoor', 'room', 'portrait', 'candid'];
      case SceneKind.unknown:
        return ['versatile', 'portrait', 'natural', 'aesthetic'];
    }
  }

  /// A rule-of-thirds placement that leaves breathing room in most photos.
  double get preferredCenterX {
    switch (this) {
      case SceneKind.cafe:
        return 0.565;
      case SceneKind.street:
        return 0.44;
      case SceneKind.garden:
        return 0.475;
      case SceneKind.beach:
        return 0.56;
      case SceneKind.mountain:
        return 0.445;
      case SceneKind.minimalWall:
        return 0.5;
      case SceneKind.stairs:
        return 0.55;
      case SceneKind.indoor:
        return 0.5;
      case SceneKind.unknown:
        return 0.5;
    }
  }
}

/// Cheap per-frame lighting statistics computed from the camera stream.
class FrameStats {
  final double brightness; // 0..1
  final double warmth; // -1 (cool) .. 1 (warm)
  final double colorfulness; // 0..1
  final double leftBrightness;
  final double rightBrightness;
  final DateTime capturedAt;

  const FrameStats({
    required this.brightness,
    required this.warmth,
    required this.colorfulness,
    required this.leftBrightness,
    required this.rightBrightness,
    required this.capturedAt,
  });

  static FrameStats neutral() => FrameStats(
    brightness: 0.5,
    warmth: 0,
    colorfulness: 0.2,
    leftBrightness: 0.5,
    rightBrightness: 0.5,
    capturedAt: DateTime.now(),
  );

  bool get isLowLight => brightness < 0.2;
  bool get isDim => brightness < 0.32;
  bool get isBright => brightness > 0.78;
  bool get isWarm => warmth > 0.08;
  bool get isCool => warmth < -0.08;

  /// -1 means the left side is brighter; +1 means the right side is brighter.
  double get lightBias {
    final delta = rightBrightness - leftBrightness;
    return (delta * 8).clamp(-1.0, 1.0);
  }

  String get lightingLabel {
    if (isLowLight) return 'Low light';
    if (isDim) return 'Soft, low light';
    if (isBright && isWarm) return 'Warm golden light';
    if (isBright) return 'Bright natural light';
    if (isWarm) return 'Warm window light';
    if (isCool) return 'Cool, even light';
    return 'Soft natural light';
  }

  FrameStats blend(FrameStats newer, {double amount = 0.28}) {
    double mix(double a, double b) => a + (b - a) * amount;
    return FrameStats(
      brightness: mix(brightness, newer.brightness),
      warmth: mix(warmth, newer.warmth),
      colorfulness: mix(colorfulness, newer.colorfulness),
      leftBrightness: mix(leftBrightness, newer.leftBrightness),
      rightBrightness: mix(rightBrightness, newer.rightBrightness),
      capturedAt: newer.capturedAt,
    );
  }
}

/// Structured scene understanding, valid whether it came from the on-device
/// labeler, the optional backend vision model, or lighting-only fallback.
class SceneAnalysis {
  final SceneKind kind;
  final String lighting;
  final String mood;
  final List<String> labels;
  final FrameStats stats;
  final bool onDevice;
  final bool fromCloud;
  final bool hazardDetected;
  final DateTime analyzedAt;
  final String? note;

  const SceneAnalysis({
    required this.kind,
    required this.lighting,
    required this.mood,
    required this.labels,
    required this.stats,
    required this.onDevice,
    required this.fromCloud,
    required this.hazardDetected,
    required this.analyzedAt,
    this.note,
  });

  String get summary => '${kind.label} · $lighting';

  String get poseMood {
    if (hazardDetected) return 'Safe, grounded poses';
    switch (kind) {
      case SceneKind.cafe:
        return 'Relaxed, candid';
      case SceneKind.street:
        return 'Editorial street style';
      case SceneKind.garden:
        return 'Soft & playful';
      case SceneKind.beach:
        return 'Airy & natural';
      case SceneKind.mountain:
        return 'Wanderlust';
      case SceneKind.minimalWall:
        return 'Clean editorial';
      case SceneKind.stairs:
        return 'Grounded & architectural';
      case SceneKind.indoor:
        return 'Soft portrait';
      case SceneKind.unknown:
        return 'Versatile & natural';
    }
  }

  List<String> get recommendationTags {
    final tags = <String>[...kind.tags];
    if (stats.isLowLight || stats.isDim) tags.add('lowlight');
    if (stats.isBright) tags.add('bright');
    if (stats.isWarm) tags.add('warm');
    if (hazardDetected) tags.add('safe');
    return tags;
  }

  double get preferredCenterX {
    // Nudge the composition slightly towards the quieter (darker) side so the
    // subject has room towards the key light.
    final bias = stats.lightBias;
    final nudge = bias.abs() > 0.35 ? -bias * 0.035 : 0.0;
    return (kind.preferredCenterX + nudge).clamp(0.34, 0.66);
  }

  bool get hasGroundPlane => kind != SceneKind.unknown || stats.brightness > 0.1;

  SceneAnalysis copyWith({
    SceneKind? kind,
    String? lighting,
    FrameStats? stats,
    bool? onDevice,
    bool? fromCloud,
    bool? hazardDetected,
    DateTime? analyzedAt,
    String? note,
  }) {
    return SceneAnalysis(
      kind: kind ?? this.kind,
      lighting: lighting ?? this.lighting,
      mood: mood,
      labels: labels,
      stats: stats ?? this.stats,
      onDevice: onDevice ?? this.onDevice,
      fromCloud: fromCloud ?? this.fromCloud,
      hazardDetected: hazardDetected ?? this.hazardDetected,
      analyzedAt: analyzedAt ?? this.analyzedAt,
      note: note ?? this.note,
    );
  }
}

/// Utility that converts label confidence into a stable scene decision.
class SceneLabelHeuristics {
  SceneLabelHeuristics._();

  static const Map<SceneKind, List<String>> _keywords = {
    SceneKind.cafe: [
      'cafe',
      'coffee',
      'restaurant',
      'bakery',
      'bar',
      'food',
      'table',
      'chair',
      'menu',
      'dining',
      'kitchen',
    ],
    SceneKind.street: [
      'street',
      'road',
      'sidewalk',
      'building',
      'architecture',
      'city',
      'urban',
      'skyline',
      'alley',
      'facade',
      'traffic',
      'bridge',
    ],
    SceneKind.garden: [
      'garden',
      'park',
      'plant',
      'flower',
      'tree',
      'grass',
      'nature',
      'leaf',
      'forest',
      'botanical',
      'meadow',
    ],
    SceneKind.beach: [
      'beach',
      'sand',
      'sea',
      'ocean',
      'coast',
      'shore',
      'wave',
      'water',
      'island',
    ],
    SceneKind.mountain: [
      'mountain',
      'hill',
      'valley',
      'cliff',
      'landscape',
      'snow',
      'hiking',
      'trail',
    ],
    SceneKind.minimalWall: [
      'wall',
      'brick',
      'concrete',
      'minimal',
      'interior design',
      'room',
      'ceiling',
      'floor',
    ],
    SceneKind.stairs: [
      'stairs',
      'staircase',
      'steps',
      'railing',
      'handrail',
      'ladder',
    ],
    SceneKind.indoor: [
      'indoor',
      'indoors',
      'house',
      'home',
      'living room',
      'bedroom',
      'furniture',
      'couch',
      'sofa',
      'window',
      'curtain',
      'office',
      'interior',
    ],
  };

  static const Set<String> _hazards = {
    'road',
    'traffic',
    'vehicle',
    'car',
    'truck',
    'motorcycle',
    'cliff',
    'ledge',
    'edge',
    'construction',
  };

  static SceneKind classify(List<String> labels) {
    var bestKind = SceneKind.unknown;
    var bestScore = 0.0;
    for (final entry in _keywords.entries) {
      var score = 0.0;
      for (final label in labels) {
        final normalised = label.toLowerCase();
        for (final keyword in entry.value) {
          if (normalised == keyword) {
            score += 1.0;
          } else if (normalised.contains(keyword)) {
            score += 0.55;
          }
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestKind = entry.key;
      }
    }
    if (bestScore < 0.5) return SceneKind.unknown;
    return bestKind;
  }

  static bool hasHazard(List<String> labels) {
    for (final label in labels) {
      final normalised = label.toLowerCase();
      for (final hazard in _hazards) {
        if (normalised == hazard || normalised.contains(hazard)) {
          return true;
        }
      }
    }
    return false;
  }

  static String moodFor(SceneKind kind, FrameStats stats) {
    if (stats.isLowLight) return 'Quiet & moody';
    if (stats.isWarm) return 'Warm, golden';
    switch (kind) {
      case SceneKind.cafe:
        return 'Soft & candid';
      case SceneKind.street:
        return 'Editorial & candid';
      case SceneKind.garden:
        return 'Fresh & romantic';
      case SceneKind.beach:
        return 'Airy & relaxed';
      case SceneKind.mountain:
        return 'Wide & natural';
      case SceneKind.minimalWall:
        return 'Clean & editorial';
      case SceneKind.stairs:
        return 'Architectural';
      case SceneKind.indoor:
        return 'Intimate & soft';
      case SceneKind.unknown:
        return 'Relaxed & natural';
    }
  }

  /// A deterministic fallback mood used when the labeler is unavailable.
  static String unknownMood(FrameStats stats) {
    final warm = stats.isWarm;
    final low = stats.isLowLight;
    if (low) return 'Moody, low light';
    if (warm) return 'Warm and natural';
    return 'Soft and versatile';
  }

  static double directionalLight(FrameStats stats) {
    return math.max(-1, math.min(1, stats.lightBias));
  }
}
