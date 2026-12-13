import 'pose_math.dart';
import 'pose_models.dart';

/// Turns the joint that needs the most work into a spoken instruction.
String? jointInstruction(MatchResult m) {
  FeatureResult? worst;
  var worstCost = 0.0;
  for (final r in m.features) {
    if (r.user == null || r.status == JointStatus.good) continue;
    final cost = (1 - r.score) * r.weight;
    if (cost > worstCost) {
      worst = r;
      worstCost = cost;
    }
  }
  return worst == null ? null : instructionFor(worst);
}

String instructionFor(FeatureResult r) {
  final f = r.feature;
  final t = r.target, u = r.user!;
  final side = f.label.startsWith('Left') ? 'left' : 'right';
  final opposite = t * u < 0 && wrapAngle(t - u).abs() > 40;
  switch (f) {
    case Feature.leftShoulder:
    case Feature.rightShoulder:
      if (opposite && t.abs() > 25 && u.abs() > 25 && t.abs() < 155) {
        return 'Move your $side arm to the other side';
      }
      return t.abs() > u.abs() ? 'Raise your $side arm' : 'Lower your $side arm';
    case Feature.leftElbow:
    case Feature.rightElbow:
      if (opposite && t.abs() < 150 && u.abs() < 150) {
        return 'Turn your $side forearm the other way';
      }
      return t.abs() < u.abs()
          ? 'Bend your $side elbow more'
          : 'Straighten your $side arm a little';
    case Feature.leftHip:
    case Feature.rightHip:
      return t.abs() < u.abs() ? 'Lift your $side leg' : 'Lower your $side leg';
    case Feature.leftKnee:
    case Feature.rightKnee:
      return t.abs() < u.abs() ? 'Bend your $side knee' : 'Straighten your $side leg';
    case Feature.torsoLean:
      return wrapAngle(t - u) > 0
          ? 'Lean a little to your left'
          : 'Lean a little to your right';
    case Feature.shoulderTilt:
      return wrapAngle(t - u) > 0
          ? 'Lower your left shoulder slightly'
          : 'Raise your left shoulder slightly';
    case Feature.headTilt:
      return wrapAngle(t - u) > 0
          ? 'Tilt your head toward your left shoulder'
          : 'Tilt your head toward your right shoulder';
  }
}

class _Box {
  _Box(this.heightFraction, this.centerX);
  final double heightFraction;
  final double centerX;
}

_Box? _box(PoseData p, Set<int> ids) {
  final pts = [for (final i in ids) if (p.at(i) != null) p.at(i)!];
  if (pts.length < 3) return null;
  var minX = pts.first.x, maxX = pts.first.x, minY = pts.first.y, maxY = pts.first.y;
  for (final q in pts) {
    if (q.x < minX) minX = q.x;
    if (q.x > maxX) maxX = q.x;
    if (q.y < minY) minY = q.y;
    if (q.y > maxY) maxY = q.y;
  }
  return _Box((maxY - minY) / p.height, (minX + maxX) / 2 / p.width);
}

/// Distance and centering advice, comparing only landmarks both photos show.
String? framingInstruction(PoseData target, PoseData user) {
  const body = {0, 11, 12, 23, 24, 25, 26, 27, 28};
  final shared = {
    for (final i in body)
      if (target.at(i) != null && user.at(i) != null) i,
  };
  final t = _box(target, shared), u = _box(user, shared);
  if (t == null || u == null || t.heightFraction <= 0) return null;
  final ratio = u.heightFraction / t.heightFraction;
  if (ratio > 1.3) return 'Move a little farther from the camera';
  if (ratio < 0.7) return 'Move a little closer to the camera';
  // The camera image is not mirrored: image right is the user's left.
  final dx = u.centerX - t.centerX;
  if (dx > 0.15) return 'Step slightly to your right';
  if (dx < -0.15) return 'Step slightly to your left';
  return null;
}
