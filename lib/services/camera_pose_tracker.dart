import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart'
    as mlkit;

import '../models/live_pose.dart';
import '../models/pose_landmark.dart';
import 'camera_frame_converter.dart';

/// Real-time single-person pose tracking.
///
/// ML Kit's `stream` detector is used for every camera frame. Landmarks are
/// projected into preview pixels and lightly smoothed so the skeleton does not
/// jitter while still responding immediately to movement.
class CameraPoseTracker {
  mlkit.PoseDetector? _detector;
  Map<PoseLandmarkType, Offset> _previous = const {};
  DateTime _previousAt = DateTime.fromMillisecondsSinceEpoch(0);
  LivePose? _last;

  LivePose? get last => _last;

  mlkit.PoseDetector _getDetector() {
    return _detector ??= mlkit.PoseDetector(
      options: mlkit.PoseDetectorOptions(
        mode: mlkit.PoseDetectionMode.stream,
        model: mlkit.PoseDetectionModel.base,
      ),
    );
  }

  Future<LivePose?> processFrame({
    required CameraImage image,
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
    required Size viewSize,
  }) async {
    if (viewSize.width <= 0 || viewSize.height <= 0) return _last;

    final input = CameraFrameConverter.toInputImage(
      image: image,
      camera: camera,
      deviceOrientation: deviceOrientation,
    );
    if (input == null) return _last;

    final rotation = CameraFrameConverter.rotationFor(
      camera: camera,
      deviceOrientation: deviceOrientation,
    );
    final sourceSize = CameraFrameConverter.uprightSize(image, rotation);
    final projection = PreviewProjection(
      sourceSize: sourceSize,
      viewSize: viewSize,
      mirrored: CameraFrameConverter.mirrorsLandmarks(camera),
    );

    try {
      final poses = await _getDetector().processImage(input);
      if (poses.isEmpty) {
        _previous = const {};
        _last = LivePose.empty();
        return _last;
      }

      final pose = poses.first;
      final now = DateTime.now();
      final mapped = <PoseLandmarkType, PoseJoint>{};
      final fresh = <PoseLandmarkType, Offset>{};

      for (final entry in pose.landmarks.entries) {
        final type = _convertType(entry.key);
        if (type == null) continue;
        final landmark = entry.value;
        final point = projection.map(landmark.x, landmark.y);
        fresh[type] = point;

        var smoothed = point;
        final previous = _previous[type];
        if (_previousAt != DateTime.fromMillisecondsSinceEpoch(0) &&
            previous != null &&
            (previous - point).distance < 80) {
          smoothed = Offset.lerp(previous, point, 0.48)!;
        }
        mapped[type] = PoseJoint(
          position: smoothed,
          confidence: landmark.likelihood.clamp(0.0, 1.0),
        );
      }

      _previous = fresh;
      _previousAt = now;
      _last = LivePose(joints: mapped, capturedAt: now);
      return _last;
    } catch (error) {
      // A single failed frame should never stop the camera.
      debugPrint('Pose frame failed: $error');
      return _last;
    }
  }

  PoseLandmarkType? _convertType(mlkit.PoseLandmarkType type) {
    final name = type.name;
    for (final value in PoseLandmarkType.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  void reset() {
    _previous = const {};
    _previousAt = DateTime.fromMillisecondsSinceEpoch(0);
    _last = null;
  }

  Future<void> dispose() async {
    await _detector?.close();
    _detector = null;
    reset();
  }
}
