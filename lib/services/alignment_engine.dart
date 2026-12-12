import 'dart:math' as math;
import 'dart:ui';

import '../models/alignment.dart';
import '../models/live_pose.dart';
import '../models/pose_landmark.dart';
import '../models/target_pose.dart';

/// Real pose-alignment engine.
///
/// This is a *pose alignment* score, not a beauty score. It compares joint
/// angles and relative joint positions in torso units, so it is independent of
/// body size, camera distance and whether the user is standing or seated.
class AlignmentEngine {
  const AlignmentEngine();

  static const _minConfidence = 0.32;

  AlignmentResult evaluate({
    required LivePose? live,
    required TargetFrame target,
    AlignmentResult? previous,
    double sensitivity = 0.6,
  }) {
    final now = DateTime.now();
    if (live == null || !live.hasBody) {
      return AlignmentResult(
        stage: AlignmentStage.noPerson,
        score: 0,
        instruction: 'Step into the frame',
        secondaryHint: 'Try to keep your head and shoulders inside the outline.',
        highlight: const {},
        hasBody: false,
        framingIssue: false,
        evaluatedAt: now,
      );
    }

    final leftShoulder = _point(live, PoseLandmarkType.leftShoulder);
    final rightShoulder = _point(live, PoseLandmarkType.rightShoulder);
    final leftHip = _point(live, PoseLandmarkType.leftHip);
    final rightHip = _point(live, PoseLandmarkType.rightHip);
    if (leftShoulder == null ||
        rightShoulder == null ||
        leftHip == null ||
        rightHip == null) {
      return AlignmentResult(
        stage: AlignmentStage.noPerson,
        score: 0,
        instruction: 'Step into the frame',
        secondaryHint: 'Make sure your shoulders and hips are visible.',
        highlight: const {},
        hasBody: false,
        framingIssue: false,
        evaluatedAt: now,
      );
    }

    final liveShoulderMid = (leftShoulder + rightShoulder) / 2;
    final liveHipMid = (leftHip + rightHip) / 2;
    final liveTorso = (liveHipMid - liveShoulderMid).distance;
    if (liveTorso < 10) {
      return AlignmentResult(
        stage: AlignmentStage.noPerson,
        score: 0,
        instruction: 'Step a little closer',
        secondaryHint: 'I can barely see your torso.',
        highlight: const {},
        hasBody: false,
        framingIssue: true,
        evaluatedAt: now,
      );
    }

    final targetLeftHip = target.normalizedPoint(PoseLandmarkType.leftHip)!;
    final targetRightHip = target.normalizedPoint(PoseLandmarkType.rightHip)!;
    final targetLeftShoulder =
        target.normalizedPoint(PoseLandmarkType.leftShoulder)!;
    final targetRightShoulder =
        target.normalizedPoint(PoseLandmarkType.rightShoulder)!;
    final targetHipMid = (targetLeftHip + targetRightHip) / 2;
    final targetShoulderMid = (targetLeftShoulder + targetRightShoulder) / 2;
    final targetTorso = (targetHipMid - targetShoulderMid).distance;
    if (targetTorso < 0.05) {
      return AlignmentResult.empty();
    }

    // Convert live pixels into target torso units, anchored at the hips.
    Offset liveNorm(Offset point) =>
        (point - liveHipMid) / liveTorso * targetTorso + targetHipMid;

    double weighted = 0;
    double weightSum = 0;
    final partScores = <PoseLandmarkType, double>{};

    void addScore(double score, double weight) {
      weighted += score.clamp(0.0, 1.0) * weight;
      weightSum += weight;
    }

    // --- Torso and shoulder line -------------------------------------------
    final targetTorsoAngle = PoseMath.vectorAngle(targetHipMid - targetShoulderMid);
    final liveTorsoAngle =
        PoseMath.vectorAngle(liveNorm(liveHipMid) - liveNorm(liveShoulderMid));
    addScore(
      _angleScore(targetTorsoAngle, liveTorsoAngle, 30),
      1.35,
    );

    final targetShoulderAngle =
        PoseMath.vectorAngle(targetLeftShoulder - targetRightShoulder);
    final liveShoulderAngle = PoseMath.vectorAngle(
      liveNorm(leftShoulder) - liveNorm(rightShoulder),
    );
    addScore(_angleScore(targetShoulderAngle, liveShoulderAngle, 22), 0.55);

    // --- Head --------------------------------------------------------------
    final targetNose = target.normalizedPoint(PoseLandmarkType.nose);
    final liveNose = _point(live, PoseLandmarkType.nose);
    if (targetNose != null && liveNose != null) {
      final targetHead = PoseMath.vectorAngle(targetNose - targetShoulderMid);
      final liveHead = PoseMath.vectorAngle(
        liveNorm(liveNose) - liveNorm(liveShoulderMid),
      );
      addScore(_angleScore(targetHead, liveHead, 38), 0.45);
      final positionScore = _positionScore(
        targetNose - targetShoulderMid,
        liveNorm(liveNose) - targetShoulderMid,
        0.45,
      );
      addScore(positionScore, 0.35);
      partScores[PoseLandmarkType.nose] = positionScore;
    }

    // --- Arms --------------------------------------------------------------
    for (final side in _sides) {
      final shoulderType = side.shoulder;
      final elbowType = side.elbow;
      final wristType = side.wrist;
      final targetShoulder = target.normalizedPoint(shoulderType);
      final targetElbow = target.normalizedPoint(elbowType);
      final targetWrist = target.normalizedPoint(wristType);
      final liveShoulder = _point(live, shoulderType);
      final liveElbow = _point(live, elbowType);
      final liveWrist = _point(live, wristType);
      if (targetShoulder == null ||
          targetElbow == null ||
          targetWrist == null ||
          liveShoulder == null ||
          liveElbow == null ||
          liveWrist == null) {
        continue;
      }

      final targetUpper = PoseMath.vectorAngle(targetElbow - targetShoulder);
      final liveUpper = PoseMath.vectorAngle(
        liveNorm(liveElbow) - liveNorm(liveShoulder),
      );
      final upperScore = _angleScore(targetUpper, liveUpper, 72);
      addScore(upperScore, 1.0);

      final targetFore = PoseMath.vectorAngle(targetWrist - targetElbow);
      final liveFore = PoseMath.vectorAngle(
        liveNorm(liveWrist) - liveNorm(liveElbow),
      );
      final foreScore = _angleScore(targetFore, liveFore, 88);
      addScore(foreScore, 0.8);

      final wristPosition = _positionScore(
        targetWrist - targetHipMid,
        liveNorm(liveWrist) - targetHipMid,
        0.85,
      );
      addScore(wristPosition, 1.05);
      partScores[wristType] = math.min(upperScore, wristPosition * 1.05);
      partScores[elbowType] = math.min(upperScore, foreScore);
    }

    // --- Legs --------------------------------------------------------------
    var legsVisible = true;
    for (final side in _legSides) {
      final hipType = side.hip;
      final kneeType = side.knee;
      final ankleType = side.ankle;
      final targetHip = target.normalizedPoint(hipType);
      final targetKnee = target.normalizedPoint(kneeType);
      final targetAnkle = target.normalizedPoint(ankleType);
      final liveHip = _point(live, hipType);
      final liveKnee = _point(live, kneeType);
      final liveAnkle = _point(live, ankleType);
      if (liveKnee == null || liveAnkle == null) {
        legsVisible = false;
      }
      if (targetHip == null ||
          targetKnee == null ||
          targetAnkle == null ||
          liveHip == null ||
          liveKnee == null ||
          liveAnkle == null) {
        continue;
      }

      final targetThigh = PoseMath.vectorAngle(targetKnee - targetHip);
      final liveThigh = PoseMath.vectorAngle(
        liveNorm(liveKnee) - liveNorm(liveHip),
      );
      final thighScore = _angleScore(targetThigh, liveThigh, 68);
      addScore(thighScore, 0.9);

      final targetShin = PoseMath.vectorAngle(targetAnkle - targetKnee);
      final liveShin = PoseMath.vectorAngle(
        liveNorm(liveAnkle) - liveNorm(liveKnee),
      );
      final shinScore = _angleScore(targetShin, liveShin, 78);
      addScore(shinScore, 0.7);

      final anklePosition = _positionScore(
        targetAnkle - targetHipMid,
        liveNorm(liveAnkle) - targetHipMid,
        0.95,
      );
      addScore(anklePosition, 0.8);
      partScores[kneeType] = math.min(thighScore, shinScore);
      partScores[ankleType] = anklePosition;
    }

    // --- Framing -----------------------------------------------------------
    final liveBodyHeight = liveTorso / 0.28;
    final targetHeight = target.bodyHeightPx;
    final heightRatio = targetHeight > 1 ? liveBodyHeight / targetHeight : 1.0;
    final centerOffset =
        (liveHipMid.dx - target.hipCenter.dx) / math.max(1, target.viewSize.width);
    final verticalOffset =
        (liveHipMid.dy - target.hipCenter.dy) / math.max(1, target.viewSize.height);
    final tooFar = heightRatio < 0.80;
    final tooClose = heightRatio > 1.22;
    final offCenter = centerOffset.abs() > 0.13;
    final offVertical = verticalOffset.abs() > 0.13;
    final framingIssue = tooFar || tooClose || offCenter || offVertical;

    var score = weightSum == 0 ? 0.0 : weighted / weightSum;
    if (framingIssue) {
      final penalty =
          ((heightRatio - 1).abs() * 0.4 +
                  centerOffset.abs() * 0.8 +
                  verticalOffset.abs() * 0.8)
              .clamp(0.0, 0.22);
      score = (score - penalty).clamp(0.0, 1.0);
    }
    if (!legsVisible) score = (score - 0.08).clamp(0.0, 1.0);

    // --- Stage (with a little hysteresis) ---------------------------------
    final strict = (sensitivity - 0.5) * 0.10;
    final readyThreshold = 0.88 + strict;
    final goodThreshold = 0.74 + strict;
    final almostThreshold = 0.54 + strict;

    AlignmentStage stage;
    final previousStage = previous?.stage;
    if (score >= readyThreshold ||
        (previousStage == AlignmentStage.ready &&
            score >= readyThreshold - 0.05)) {
      stage = AlignmentStage.ready;
    } else if (score >= goodThreshold ||
        ((previousStage == AlignmentStage.lookingGood ||
                previousStage == AlignmentStage.ready) &&
            score >= goodThreshold - 0.05)) {
      stage = AlignmentStage.lookingGood;
    } else if (score >= almostThreshold) {
      stage = AlignmentStage.almostThere;
    } else {
      stage = AlignmentStage.adjusting;
    }

    // --- Instructions ------------------------------------------------------
    final issues = <_Issue>[];
    if (tooFar) {
      issues.add(const _Issue(3.0, 'Step a little closer'));
    } else if (tooClose) {
      issues.add(const _Issue(3.0, 'Take a small step back'));
    }
    if (offCenter) {
      issues.add(
        _Issue(
          2.4,
          centerOffset > 0
              ? 'Move a little to the left'
              : 'Move a little to the right',
        ),
      );
    }
    if (offVertical) {
      issues.add(
        _Issue(
          1.6,
          verticalOffset > 0
              ? 'Raise the camera or stand taller'
              : 'Lower the camera a little',
        ),
      );
    }

    final torsoDelta = targetTorsoAngle - liveTorsoAngle;
    if (torsoDelta.abs() > 10) {
      issues.add(
        _Issue(
          1.9,
          torsoDelta > 0
              ? 'Lean a little toward the right of the frame'
              : 'Lean a little toward the left of the frame',
        ),
      );
    }

    if (targetNose != null && liveNose != null) {
      final headTarget = targetNose - targetShoulderMid;
      final headLive = liveNorm(liveNose) - targetShoulderMid;
      if ((headTarget.dx - headLive.dx).abs() > 0.07) {
        issues.add(
          _Issue(
            1.2,
            headTarget.dx > headLive.dx
                ? 'Tilt your head slightly to the left'
                : 'Tilt your head slightly to the right',
          ),
        );
      }
    }

    issues.addAll(_armIssues(live, target, liveNorm, targetHipMid, targetTorso));
    issues.addAll(
      _legIssues(live, target, liveNorm, targetHipMid, targetTorso, legsVisible),
    );

    issues.sort((a, b) => b.weight.compareTo(a.weight));
    var instruction = issues.isEmpty
        ? (stage == AlignmentStage.ready
              ? 'Hold that — you are aligned'
              : 'Relax your shoulders and keep the shape')
        : issues.first.text;
    var secondary = issues.length > 1
        ? issues[1].text
        : (stage == AlignmentStage.ready ? 'Breathe and soften your shoulders' : null);

    // Keep the previous instruction for a moment to avoid flicker when two
    // corrections have almost the same weight.
    if (previous != null &&
        previous.instruction != instruction &&
        previous.stage != AlignmentStage.noPerson &&
        now.difference(previous.evaluatedAt) < const Duration(milliseconds: 700)) {
      instruction = previous.instruction;
      secondary = previous.secondaryHint;
    }

    if (stage == AlignmentStage.ready) {
      instruction = 'Hold that — you are aligned';
      secondary = 'Breathe and soften your shoulders';
    }

    final highlight = <PoseLandmarkType>{
      for (final entry in partScores.entries)
        if (entry.value < 0.56) entry.key,
    };

    return AlignmentResult(
      stage: stage,
      score: score,
      instruction: instruction,
      secondaryHint: secondary,
      highlight: highlight,
      hasBody: true,
      framingIssue: framingIssue,
      evaluatedAt: now,
      partScores: partScores,
    );
  }

  List<_Issue> _armIssues(
    LivePose live,
    TargetFrame target,
    Offset Function(Offset) liveNorm,
    Offset targetHipMid,
    double targetTorso,
  ) {
    final issues = <_Issue>[];
    for (final side in _sides) {
      final targetWrist = target.normalizedPoint(side.wrist);
      final targetElbow = target.normalizedPoint(side.elbow);
      final liveWrist = _point(live, side.wrist);
      final liveElbow = _point(live, side.elbow);
      if (targetWrist == null ||
          targetElbow == null ||
          liveWrist == null ||
          liveElbow == null) {
        continue;
      }
      final targetRelative = targetWrist - targetHipMid;
      final liveRelative = liveNorm(liveWrist) - targetHipMid;
      final dx = targetRelative.dx - liveRelative.dx;
      final dy = targetRelative.dy - liveRelative.dy;
      final name = side.label;

      if (dy.abs() > 0.09) {
        issues.add(
          _Issue(
            1.8,
            dy < 0
                ? 'Lift your $name hand a little'
                : 'Lower your $name hand a little',
          ),
        );
      }
      if (dx.abs() > 0.10) {
        issues.add(
          _Issue(
            1.4,
            dx > 0
                ? 'Move your $name hand a little further out'
                : 'Bring your $name hand a little closer in',
          ),
        );
      }

      final targetFore = PoseMath.vectorAngle(targetWrist - targetElbow);
      final liveFore = PoseMath.vectorAngle(
        liveNorm(liveWrist) - liveNorm(liveElbow),
      );
      if (PoseMath.angleDifference(targetFore, liveFore) > 35) {
        issues.add(_Issue(1.1, 'Soften your $name elbow'));
      }
    }
    return issues;
  }

  List<_Issue> _legIssues(
    LivePose live,
    TargetFrame target,
    Offset Function(Offset) liveNorm,
    Offset targetHipMid,
    double targetTorso,
    bool legsVisible,
  ) {
    final issues = <_Issue>[];
    for (final side in _legSides) {
      final targetKnee = target.normalizedPoint(side.knee);
      final targetAnkle = target.normalizedPoint(side.ankle);
      final liveKnee = _point(live, side.knee);
      final liveAnkle = _point(live, side.ankle);
      if (targetKnee == null || targetAnkle == null) continue;
      if (liveKnee == null || liveAnkle == null) {
        if (legsVisible) {
          issues.add(
            _Issue(2.2, 'Bring your ${side.label} leg into the frame'),
          );
        }
        continue;
      }
      final targetKneeRel = targetKnee - targetHipMid;
      final liveKneeRel = liveNorm(liveKnee) - targetHipMid;
      final kneeDy = targetKneeRel.dy - liveKneeRel.dy;
      if (kneeDy.abs() > 0.10) {
        issues.add(
          _Issue(
            1.6,
            kneeDy < 0
                ? 'Bend your ${side.label} knee a little more'
                : 'Straighten your ${side.label} knee a little',
          ),
        );
      }
      final targetAnkleRel = targetAnkle - targetHipMid;
      final liveAnkleRel = liveNorm(liveAnkle) - targetHipMid;
      final ankleDx = targetAnkleRel.dx - liveAnkleRel.dx;
      if (ankleDx.abs() > 0.11) {
        issues.add(
          _Issue(
            1.5,
            ankleDx > 0
                ? 'Step your ${side.label} foot a little further out'
                : 'Bring your ${side.label} foot a little closer in',
          ),
        );
      }
    }
    if (!legsVisible) {
      issues.add(const _Issue(2.3, 'Step back so I can see your feet'));
    }
    return issues;
  }

  double _angleScore(double target, double live, double tolerance) {
    final difference = PoseMath.angleDifference(target, live);
    return (1 - difference / tolerance).clamp(0.0, 1.0);
  }

  double _positionScore(Offset target, Offset live, double tolerance) {
    final distance = (target - live).distance;
    return (1 - distance / tolerance).clamp(0.0, 1.0);
  }

  Offset? _point(LivePose live, PoseLandmarkType type) {
    final joint = live.joints[type];
    if (joint == null || joint.confidence < _minConfidence) return null;
    return joint.position;
  }

  static const _sides = <_Side>[
    _Side(
      label: 'left',
      shoulder: PoseLandmarkType.leftShoulder,
      elbow: PoseLandmarkType.leftElbow,
      wrist: PoseLandmarkType.leftWrist,
    ),
    _Side(
      label: 'right',
      shoulder: PoseLandmarkType.rightShoulder,
      elbow: PoseLandmarkType.rightElbow,
      wrist: PoseLandmarkType.rightWrist,
    ),
  ];

  static const _legSides = <_LegSide>[
    _LegSide(
      label: 'left',
      hip: PoseLandmarkType.leftHip,
      knee: PoseLandmarkType.leftKnee,
      ankle: PoseLandmarkType.leftAnkle,
    ),
    _LegSide(
      label: 'right',
      hip: PoseLandmarkType.rightHip,
      knee: PoseLandmarkType.rightKnee,
      ankle: PoseLandmarkType.rightAnkle,
    ),
  ];
}

class _Side {
  final String label;
  final PoseLandmarkType shoulder;
  final PoseLandmarkType elbow;
  final PoseLandmarkType wrist;

  const _Side({
    required this.label,
    required this.shoulder,
    required this.elbow,
    required this.wrist,
  });
}

class _LegSide {
  final String label;
  final PoseLandmarkType hip;
  final PoseLandmarkType knee;
  final PoseLandmarkType ankle;

  const _LegSide({
    required this.label,
    required this.hip,
    required this.knee,
    required this.ankle,
  });
}

class _Issue {
  final double weight;
  final String text;

  const _Issue(this.weight, this.text);
}
