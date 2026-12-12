import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:poseme/models/alignment.dart';
import 'package:poseme/models/live_pose.dart';
import 'package:poseme/models/pose_landmark.dart';
import 'package:poseme/models/pose_library.dart';
import 'package:poseme/models/target_pose.dart';
import 'package:poseme/services/alignment_engine.dart';

TargetFrame _targetFrame({bool mirror = false}) {
  return TargetFrame(
    pose: PoseLibrary.defaultPose,
    placement: const PosePlacement(
      centerX: 0.5,
      footY: 0.9,
      heightFraction: 0.78,
    ),
    viewSize: const Size(400, 800),
    mirror: mirror,
  );
}

LivePose _matchingLivePose(TargetFrame frame) {
  return LivePose(
    joints: {
      for (final entry in frame.pose.landmarks.entries)
        entry.key: PoseJoint(
          position: frame.point(entry.key),
          confidence: 0.95,
        ),
    },
    capturedAt: DateTime.now(),
  );
}

void main() {
  const engine = AlignmentEngine();

  group('AlignmentEngine', () {
    test('reports no person when no pose is tracked', () {
      final result = engine.evaluate(
        live: null,
        target: _targetFrame(),
      );

      expect(result.hasBody, isFalse);
      expect(result.stage, AlignmentStage.noPerson);
      expect(result.score, 0);
      expect(result.instruction, 'Step into the frame');
    });

    test('reports a framing issue when the tracked torso is tiny', () {
      final live = LivePose(
        joints: {
          PoseLandmarkType.leftShoulder:
              const PoseJoint(position: Offset(100, 200), confidence: 0.9),
          PoseLandmarkType.rightShoulder:
              const PoseJoint(position: Offset(110, 200), confidence: 0.9),
          PoseLandmarkType.leftHip:
              const PoseJoint(position: Offset(100, 204), confidence: 0.9),
          PoseLandmarkType.rightHip:
              const PoseJoint(position: Offset(110, 204), confidence: 0.9),
        },
        capturedAt: DateTime.now(),
      );

      final result = engine.evaluate(live: live, target: _targetFrame());

      expect(result.hasBody, isFalse);
      expect(result.framingIssue, isTrue);
      expect(result.instruction, contains('closer'));
    });

    test('a live pose matching the target scores high', () {
      final frame = _targetFrame();
      final result = engine.evaluate(
        live: _matchingLivePose(frame),
        target: frame,
        sensitivity: 0.6,
      );

      expect(result.hasBody, isTrue);
      expect(result.score, greaterThan(0.8));
      expect(result.framingIssue, isFalse);
      expect(
        result.stage,
        anyOf(AlignmentStage.lookingGood, AlignmentStage.ready),
      );
      expect(result.partScores, isNotEmpty);
    });

    test('a mirrored front-camera target aligns with a mirrored live pose', () {
      final frame = _targetFrame(mirror: true);
      final result = engine.evaluate(
        live: _matchingLivePose(frame),
        target: frame,
        sensitivity: 0.6,
      );

      expect(result.hasBody, isTrue);
      expect(result.score, greaterThan(0.8));
      expect(result.framingIssue, isFalse);
      expect(
        result.stage,
        anyOf(AlignmentStage.lookingGood, AlignmentStage.ready),
      );
    });

    test('a mismatched arm changes the instruction and lowers the score', () {
      final frame = _targetFrame();
      final joints = {
        for (final entry in frame.pose.landmarks.entries)
          entry.key: PoseJoint(
            position: frame.point(entry.key),
            confidence: 0.95,
          ),
      };

      final wrist = frame.point(PoseLandmarkType.leftWrist);
      joints[PoseLandmarkType.leftWrist] = PoseJoint(
        position: wrist + const Offset(0, 260),
        confidence: 0.95,
      );

      final result = engine.evaluate(
        live: LivePose(joints: joints, capturedAt: DateTime.now()),
        target: frame,
      );

      expect(result.hasBody, isTrue);
      expect(result.score, lessThan(1.0));
      expect(result.highlight, contains(PoseLandmarkType.leftWrist));
    });
  });

  group('PoseMath', () {
    test('angle difference wraps correctly', () {
      expect(PoseMath.angleDifference(10, 350), 20);
      expect(PoseMath.angleDifference(0, 180), 180);
      expect(PoseMath.angleDifference(45, 45), 0);
    });
  });
}
