import 'dart:math' as math;
import 'dart:ui';

import 'pose_landmark.dart';

/// A validated target pose from the on-device pose library.
///
/// [landmarks] are normalised to a canonical body box: y = 0 at the top of the
/// head, y = 1 at the soles of the feet, x = 0.5 through the body centre.
class TargetPose {
  final String id;
  final String name;
  final String category;
  final String mood;
  final String description;
  final String handGuidance;
  final String legGuidance;
  final String framingInstruction;
  final List<String> instructions;
  final List<String> sceneTags;
  final Map<PoseLandmarkType, Offset> landmarks;

  /// Fraction of the preview height the target should occupy.
  final double heightFraction;

  /// A small composition offset applied to the safe target position.
  final double compositionOffset;

  /// Sitting / kneeling poses use a shorter target so they do not float.
  final bool isSeated;

  /// Width of the pose in body-height units (arms included). Used to keep wide
  /// poses inside a narrow phone preview.
  final double horizontalExtent;

  /// Head radius in body-height units. Used by the silhouette renderer.
  final double headRadius;

  const TargetPose({
    required this.id,
    required this.name,
    required this.category,
    required this.mood,
    required this.description,
    required this.handGuidance,
    required this.legGuidance,
    required this.framingInstruction,
    required this.instructions,
    required this.sceneTags,
    required this.landmarks,
    required this.heightFraction,
    required this.compositionOffset,
    required this.isSeated,
    required this.horizontalExtent,
    required this.headRadius,
  });

  Offset? point(PoseLandmarkType type) => landmarks[type];

  Set<PoseLandmarkType> get missingRequired {
    const required = [
      PoseLandmarkType.nose,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];
    return {
      for (final type in required)
        if (!landmarks.containsKey(type)) type,
    };
  }
}

/// Where the target body should be placed in the camera preview.
class PosePlacement {
  /// Horizontal body centre, normalised to preview width.
  final double centerX;

  /// Bottom of the feet, normalised to preview height.
  final double footY;

  /// Body height as a fraction of preview height.
  final double heightFraction;

  const PosePlacement({
    required this.centerX,
    required this.footY,
    required this.heightFraction,
  });

  PosePlacement copyWith({
    double? centerX,
    double? footY,
    double? heightFraction,
  }) {
    return PosePlacement(
      centerX: centerX ?? this.centerX,
      footY: footY ?? this.footY,
      heightFraction: heightFraction ?? this.heightFraction,
    );
  }

  static PosePlacement lerp(PosePlacement a, PosePlacement b, double t) {
    return PosePlacement(
      centerX: a.centerX + (b.centerX - a.centerX) * t,
      footY: a.footY + (b.footY - a.footY) * t,
      heightFraction:
          a.heightFraction + (b.heightFraction - a.heightFraction) * t,
    );
  }
}

/// Resolved target pose geometry in screen pixels.
class TargetFrame {
  final TargetPose pose;
  final PosePlacement placement;
  final Size viewSize;
  final bool mirror;

  const TargetFrame({
    required this.pose,
    required this.placement,
    required this.viewSize,
    required this.mirror,
  });

  double get bodyHeightPx => placement.heightFraction * viewSize.height;

  Offset point(PoseLandmarkType type) {
    final raw = pose.point(type);
    if (raw == null) return Offset.zero;
    return _map(raw);
  }

  /// A target landmark in the pose's normalised body space, mirrored when the
  /// target is drawn mirrored (front camera). The alignment engine compares
  /// live landmarks in preview space, so it must use this instead of
  /// `pose.point` to stay in the same coordinate system as the overlay.
  Offset? normalizedPoint(PoseLandmarkType type) {
    final raw = pose.point(type);
    if (raw == null) return null;
    if (!mirror) return raw;
    return Offset(1 - raw.dx, raw.dy);
  }

  Offset _map(Offset raw) {
    final bodyHeight = bodyHeightPx;
    var dx = (raw.dx - 0.5) * bodyHeight;
    if (mirror) dx = -dx;
    final x = placement.centerX * viewSize.width + dx;
    final y = placement.footY * viewSize.height - (1.0 - raw.dy) * bodyHeight;
    return Offset(x, y);
  }

  Offset get hipCenter =>
      (point(PoseLandmarkType.leftHip) + point(PoseLandmarkType.rightHip)) / 2;

  Offset get footCenter =>
      (point(PoseLandmarkType.leftAnkle) + point(PoseLandmarkType.rightAnkle)) /
      2;

  Rect get bounds {
    final points = [
      for (final landmark in pose.landmarks.values) _map(landmark),
    ];
    if (points.isEmpty) return Rect.zero;
    var left = points.first.dx;
    var top = points.first.dy;
    var right = points.first.dx;
    var bottom = points.first.dy;
    for (final p in points.skip(1)) {
      left = math.min(left, p.dx);
      top = math.min(top, p.dy);
      right = math.max(right, p.dx);
      bottom = math.max(bottom, p.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Side-by-side target feet are useful for drawing footprint hints.
  List<Offset> get footprintPoints {
    final left = point(PoseLandmarkType.leftAnkle);
    final right = point(PoseLandmarkType.rightAnkle);
    final groundY = math.max(left.dy, right.dy) + bodyHeightPx * 0.012;
    return [Offset(left.dx, groundY), Offset(right.dx, groundY)];
  }
}
