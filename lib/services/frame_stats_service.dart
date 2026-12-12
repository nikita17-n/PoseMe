import 'dart:math' as math;

import 'package:camera/camera.dart';

import '../models/scene_analysis.dart';

/// Computes cheap, real lighting statistics from each camera frame.
///
/// These values drive the lighting badge, scene mood and the low-light pose
/// ranking. The sampling stride keeps the work well under a millisecond on a
/// mid-range phone.
class FrameStatsService {
  FrameStatsService._();

  static const int _stride = 10;

  static FrameStats fromCameraImage(CameraImage image) {
    try {
      switch (image.format.group) {
        case ImageFormatGroup.bgra8888:
          return _fromBgra(image);
        case ImageFormatGroup.yuv420:
        case ImageFormatGroup.nv21:
          return _fromYuv(image);
        case ImageFormatGroup.jpeg:
        case ImageFormatGroup.unknown:
          return FrameStats.neutral();
      }
    } catch (_) {
      return FrameStats.neutral();
    }
  }

  static FrameStats _fromYuv(CameraImage image) {
    final width = image.width;
    final height = image.height;
    if (width <= 0 || height <= 0 || image.planes.isEmpty) {
      return FrameStats.neutral();
    }
    final yPlane = image.planes[0];
    var sum = 0.0;
    var leftSum = 0.0;
    var rightSum = 0.0;
    var leftCount = 0;
    var rightCount = 0;
    for (var y = 0; y < height; y += _stride) {
      final row = y * yPlane.bytesPerRow;
      for (var x = 0; x < width; x += _stride) {
        final index = row + x;
        if (index >= yPlane.bytes.length) continue;
        final value = yPlane.bytes[index].toDouble();
        sum += value;
        if (x < width ~/ 2) {
          leftSum += value;
          leftCount++;
        } else {
          rightSum += value;
          rightCount++;
        }
      }
    }
    final count = math.max(1, (height / _stride).ceil() * (width / _stride).ceil());
    final brightness = (sum / count / 255).clamp(0.0, 1.0);
    final left = (leftSum / math.max(1, leftCount) / 255).clamp(0.0, 1.0);
    final right = (rightSum / math.max(1, rightCount) / 255).clamp(0.0, 1.0);

    var uSum = 0.0;
    var vSum = 0.0;
    var chromaSum = 0.0;
    var chromaCount = 0;
    if (image.planes.length >= 3) {
      final uPlane = image.planes[1];
      final vPlane = image.planes[2];
      final uPixel = uPlane.bytesPerPixel ?? 1;
      final vPixel = vPlane.bytesPerPixel ?? 1;
      final uvWidth = width ~/ 2;
      final uvHeight = height ~/ 2;
      for (var y = 0; y < uvHeight; y += _stride) {
        final uRow = y * uPlane.bytesPerRow;
        final vRow = y * vPlane.bytesPerRow;
        for (var x = 0; x < uvWidth; x += _stride) {
          final uIndex = uRow + x * uPixel;
          final vIndex = vRow + x * vPixel;
          if (uIndex >= uPlane.bytes.length || vIndex >= vPlane.bytes.length) {
            continue;
          }
          final u = uPlane.bytes[uIndex] - 128.0;
          final v = vPlane.bytes[vIndex] - 128.0;
          uSum += u;
          vSum += v;
          chromaSum += math.sqrt(u * u + v * v);
          chromaCount++;
        }
      }
    }
    final chromaN = math.max(1, chromaCount);
    final warmth = (((vSum - uSum) / chromaN) / 80).clamp(-1.0, 1.0);
    final colorfulness = ((chromaSum / chromaN) / 90).clamp(0.0, 1.0);

    return FrameStats(
      brightness: brightness,
      warmth: warmth,
      colorfulness: colorfulness,
      leftBrightness: left,
      rightBrightness: right,
      capturedAt: DateTime.now(),
    );
  }

  static FrameStats _fromBgra(CameraImage image) {
    if (image.planes.isEmpty) return FrameStats.neutral();
    final plane = image.planes.first;
    final width = image.width;
    final height = image.height;
    if (width <= 0 || height <= 0) return FrameStats.neutral();

    var sum = 0.0;
    var leftSum = 0.0;
    var rightSum = 0.0;
    var leftCount = 0;
    var rightCount = 0;
    var colorSum = 0.0;
    var warmSum = 0.0;
    var count = 0;

    for (var y = 0; y < height; y += _stride) {
      final row = y * plane.bytesPerRow;
      for (var x = 0; x < width; x += _stride) {
        final i = row + x * 4;
        if (i + 3 >= plane.bytes.length) continue;
        final b = plane.bytes[i].toDouble();
        final g = plane.bytes[i + 1].toDouble();
        final r = plane.bytes[i + 2].toDouble();
        final luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        sum += luma;
        count++;
        if (x < width ~/ 2) {
          leftSum += luma;
          leftCount++;
        } else {
          rightSum += luma;
          rightCount++;
        }
        final maxChannel = math.max(r, math.max(g, b));
        final minChannel = math.min(r, math.min(g, b));
        colorSum += (maxChannel - minChannel) / 255;
        warmSum += (r - b) / 255;
      }
    }

    final n = math.max(1, count);
    return FrameStats(
      brightness: (sum / n / 255).clamp(0.0, 1.0),
      warmth: (warmSum / n * 2.2).clamp(-1.0, 1.0),
      colorfulness: (colorSum / n * 1.8).clamp(0.0, 1.0),
      leftBrightness: (leftSum / math.max(1, leftCount) / 255).clamp(0.0, 1.0),
      rightBrightness: (rightSum / math.max(1, rightCount) / 255).clamp(
        0.0,
        1.0,
      ),
      capturedAt: DateTime.now(),
    );
  }
}
