import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../pose/pose_models.dart';

const _minConf = 0.3;

PosePoint? _pt(PoseData p, int i) {
  final q = p.points[i];
  return (q == null || q.confidence < _minConf) ? null : q;
}

double _dist(PosePoint a, PosePoint b) {
  final dx = a.x - b.x, dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

double _angleAt(PosePoint a, PosePoint b, PosePoint c) {
  final ux = a.x - b.x, uy = a.y - b.y, vx = c.x - b.x, vy = c.y - b.y;
  final c0 = (ux * vx + uy * vy) /
      (math.sqrt(ux * ux + uy * uy) * math.sqrt(vx * vx + vy * vy) + 1e-6);
  return math.acos(c0.clamp(-1.0, 1.0)) * 180 / math.pi;
}

/// Describes a pose in plain words, using sides of the picture (left or
/// right as you look at it) so there is no confusion about whose left it is.
String describePose(PoseData p) {
  final ls = _pt(p, Lm.leftShoulder), rs = _pt(p, Lm.rightShoulder);
  if (ls == null || rs == null) return '';
  final lh = _pt(p, Lm.leftHip), rh = _pt(p, Lm.rightHip);
  final nose = _pt(p, Lm.nose);
  final midSx = (ls.x + rs.x) / 2, midSy = (ls.y + rs.y) / 2;
  final shoulderW = _dist(ls, rs);
  var torso = math.max(1.0, shoulderW * 1.4);
  double? midHx;
  if (lh != null && rh != null) {
    torso = math.max(1.0, ((lh.y + rh.y) / 2 - midSy).abs());
    midHx = (lh.x + rh.x) / 2;
  }
  final leftSide = ls.x < rs.x ? 'left' : 'right';
  final rightSide = leftSide == 'left' ? 'right' : 'left';

  String? arm(PosePoint s, PosePoint? e, PosePoint? w, String where) {
    if (w == null) return null;
    final dy = (w.y - s.y) / torso;
    final dx = (w.x - s.x).abs() / torso;
    String shape;
    if (nose != null && w.y < nose.y - 0.1 * torso) {
      shape = 'raised high above the head';
    } else if (dy < -0.25) {
      shape = 'raised above shoulder height';
    } else if (dy < 0.25) {
      shape = dx > 0.6
          ? 'stretched out sideways at shoulder height'
          : 'held at shoulder height';
    } else if (dy < 0.9) {
      shape = 'bent with the hand at chest or waist level';
    } else {
      shape = 'hanging straight down';
    }
    var bend = '';
    if (e != null) {
      final a = _angleAt(s, e, w);
      if (a < 110) {
        bend = ' The elbow is clearly bent.';
      } else if (a > 160) {
        bend = ' The arm is straight.';
      }
    }
    return 'The arm on the $where side of the picture is $shape.$bend';
  }

  final armLines = <String, String?>{
    leftSide: arm(ls, _pt(p, Lm.leftElbow), _pt(p, Lm.leftWrist), leftSide),
    rightSide: arm(rs, _pt(p, Lm.rightElbow), _pt(p, Lm.rightWrist), rightSide),
  };
  final lines = <String>[
    if (armLines['left'] != null) armLines['left']!,
    if (armLines['right'] != null) armLines['right']!,
  ];

  final la = _pt(p, Lm.leftAnkle), ra = _pt(p, Lm.rightAnkle);
  if (la != null && ra != null) {
    final hipW = (lh != null && rh != null) ? (lh.x - rh.x).abs() : shoulderW * 0.8;
    final spread = (la.x - ra.x).abs() / math.max(1.0, hipW);
    lines.add(spread > 2.2
        ? 'The feet are wide apart.'
        : (spread < 1.2
        ? 'The feet are close together.'
        : 'The feet are about shoulder width apart.'));
  }
  void knee(int hip, int k, int ankle, String where) {
    final h = _pt(p, hip), kn = _pt(p, k), an = _pt(p, ankle);
    if (h != null && kn != null && an != null && _angleAt(h, kn, an) < 150) {
      lines.add('The knee on the $where side of the picture is bent.');
    }
  }

  knee(Lm.leftHip, Lm.leftKnee, Lm.leftAnkle, leftSide);
  knee(Lm.rightHip, Lm.rightKnee, Lm.rightAnkle, rightSide);

  if (midHx != null) {
    final lean = (midSx - midHx) / torso;
    if (lean.abs() > 0.15) {
      lines.add(
          'The upper body leans toward the ${lean < 0 ? 'left' : 'right'} side of the picture.');
    }
  }
  final le = _pt(p, Lm.leftEar), re = _pt(p, Lm.rightEar);
  if (le != null && re != null) {
    var ang = math.atan2(le.y - re.y, le.x - re.x) * 180 / math.pi;
    if (ang > 90) ang -= 180;
    if (ang < -90) ang += 180;
    if (ang.abs() > 12) {
      lines.add(
          'The head is tilted toward the ${ang > 0 ? 'right' : 'left'} side of the picture.');
    }
  }
  return lines.join(' ');
}

/// Draws the target pose as a stick figure on a white background.
/// Blue = the person's left limbs, red = right limbs, green = torso.
Future<Uint8List> skeletonPng(PoseData p, {double width = 768}) async {
  final w = width;
  final h = width * (p.height / (p.width == 0 ? 1 : p.width));
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  final sx = w / (p.width == 0 ? 1 : p.width), sy = h / (p.height == 0 ? 1 : p.height);
  const blue = ui.Color(0xFF1E64FF);
  const red = ui.Color(0xFFE53935);
  const green = ui.Color(0xFF2EAD4B);
  final bones = <(int, int, ui.Color)>[
    (Lm.leftShoulder, Lm.rightShoulder, green),
    (Lm.leftHip, Lm.rightHip, green),
    (Lm.leftShoulder, Lm.leftHip, green),
    (Lm.rightShoulder, Lm.rightHip, green),
    (Lm.leftShoulder, Lm.leftElbow, blue),
    (Lm.leftElbow, Lm.leftWrist, blue),
    (Lm.rightShoulder, Lm.rightElbow, red),
    (Lm.rightElbow, Lm.rightWrist, red),
    (Lm.leftHip, Lm.leftKnee, blue),
    (Lm.leftKnee, Lm.leftAnkle, blue),
    (Lm.rightHip, Lm.rightKnee, red),
    (Lm.rightKnee, Lm.rightAnkle, red),
    (Lm.nose, Lm.leftEar, blue),
    (Lm.nose, Lm.rightEar, red),
  ];
  for (final b in bones) {
    final a = _pt(p, b.$1), c = _pt(p, b.$2);
    if (a == null || c == null) continue;
    canvas.drawLine(
      ui.Offset(a.x * sx, a.y * sy),
      ui.Offset(c.x * sx, c.y * sy),
      ui.Paint()
        ..color = b.$3
        ..strokeWidth = 12
        ..strokeCap = ui.StrokeCap.round,
    );
  }
  for (final i in [
    Lm.leftShoulder, Lm.rightShoulder, Lm.leftElbow, Lm.rightElbow,
    Lm.leftWrist, Lm.rightWrist, Lm.leftHip, Lm.rightHip, Lm.leftKnee,
    Lm.rightKnee, Lm.leftAnkle, Lm.rightAnkle,
  ]) {
    final a = _pt(p, i);
    if (a == null) continue;
    canvas.drawCircle(ui.Offset(a.x * sx, a.y * sy), 9,
        ui.Paint()..color = const ui.Color(0xFF222222));
  }
  final nose = _pt(p, Lm.nose);
  if (nose != null) {
    canvas.drawCircle(ui.Offset(nose.x * sx, nose.y * sy), w * 0.035,
        ui.Paint()..color = const ui.Color(0xFF222222));
  }
  final image = await recorder.endRecording().toImage(w.round(), h.round());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (data == null) throw Exception('Could not draw the pose');
  return data.buffer.asUint8List();
}