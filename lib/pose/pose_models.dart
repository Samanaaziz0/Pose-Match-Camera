/// Pure Dart pose types. Landmark indices follow the 33-point BlazePose order,
/// which is the same order as ML Kit's `PoseLandmarkType`.
class Lm {
  static const nose = 0;
  static const leftEar = 7;
  static const rightEar = 8;
  static const leftShoulder = 11;
  static const rightShoulder = 12;
  static const leftElbow = 13;
  static const rightElbow = 14;
  static const leftWrist = 15;
  static const rightWrist = 16;
  static const leftHip = 23;
  static const rightHip = 24;
  static const leftKnee = 25;
  static const rightKnee = 26;
  static const leftAnkle = 27;
  static const rightAnkle = 28;
  static const count = 33;

  /// Swaps every left landmark with its right partner.
  static int mirrored(int i) {
    const pairs = [
      [1, 4], [2, 5], [3, 6], [7, 8], [9, 10], [11, 12], [13, 14], [15, 16],
      [17, 18], [19, 20], [21, 22], [23, 24], [25, 26], [27, 28], [29, 30],
      [31, 32],
    ];
    for (final p in pairs) {
      if (p[0] == i) return p[1];
      if (p[1] == i) return p[0];
    }
    return i;
  }
}

class PosePoint {
  const PosePoint(this.x, this.y, this.confidence);
  final double x;
  final double y;
  final double confidence;
}

class PoseData {
  const PoseData({required this.points, required this.width, required this.height});

  final Map<int, PosePoint> points;
  final double width;
  final double height;

  static const minConfidence = 0.3;

  /// Returns the point only when it is reliable enough to use.
  PosePoint? at(int i) {
    final p = points[i];
    return (p == null || p.confidence < minConfidence) ? null : p;
  }

  PoseData mirrored() => PoseData(
        width: width,
        height: height,
        points: {
          for (final e in points.entries)
            Lm.mirrored(e.key):
                PosePoint(width - e.value.x, e.value.y, e.value.confidence),
        },
      );

  Map<String, dynamic> toJson() => {
        'w': width,
        'h': height,
        'p': {
          for (final e in points.entries)
            '${e.key}': [e.value.x, e.value.y, e.value.confidence],
        },
      };

  factory PoseData.fromJson(Map<String, dynamic> j) => PoseData(
        width: (j['w'] as num).toDouble(),
        height: (j['h'] as num).toDouble(),
        points: {
          for (final e in (j['p'] as Map<String, dynamic>).entries)
            int.parse(e.key): PosePoint(
              ((e.value as List)[0] as num).toDouble(),
              ((e.value as List)[1] as num).toDouble(),
              ((e.value as List)[2] as num).toDouble(),
            ),
        },
      );
}
