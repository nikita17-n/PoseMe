import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';

import '../models/live_pose.dart';
import '../models/pose_landmark.dart';
import '../theme/app_theme.dart';

/// Draws the real ML Kit skeleton over the camera preview.
///
/// Only the body bones are drawn — the face landmarks are too jittery at
/// preview scale and add no useful alignment information. Joints that the
/// alignment engine wants adjusted are ringed in rose so guidance is visible
/// without reading the text.
class LivePoseOverlay extends StatelessWidget {
  final LivePose? pose;
  final Set<PoseLandmarkType> highlight;

  const LivePoseOverlay({
    super.key,
    required this.pose,
    this.highlight = const {},
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: LivePoseOverlayPainter(pose: pose, highlight: highlight),
      ),
    );
  }
}

class LivePoseOverlayPainter extends CustomPainter {
  final LivePose? pose;
  final Set<PoseLandmarkType> highlight;

  LivePoseOverlayPainter({required this.pose, this.highlight = const {}});

  static const _bones = <(PoseLandmarkType, PoseLandmarkType)>[
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
    (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
    (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
    (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),
    (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
    (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
    (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
    (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
    (PoseLandmarkType.leftAnkle, PoseLandmarkType.leftFootIndex),
    (PoseLandmarkType.rightAnkle, PoseLandmarkType.rightFootIndex),
    (PoseLandmarkType.nose, PoseLandmarkType.leftShoulder),
    (PoseLandmarkType.nose, PoseLandmarkType.rightShoulder),
  ];

  static const _joints = <PoseLandmarkType>[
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
    PoseLandmarkType.nose,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final live = pose;
    if (live == null || !live.hasBody) return;

    const threshold = 0.34;
    final shadow = Paint()
      ..color = AppColors.espressoBrown.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    final bone = Paint()
      ..color = AppColors.white.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    final alert = Paint()
      ..color = AppColors.dustyRose.withValues(alpha: 0.96)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    for (final (from, to) in _bones) {
      final a = live.point(from, threshold: threshold);
      final b = live.point(to, threshold: threshold);
      if (a == null || b == null) continue;
      final isAlert = highlight.contains(from) || highlight.contains(to);
      canvas.drawLine(a, b, shadow);
      canvas.drawLine(a, b, isAlert ? alert : bone);
    }

    final jointFill = Paint()..color = AppColors.white;
    final jointRing = Paint()
      ..color = AppColors.dustyRose
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final jointShadow = Paint()
      ..color = AppColors.espressoBrown.withValues(alpha: 0.22);

    for (final type in _joints) {
      final point = live.point(type, threshold: threshold);
      if (point == null) continue;
      final radius = type == PoseLandmarkType.nose ? 3.0 : 3.6;
      canvas.drawCircle(point, radius + 1.4, jointShadow);
      canvas.drawCircle(point, radius, jointFill);
      if (highlight.contains(type)) {
        canvas.drawCircle(point, radius + 4.2, jointRing);
      }
    }

    // A soft halo around the shoulders communicates "the tracker sees you".
    final left = live.point(PoseLandmarkType.leftShoulder, threshold: threshold);
    final right = live.point(
      PoseLandmarkType.rightShoulder,
      threshold: threshold,
    );
    if (left != null && right != null) {
      final center = (left + right) / 2;
      final radius = math.max(18.0, (left - right).distance * 0.9);
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = AppColors.blushPetal.withValues(alpha: 0.06),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LivePoseOverlayPainter oldDelegate) {
    return oldDelegate.pose != pose ||
        !setEquals(oldDelegate.highlight, highlight);
  }
}
