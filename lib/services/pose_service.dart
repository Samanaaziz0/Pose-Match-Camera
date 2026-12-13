import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../pose/pose_models.dart';

PoseData? _convert(List<Pose> poses, double width, double height) {
  if (poses.isEmpty) return null;
  return PoseData(
    width: width,
    height: height,
    points: {
      for (final l in poses.first.landmarks.values)
        l.type.index: PosePoint(l.x, l.y, l.likelihood),
    },
  );
}

/// Finds the pose in a still photo with the accurate model.
Future<PoseData?> detectInPhoto(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final width = image.width.toDouble(), height = image.height.toDouble();
  image.dispose();
  codec.dispose();
  final detector = PoseDetector(
    options: PoseDetectorOptions(
      mode: PoseDetectionMode.single,
      model: PoseDetectionModel.accurate,
    ),
  );
  try {
    final poses = await detector.processImage(InputImage.fromFilePath(path));
    return _convert(poses, width, height);
  } finally {
    await detector.close();
  }
}

/// Live detection with the fast model, for ordinary phones.
class LivePoseDetector {
  final PoseDetector _detector = PoseDetector(
    options: PoseDetectorOptions(
      mode: PoseDetectionMode.stream,
      model: PoseDetectionModel.base,
    ),
  );

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  Future<PoseData?> process(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation orientation,
  ) async {
    final device = _orientations[orientation] ?? 0;
    final degrees = camera.lensDirection == CameraLensDirection.front
        ? (camera.sensorOrientation + device) % 360
        : (camera.sensorOrientation - device + 360) % 360;
    final rotation = InputImageRotationValue.fromRawValue(degrees);
    if (rotation == null) return null;

    final input = InputImage.fromBytes(
      bytes: image.planes.length == 1 ? image.planes.first.bytes : _toNv21(image),
      metadata: InputImageMetadata(
        size: ui.Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow:
            image.planes.length == 1 ? image.planes.first.bytesPerRow : image.width,
      ),
    );
    final turned = degrees == 90 || degrees == 270;
    return _convert(
      await _detector.processImage(input),
      (turned ? image.height : image.width).toDouble(),
      (turned ? image.width : image.height).toDouble(),
    );
  }

  /// Fallback for phones that deliver three-plane YUV420 frames.
  Uint8List _toNv21(CameraImage image) {
    final w = image.width, h = image.height;
    final out = Uint8List(w * h * 3 ~/ 2);
    final y = image.planes[0], u = image.planes[1], v = image.planes[2];
    for (var row = 0; row < h; row++) {
      out.setRange(row * w, row * w + w, y.bytes, row * y.bytesPerRow);
    }
    var i = w * h;
    final uStep = u.bytesPerPixel ?? 1, vStep = v.bytesPerPixel ?? 1;
    for (var row = 0; row < h ~/ 2; row++) {
      for (var col = 0; col < w ~/ 2; col++) {
        out[i++] = v.bytes[row * v.bytesPerRow + col * vStep];
        out[i++] = u.bytes[row * u.bytesPerRow + col * uStep];
      }
    }
    return out;
  }

  Future<void> close() => _detector.close();
}

/// Cheap brightness estimate (0..255) from the luminance plane.
double brightness(CameraImage image) {
  final plane = image.planes.first;
  final size = plane.bytesPerRow * image.height;
  final end = size < plane.bytes.length ? size : plane.bytes.length;
  var sum = 0, count = 0;
  for (var i = 0; i < end; i += 997) {
    sum += plane.bytes[i];
    count++;
  }
  return count == 0 ? 128 : sum / count;
}
