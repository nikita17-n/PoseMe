import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';

import '../models/pose_landmark.dart';
import '../models/target_pose.dart';
import '../theme/app_theme.dart';

/// The translucent, anatomically-proportioned target silhouette.
///
/// Limbs are drawn as tapered capsules and the torso as a curved body between
/// the shoulders and hips, so the overlay reads as a human body rather than a
/// stick figure. The whole shape uses one blush-pink translucent fill with a
/// slightly stronger rose edge, exactly as specified in the brand palette.
class PoseSilhouette extends StatelessWidget {
  final TargetFrame frame;
  final double opacity;
  final Set<PoseLandmarkType> highlight;
  final bool showFootprints;

  const PoseSilhouette({
    super.key,
    required this.frame,
    this.opacity = 0.30,
    this.highlight = const {},
    this.showFootprints = true,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: PoseSilhouettePainter(
          frame: frame,
          opacity: opacity,
          highlight: highlight,
          showFootprints: showFootprints,
        ),
      ),
    );
  }
}

class PoseSilhouettePainter extends CustomPainter {
  final TargetFrame frame;
  final double opacity;
  final Set<PoseLandmarkType> highlight;
  final bool showFootprints;

  PoseSilhouettePainter({
    required this.frame,
    this.opacity = 0.30,
    this.highlight = const {},
    this.showFootprints = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pose = frame.pose;
    final bodyHeight = frame.bodyHeightPx;
    if (bodyHeight <= 4) return;

    final clamped = opacity.clamp(0.0, 0.85);
    final fill = AppColors.blushPetal.withValues(alpha: clamped);
    final edge = AppColors.dustyRose.withValues(
      alpha: (clamped * 1.55).clamp(0.0, 0.9),
    );
    final highlightFill = AppColors.dustyRose.withValues(
      alpha: (clamped * 1.75).clamp(0.0, 0.95),
    );

    Offset? p(PoseLandmarkType type) {
      if (!pose.landmarks.containsKey(type)) return null;
      return frame.point(type);
    }

    final leftShoulder = p(PoseLandmarkType.leftShoulder);
    final rightShoulder = p(PoseLandmarkType.rightShoulder);
    final leftHip = p(PoseLandmarkType.leftHip);
    final rightHip = p(PoseLandmarkType.rightHip);
    if (leftShoulder == null ||
        rightShoulder == null ||
        leftHip == null ||
        rightHip == null) {
      return;
    }

    final shoulderMid = (leftShoulder + rightShoulder) / 2;
    final hipMid = (leftHip + rightHip) / 2;

    // ---- Torso ----------------------------------------------------------
    final torsoPath = Path()
      ..moveTo(leftShoulder.dx, leftShoulder.dy)
      ..cubicTo(
        leftShoulder.dx - bodyHeight * 0.018,
        leftShoulder.dy + bodyHeight * 0.10,
        leftHip.dx - bodyHeight * 0.026,
        leftHip.dy - bodyHeight * 0.09,
        leftHip.dx,
        leftHip.dy,
      )
      ..quadraticBezierTo(
        hipMid.dx,
        hipMid.dy + bodyHeight * 0.030,
        rightHip.dx,
        rightHip.dy,
      )
      ..cubicTo(
        rightHip.dx + bodyHeight * 0.026,
        rightHip.dy - bodyHeight * 0.09,
        rightShoulder.dx + bodyHeight * 0.018,
        rightShoulder.dy + bodyHeight * 0.10,
        rightShoulder.dx,
        rightShoulder.dy,
      )
      ..quadraticBezierTo(
        shoulderMid.dx,
        shoulderMid.dy - bodyHeight * 0.024,
        leftShoulder.dx,
        leftShoulder.dy,
      )
      ..close();

    // ---- Head and neck --------------------------------------------------
    final leftEar = p(PoseLandmarkType.leftEar);
    final rightEar = p(PoseLandmarkType.rightEar);
    final nose = p(PoseLandmarkType.nose);
    Offset headCenter = shoulderMid;
    double headRadius = pose.headRadius * bodyHeight;
    if (leftEar != null && rightEar != null) {
      headCenter = (leftEar + rightEar) / 2;
    } else if (nose != null) {
      headCenter = nose;
    }
    if (headRadius <= 0) headRadius = bodyHeight * 0.06;

    // ---- Body segments --------------------------------------------------
    final segments = <_Segment>[];
    final upperArmWidth = bodyHeight * 0.048;
    final forearmWidth = bodyHeight * 0.039;
    final thighWidth = bodyHeight * 0.070;
    final shinWidth = bodyHeight * 0.050;
    final footWidth = bodyHeight * 0.043;

    void addLimb(
      PoseLandmarkType from,
      PoseLandmarkType to,
      double width, {
      double endScale = 0.94,
    }) {
      final a = p(from);
      final b = p(to);
      if (a == null || b == null) return;
      segments.add(
        _Segment(
          a,
          b,
          width,
          toWidth: width * endScale,
          highlight: highlight.contains(from) || highlight.contains(to),
        ),
      );
    }

    addLimb(
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      upperArmWidth,
    );
    addLimb(
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
      forearmWidth,
      endScale: 0.78,
    );
    addLimb(
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      upperArmWidth,
    );
    addLimb(
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
      forearmWidth,
      endScale: 0.78,
    );
    addLimb(
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
      thighWidth,
      endScale: 0.80,
    );
    addLimb(
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.leftAnkle,
      shinWidth,
      endScale: 0.84,
    );
    addLimb(
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
      thighWidth,
      endScale: 0.80,
    );
    addLimb(
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.rightAnkle,
      shinWidth,
      endScale: 0.84,
    );
    addLimb(
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.leftFootIndex,
      footWidth,
      endScale: 0.7,
    );
    addLimb(
      PoseLandmarkType.rightAnkle,
      PoseLandmarkType.rightFootIndex,
      footWidth,
      endScale: 0.7,
    );

    // ---- Outline pass ---------------------------------------------------
    final outlineWidth = math.max(1.4, bodyHeight * 0.004);
    final edgePaint = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = outlineWidth * 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final edgeFill = Paint()
      ..color = edge
      ..style = PaintingStyle.fill;
    canvas.drawPath(torsoPath, edgePaint);
    canvas.drawLine(
      shoulderMid,
      headCenter,
      edgePaint..strokeWidth = bodyHeight * 0.052 + outlineWidth * 2.2,
    );
    for (final segment in segments) {
      _drawTapered(canvas, segment, edgeFill, extra: outlineWidth * 2.2);
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: headCenter,
        width: math.max(4, headRadius * 2.04),
        height: math.max(5, headRadius * 2.18),
      ),
      edgePaint..strokeWidth = outlineWidth * 2.2,
    );

    // ---- Fill pass ------------------------------------------------------
    final fillPaint = Paint()
      ..color = fill
      ..style = PaintingStyle.fill;
    canvas.drawPath(torsoPath, fillPaint);

    final neckPaint = Paint()
      ..color = fill
      ..style = PaintingStyle.stroke
      ..strokeWidth = bodyHeight * 0.052
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(shoulderMid, headCenter, neckPaint);

    for (final segment in segments) {
      _drawTapered(
        canvas,
        segment,
        Paint()
          ..color = segment.highlight ? highlightFill : fill
          ..style = PaintingStyle.fill,
      );
    }

    // Joints smooth the elbows, knees and ankles.
    final jointRadius = bodyHeight * 0.023;
    final jointPaint = Paint()..color = fill;
    for (final type in const [
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
    ]) {
      final point = p(type);
      if (point == null) continue;
      canvas.drawCircle(point, jointRadius, jointPaint);
    }

    final headPaint = Paint()..color = fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: headCenter,
        width: math.max(4, headRadius * 2.0),
        height: math.max(5, headRadius * 2.12),
      ),
      headPaint,
    );

    // ---- Footprints -----------------------------------------------------
    if (showFootprints) {
      final footprintPaint = Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.1, outlineWidth);
      for (final type in const [
        PoseLandmarkType.leftAnkle,
        PoseLandmarkType.rightAnkle,
      ]) {
        final point = p(type);
        if (point == null) continue;
        final rect = Rect.fromCenter(
          center: Offset(point.dx, point.dy + bodyHeight * 0.012),
          width: bodyHeight * 0.062,
          height: bodyHeight * 0.020,
        );
        _drawDashedOval(canvas, rect, footprintPaint);
      }
    }
  }

  void _drawTapered(
    Canvas canvas,
    _Segment segment,
    Paint paint, {
    double extra = 0,
  }) {
    final delta = segment.b - segment.a;
    final length = delta.distance;
    if (length < 0.5) return;
    final direction = delta / length;
    final normal = Offset(-direction.dy, direction.dx);
    final startHalf = segment.width / 2 + extra / 2;
    final endHalf = segment.toWidth / 2 + extra / 2;
    final path = Path()
      ..moveTo(
        segment.a.dx + normal.dx * startHalf,
        segment.a.dy + normal.dy * startHalf,
      )
      ..lineTo(
        segment.b.dx + normal.dx * endHalf,
        segment.b.dy + normal.dy * endHalf,
      )
      ..arcToPoint(
        Offset(
          segment.b.dx - normal.dx * endHalf,
          segment.b.dy - normal.dy * endHalf,
        ),
        radius: Radius.circular(endHalf),
        clockwise: true,
      )
      ..lineTo(
        segment.a.dx - normal.dx * startHalf,
        segment.a.dy - normal.dy * startHalf,
      )
      ..arcToPoint(
        Offset(
          segment.a.dx + normal.dx * startHalf,
          segment.a.dy + normal.dy * startHalf,
        ),
        radius: Radius.circular(startHalf),
        clockwise: true,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawDashedOval(Canvas canvas, Rect rect, Paint paint) {
    const segments = 14;
    const sweep = math.pi * 2 / segments;
    for (var i = 0; i < segments; i += 2) {
      canvas.drawArc(rect, i * sweep, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant PoseSilhouettePainter oldDelegate) {
    return oldDelegate.frame.pose.id != frame.pose.id ||
        oldDelegate.frame.placement.centerX != frame.placement.centerX ||
        oldDelegate.frame.placement.footY != frame.placement.footY ||
        oldDelegate.frame.placement.heightFraction !=
            frame.placement.heightFraction ||
        oldDelegate.frame.viewSize != frame.viewSize ||
        oldDelegate.frame.mirror != frame.mirror ||
        oldDelegate.opacity != opacity ||
        !setEquals(oldDelegate.highlight, highlight) ||
        oldDelegate.showFootprints != showFootprints;
  }
}

class _Segment {
  final Offset a;
  final Offset b;
  final double width;
  final double toWidth;
  final bool highlight;

  const _Segment(
    this.a,
    this.b,
    this.width, {
    required this.toWidth,
    required this.highlight,
  });
}

/// A small, fit-to-box target illustration used in the pose picker.
class PoseThumbnail extends StatelessWidget {
  final TargetPose pose;
  final Color color;
  final Color edgeColor;
  final bool selected;

  const PoseThumbnail({
    super.key,
    required this.pose,
    this.color = AppColors.blushPetal,
    this.edgeColor = AppColors.dustyRose,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 120,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 150,
        );
        final bodyHeight = math.min(
          size.height * 0.88,
          size.width * 0.88 / math.max(0.3, pose.horizontalExtent),
        );
        final frame = TargetFrame(
          pose: pose,
          placement: PosePlacement(
            centerX: 0.5,
            footY: 0.94,
            heightFraction: (bodyHeight / size.height).clamp(0.0, 1.0),
          ),
          viewSize: size,
          mirror: false,
        );
        return CustomPaint(
          painter: _PoseThumbPainter(
            frame: frame,
            color: selected ? edgeColor : color,
            edgeColor: edgeColor,
            selected: selected,
          ),
        );
      },
    );
  }
}

class _PoseThumbPainter extends CustomPainter {
  final TargetFrame frame;
  final Color color;
  final Color edgeColor;
  final bool selected;

  _PoseThumbPainter({
    required this.frame,
    required this.color,
    required this.edgeColor,
    required this.selected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bodyHeight = frame.bodyHeightPx;
    if (bodyHeight <= 2) return;
    final pose = frame.pose;
    Offset? p(PoseLandmarkType type) {
      if (!pose.landmarks.containsKey(type)) return null;
      return frame.point(type);
    }

    final leftShoulder = p(PoseLandmarkType.leftShoulder);
    final rightShoulder = p(PoseLandmarkType.rightShoulder);
    final leftHip = p(PoseLandmarkType.leftHip);
    final rightHip = p(PoseLandmarkType.rightHip);
    if (leftShoulder == null ||
        rightShoulder == null ||
        leftHip == null ||
        rightHip == null) {
      return;
    }
    final shoulderMid = (leftShoulder + rightShoulder) / 2;
    final hipMid = (leftHip + rightHip) / 2;
    final fill = Paint()..color = color.withValues(alpha: 0.72);
    final edge = Paint()
      ..color = edgeColor.withValues(alpha: selected ? 0.95 : 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 1.8 : 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final torso = Path()
      ..moveTo(leftShoulder.dx, leftShoulder.dy)
      ..quadraticBezierTo(
        leftHip.dx - bodyHeight * 0.03,
        (leftShoulder.dy + leftHip.dy) / 2,
        leftHip.dx,
        leftHip.dy,
      )
      ..quadraticBezierTo(
        hipMid.dx,
        hipMid.dy + bodyHeight * 0.04,
        rightHip.dx,
        rightHip.dy,
      )
      ..quadraticBezierTo(
        rightHip.dx + bodyHeight * 0.03,
        (rightShoulder.dy + rightHip.dy) / 2,
        rightShoulder.dx,
        rightShoulder.dy,
      )
      ..quadraticBezierTo(
        shoulderMid.dx,
        shoulderMid.dy - bodyHeight * 0.03,
        leftShoulder.dx,
        leftShoulder.dy,
      )
      ..close();
    canvas.drawPath(torso, fill);
    canvas.drawPath(torso, edge);

    final bones = <(PoseLandmarkType, PoseLandmarkType, double)>[
      (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow, 0.046),
      (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist, 0.036),
      (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow, 0.046),
      (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist, 0.036),
      (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee, 0.066),
      (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle, 0.048),
      (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee, 0.066),
      (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle, 0.048),
      (PoseLandmarkType.leftAnkle, PoseLandmarkType.leftFootIndex, 0.036),
      (PoseLandmarkType.rightAnkle, PoseLandmarkType.rightFootIndex, 0.036),
    ];
    for (final (from, to, width) in bones) {
      final a = p(from);
      final b = p(to);
      if (a == null || b == null) continue;
      final stroke = Paint()
        ..color = color.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, bodyHeight * width)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a, b, stroke);
    }

    final leftEar = p(PoseLandmarkType.leftEar);
    final rightEar = p(PoseLandmarkType.rightEar);
    final nose = p(PoseLandmarkType.nose);
    final headCenter = (leftEar != null && rightEar != null)
        ? (leftEar + rightEar) / 2
        : (nose ?? shoulderMid);
    final headRadius = math.max(2.4, pose.headRadius * bodyHeight);
    final headRect = Rect.fromCenter(
      center: headCenter,
      width: headRadius * 2,
      height: headRadius * 2.14,
    );
    canvas.drawOval(headRect, fill);
    canvas.drawOval(headRect, edge);

    final neck = Paint()
      ..color = color.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, bodyHeight * 0.05)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(shoulderMid, headCenter, neck);

    final ground = Paint()
      ..color = edgeColor.withValues(alpha: 0.35)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final leftAnkle = p(PoseLandmarkType.leftAnkle);
    final rightAnkle = p(PoseLandmarkType.rightAnkle);
    if (leftAnkle != null && rightAnkle != null) {
      final y = math.max(leftAnkle.dy, rightAnkle.dy) + bodyHeight * 0.03;
      canvas.drawLine(
        Offset(size.width * 0.22, y),
        Offset(size.width * 0.78, y),
        ground,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PoseThumbPainter oldDelegate) {
    return oldDelegate.frame.pose.id != frame.pose.id ||
        oldDelegate.frame.viewSize != frame.viewSize ||
        oldDelegate.color != color ||
        oldDelegate.edgeColor != edgeColor ||
        oldDelegate.selected != selected;
  }
}
