import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../pose/pose_math.dart';
import '../pose/pose_models.dart';

const _bones = [
  [7, 0], [0, 8], [11, 12], [11, 13], [13, 15], [12, 14], [14, 16],
  [11, 23], [12, 24], [23, 24], [23, 25], [25, 27], [24, 26], [26, 28],
  [27, 31], [28, 32],
];

Map<int, Color> jointColors(MatchResult? m) {
  final out = <int, Color>{};
  if (m == null) return out;
  for (final r in m.features) {
    if (r.status == JointStatus.hidden) continue;
    final color = switch (r.status) {
      JointStatus.good => Brand.good,
      JointStatus.close => Brand.close,
      _ => Brand.off,
    };
    for (final i in r.feature.landmarks) {
      // Keep the worst colour when features share a landmark.
      if (out[i] == null || color == Brand.off || out[i] == Brand.good) {
        out[i] = color;
      }
    }
  }
  return out;
}

class SkeletonPainter extends CustomPainter {
  SkeletonPainter(this.pose, {this.colors = const {}, this.mirror = false, this.contain = false});

  final PoseData pose;
  final Map<int, Color> colors;
  final bool mirror;

  /// True to letterbox the pose (still images), false to fill the canvas.
  final bool contain;

  @override
  void paint(Canvas canvas, Size size) {
    var sx = size.width / pose.width, sy = size.height / pose.height;
    var dx = 0.0, dy = 0.0;
    if (contain) {
      final s = sx < sy ? sx : sy;
      dx = (size.width - pose.width * s) / 2;
      dy = (size.height - pose.height * s) / 2;
      sx = sy = s;
    }
    Offset map(PosePoint p) {
      final x = p.x * sx + dx;
      return Offset(mirror ? size.width - x : x, p.y * sy + dy);
    }

    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final b in _bones) {
      final a = pose.at(b[0]), c = pose.at(b[1]);
      if (a != null && c != null) canvas.drawLine(map(a), map(c), line);
    }
    for (final i in pose.points.keys) {
      final p = pose.at(i);
      if (p == null) continue;
      canvas.drawCircle(
          map(p), colors.containsKey(i) ? 6 : 3, Paint()..color = colors[i] ?? Brand.violet);
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.pose != pose || old.mirror != mirror || old.colors != colors;
}
