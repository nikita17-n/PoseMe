import 'dart:math' as math;
import 'dart:ui';

import 'pose_landmark.dart';

/// Human-readable alignment state. This is an alignment indicator — never a
/// beauty or attractiveness score.
enum AlignmentStage {
  noPerson,
  adjusting,
  almostThere,
  lookingGood,
  ready,
}

extension AlignmentStageX on AlignmentStage {
  String get label {
    switch (this) {
      case AlignmentStage.noPerson:
        return 'Step into the frame';
      case AlignmentStage.adjusting:
        return 'Adjusting pose';
      case AlignmentStage.almostThere:
        return 'Almost there';
      case AlignmentStage.lookingGood:
        return 'Looking good';
      case AlignmentStage.ready:
        return 'Ready to capture';
    }
  }

  String get shortLabel {
    switch (this) {
      case AlignmentStage.noPerson:
        return 'No subject';
      case AlignmentStage.adjusting:
        return 'Adjusting';
      case AlignmentStage.almostThere:
        return 'Almost';
      case AlignmentStage.lookingGood:
        return 'Looking good';
      case AlignmentStage.ready:
        return 'Ready';
    }
  }
}

/// The output of the real-time alignment engine.
class AlignmentResult {
  final AlignmentStage stage;

  /// 0..1 alignment confidence. This is pose alignment only.
  final double score;
  final String instruction;
  final String? secondaryHint;
  final Set<PoseLandmarkType> highlight;
  final bool hasBody;
  final bool framingIssue;
  final DateTime evaluatedAt;
  final Map<PoseLandmarkType, double> partScores;

  const AlignmentResult({
    required this.stage,
    required this.score,
    required this.instruction,
    required this.highlight,
    required this.hasBody,
    required this.framingIssue,
    required this.evaluatedAt,
    this.secondaryHint,
    this.partScores = const {},
  });

  static AlignmentResult empty() => AlignmentResult(
    stage: AlignmentStage.noPerson,
    score: 0,
    instruction: 'Step into the frame',
    highlight: const {},
    hasBody: false,
    framingIssue: false,
    evaluatedAt: DateTime.now(),
  );

  AlignmentResult copyWith({
    AlignmentStage? stage,
    double? score,
    String? instruction,
    String? secondaryHint,
    Set<PoseLandmarkType>? highlight,
    bool? hasBody,
    bool? framingIssue,
    Map<PoseLandmarkType, double>? partScores,
  }) {
    return AlignmentResult(
      stage: stage ?? this.stage,
      score: score ?? this.score,
      instruction: instruction ?? this.instruction,
      secondaryHint: secondaryHint ?? this.secondaryHint,
      highlight: highlight ?? this.highlight,
      hasBody: hasBody ?? this.hasBody,
      framingIssue: framingIssue ?? this.framingIssue,
      evaluatedAt: evaluatedAt,
      partScores: partScores ?? this.partScores,
    );
  }
}

/// A small helper for angle and distance maths used by the alignment engine.
class PoseMath {
  PoseMath._();

  static double distance(Offset a, Offset b) => (a - b).distance;

  static double angleDeg(Offset from, Offset to) {
    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    return math.atan2(dy, dx) * 180 / math.pi;
  }

  static double angleDifference(double a, double b) {
    var diff = (a - b).abs() % 360;
    if (diff > 180) diff = 360 - diff;
    return diff;
  }

  static double vectorAngle(Offset v) {
    return math.atan2(v.dy, v.dx) * 180 / math.pi;
  }

  static double clamp01(double value) => value.clamp(0.0, 1.0);
}
