import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Converts a [CameraImage] into the format ML Kit expects and projects the
/// detected normalised landmarks onto the `BoxFit.cover` camera preview.
///
/// This mirrors the conversion used by Google's ML Kit camera sample:
/// Android frames are YUV420 and are repacked as NV21; iOS frames are BGRA.
class CameraFrameConverter {
  CameraFrameConverter._();

  /// Rotation compensation per physical device orientation (Android).
  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  static InputImageRotation rotationFor({
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    final sensor = camera.sensorOrientation;
    InputImageRotation? rotation;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      rotation = InputImageRotationValue.fromRawValue(sensor);
    } else {
      var compensation = _orientations[deviceOrientation];
      if (compensation == null) {
        return InputImageRotation.rotation0deg;
      }
      if (camera.lensDirection == CameraLensDirection.front) {
        compensation = (sensor + compensation) % 360;
      } else {
        compensation = (sensor - compensation + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(compensation);
    }
    return rotation ?? InputImageRotation.rotation0deg;
  }

  /// The upright size of the frame after ML Kit applies [rotation].
  static Size uprightSize(CameraImage image, InputImageRotation rotation) {
    final raw = Size(image.width.toDouble(), image.height.toDouble());
    if (rotation == InputImageRotation.rotation90deg ||
        rotation == InputImageRotation.rotation270deg) {
      return Size(raw.height, raw.width);
    }
    return raw;
  }

  /// Whether analysis-buffer landmarks need a horizontal flip to match the
  /// mirrored selfie preview.
  ///
  /// CameraX keeps analysis buffers unmirrored and mirrors the preview on the
  /// Flutter side, so Android front-camera landmarks need mirroring. The iOS
  /// capture connection mirrors the analysis buffer itself, so those
  /// landmarks already match the preview.
  static bool mirrorsLandmarks(CameraDescription camera) {
    if (camera.lensDirection != CameraLensDirection.front) return false;
    return defaultTargetPlatform == TargetPlatform.android;
  }

  static InputImage? toInputImage({
    required CameraImage image,
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    final rotation = rotationFor(
      camera: camera,
      deviceOrientation: deviceOrientation,
    );
    final group = image.format.group;

    if (group == ImageFormatGroup.bgra8888) {
      if (image.planes.isEmpty) return null;
      final plane = image.planes.first;
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    }

    if (group == ImageFormatGroup.nv21) {
      if (image.planes.isEmpty) return null;
      return InputImage.fromBytes(
        bytes: image.planes.first.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.width,
        ),
      );
    }

    if (group == ImageFormatGroup.yuv420) {
      final nv21 = _yuv420ToNv21(image);
      if (nv21 == null) return null;
      return InputImage.fromBytes(
        bytes: nv21,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.width,
        ),
      );
    }

    return null;
  }

  static Uint8List? _yuv420ToNv21(CameraImage image) {
    if (image.planes.length < 3) return null;
    try {
      final width = image.width;
      final height = image.height;
      final yPlane = image.planes[0];
      final uPlane = image.planes[1];
      final vPlane = image.planes[2];
      final uvHeight = height ~/ 2;
      final uvWidth = width ~/ 2;
      final nv21 = Uint8List(width * height + uvWidth * uvHeight * 2);

      // Copy Y row by row because Android pads the row stride.
      for (var row = 0; row < height; row++) {
        final start = row * yPlane.bytesPerRow;
        final end = start + width;
        if (end > yPlane.bytes.length) return null;
        nv21.setRange(row * width, (row + 1) * width, yPlane.bytes, start);
      }

      // NV21 is Y + interleaved VU.
      var offset = width * height;
      final uPixel = uPlane.bytesPerPixel ?? 1;
      final vPixel = vPlane.bytesPerPixel ?? 1;
      for (var row = 0; row < uvHeight; row++) {
        final uRow = row * uPlane.bytesPerRow;
        final vRow = row * vPlane.bytesPerRow;
        for (var col = 0; col < uvWidth; col++) {
          final uIndex = uRow + col * uPixel;
          final vIndex = vRow + col * vPixel;
          if (vIndex >= vPlane.bytes.length || uIndex >= uPlane.bytes.length) {
            return null;
          }
          nv21[offset++] = vPlane.bytes[vIndex];
          nv21[offset++] = uPlane.bytes[uIndex];
        }
      }
      return nv21;
    } catch (error) {
      debugPrint('YUV conversion failed: $error');
      return null;
    }
  }
}

/// Projects normalised landmark coordinates onto the preview surface.
class PreviewProjection {
  final Size sourceSize;
  final Size viewSize;
  final bool mirrored;

  const PreviewProjection({
    required this.sourceSize,
    required this.viewSize,
    required this.mirrored,
  });

  /// The crop scale used by `BoxFit.cover`.
  double get scale {
    if (sourceSize.width <= 0 || sourceSize.height <= 0) return 1;
    return math.max(
      viewSize.width / sourceSize.width,
      viewSize.height / sourceSize.height,
    );
  }

  Offset map(double nx, double ny) {
    var x = nx.clamp(0.0, 1.0);
    final y = ny.clamp(0.0, 1.0);
    if (mirrored) x = 1 - x;
    final s = scale;
    final dx = (viewSize.width - sourceSize.width * s) / 2;
    final dy = (viewSize.height - sourceSize.height * s) / 2;
    return Offset(
      dx + x * sourceSize.width * s,
      dy + y * sourceSize.height * s,
    );
  }
}
