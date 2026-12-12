import 'package:flutter_test/flutter_test.dart';
import 'package:poseme/models/pose_library.dart';
import 'package:poseme/models/pose_landmark.dart';

void main() {
  group('PoseLibrary', () {
    test('contains a complete, validated set of poses', () {
      expect(PoseLibrary.poses, isNotEmpty);
      expect(PoseLibrary.validate(), isEmpty);
      expect(PoseLibrary.poses.length, greaterThanOrEqualTo(12));
    });

    test('pose ids are unique and retrievable', () {
      final ids = <String>{};
      for (final pose in PoseLibrary.poses) {
        expect(ids.add(pose.id), isTrue, reason: 'duplicate id ${pose.id}');
        expect(PoseLibrary.byId(pose.id), same(pose));
      }
      expect(PoseLibrary.byId('does_not_exist'), isNull);
    });

    test('every pose has required joints inside the canonical body box', () {
      for (final pose in PoseLibrary.poses) {
        expect(pose.missingRequired, isEmpty, reason: pose.id);
        expect(pose.heightFraction, inInclusiveRange(0.1, 1.0));
        expect(pose.horizontalExtent, greaterThan(0));

        for (final entry in pose.landmarks.entries) {
          expect(entry.value.dx.isFinite, isTrue, reason: '${pose.id} x');
          expect(entry.value.dy.isFinite, isTrue, reason: '${pose.id} y');
          expect(
            entry.value.dy,
            inInclusiveRange(-0.05, 1.05),
            reason: '${pose.id} ${entry.key}',
          );
        }

        final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder]!;
        final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder]!;
        expect(
          (leftShoulder.dy - rightShoulder.dy).abs(),
          lessThan(0.12),
          reason: '${pose.id} shoulders',
        );
      }
    });

    test('search and category helpers work', () {
      expect(PoseLibrary.categories.first, 'All');
      expect(PoseLibrary.search(''), PoseLibrary.poses);
      expect(PoseLibrary.search('soft').map((pose) => pose.id), contains('soft_stand'));
      expect(PoseLibrary.search('zzz_not_a_pose'), isEmpty);
      expect(PoseLibrary.defaultPose, same(PoseLibrary.softStand));
    });
  });
}
