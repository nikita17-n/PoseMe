import 'dart:ui';

import 'pose_landmark.dart';

/// A single landmark produced by the live on-device pose tracker.
///
/// Positions are normalised to the camera preview surface (0..1) after the
/// camera rotation, preview crop and front-camera mirroring have been applied.
class PoseJoint {
  final Offset position;
  final double confidence;

  const PoseJoint({required this.position, required this.confidence});
}

/// One live pose frame from ML Kit.
class LivePose {
  final Map<PoseLandmarkType, PoseJoint> joints;
  final DateTime capturedAt;

  const LivePose({required this.joints, required this.capturedAt});

  factory LivePose.empty() => LivePose(
    joints: const {},
    capturedAt: DateTime.now(),
  );

  bool get hasBody =>
      _joint(PoseLandmarkType.leftShoulder) != null &&
      _joint(PoseLandmarkType.rightShoulder) != null &&
      _joint(PoseLandmarkType.leftHip) != null &&
      _joint(PoseLandmarkType.rightHip) != null;

  PoseJoint? _joint(PoseLandmarkType type) {
    final joint = joints[type];
    if (joint == null || joint.confidence < 0.3) return null;
    return joint;
  }

  PoseJoint? operator [](PoseLandmarkType type) => joints[type];

  bool isVisible(PoseLandmarkType type, {double threshold = 0.3}) {
    final joint = joints[type];
    return joint != null && joint.confidence >= threshold;
  }

  Offset? point(PoseLandmarkType type, {double threshold = 0.3}) {
    final joint = joints[type];
    if (joint == null || joint.confidence < threshold) return null;
    return joint.position;
  }

  Offset? midpoint(PoseLandmarkType a, PoseLandmarkType b) {
    final pa = point(a);
    final pb = point(b);
    if (pa == null || pb == null) return null;
    return Offset((pa.dx + pb.dx) / 2, (pa.dy + pb.dy) / 2);
  }

  /// Average confidence over the major body joints.
  double get bodyConfidence {
    const important = [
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
    var total = 0.0;
    var count = 0;
    for (final type in important) {
      final joint = joints[type];
      if (joint != null) {
        total += joint.confidence;
        count++;
      }
    }
    return count == 0 ? 0 : total / count;
  }
}
