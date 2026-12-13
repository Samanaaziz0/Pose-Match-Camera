import 'dart:math' as math;

import 'pose_models.dart';

enum Feature {
  leftShoulder('Left arm', 1.2, 10, [Lm.leftElbow]),
  rightShoulder('Right arm', 1.2, 10, [Lm.rightElbow]),
  leftElbow('Left elbow', 1.0, 180, [Lm.leftElbow, Lm.leftWrist]),
  rightElbow('Right elbow', 1.0, 180, [Lm.rightElbow, Lm.rightWrist]),
  leftHip('Left leg', 0.8, 180, [Lm.leftHip, Lm.leftKnee]),
  rightHip('Right leg', 0.8, 180, [Lm.rightHip, Lm.rightKnee]),
  leftKnee('Left knee', 0.8, 180, [Lm.leftKnee, Lm.leftAnkle]),
  rightKnee('Right knee', 0.8, 180, [Lm.rightKnee, Lm.rightAnkle]),
  torsoLean('Body lean', 1.0, 0, [Lm.leftShoulder, Lm.rightShoulder]),
  shoulderTilt('Shoulders', 0.5, 0, [Lm.leftShoulder, Lm.rightShoulder]),
  headTilt('Head', 0.4, 0, [Lm.leftEar, Lm.rightEar]);

  const Feature(this.label, this.weight, this.neutral, this.landmarks);
  final String label;
  final double weight;

  /// Magnitude of this angle when standing relaxed.
  final double neutral;

  /// Landmarks highlighted on the skeleton for this feature.
  final List<int> landmarks;
}

enum Strictness {
  strict('Strict', 60),
  balanced('Balanced', 75),
  flexible('Flexible', 90);

  const Strictness(this.label, this.zeroAt);
  final String label;

  /// Angle error (degrees) at which a joint scores zero.
  final double zeroAt;
}

enum JointStatus { good, close, off, hidden }

class FeatureResult {
  const FeatureResult(this.feature, this.target, this.user, this.score, this.weight);
  final Feature feature;
  final double target;
  final double? user;
  final double score;
  final double weight;

  JointStatus get status {
    if (user == null) return JointStatus.hidden;
    if (score >= 0.85) return JointStatus.good;
    if (score >= 0.55) return JointStatus.close;
    return JointStatus.off;
  }
}

class MatchResult {
  const MatchResult(this.score, this.coverage, this.features);

  /// 0..100
  final double score;

  /// Share of the required joints that are visible, 0..1.
  final double coverage;
  final List<FeatureResult> features;

  bool get usable => features.isNotEmpty && coverage >= 0.7;
}

const double _deadZone = 8;

/// Wraps an angle in degrees into -180..180.
double wrapAngle(double a) {
  var r = (a + 180) % 360;
  if (r < 0) r += 360;
  return r - 180;
}

double _deg(double rad) => rad * 180 / math.pi;

/// Signed angle at [b] from ray b->a to ray b->c.
double? _jointAngle(PoseData p, int a, int b, int c) {
  final pa = p.at(a), pb = p.at(b), pc = p.at(c);
  if (pa == null || pb == null || pc == null) return null;
  final ux = pa.x - pb.x, uy = pa.y - pb.y;
  final vx = pc.x - pb.x, vy = pc.y - pb.y;
  if ((ux == 0 && uy == 0) || (vx == 0 && vy == 0)) return null;
  return _deg(math.atan2(ux * vy - uy * vx, ux * vx + uy * vy));
}

/// Direction of the line from the right-side point to the left-side point.
double? _lineTilt(PoseData p, int right, int left) {
  final r = p.at(right), l = p.at(left);
  if (r == null || l == null) return null;
  return _deg(math.atan2(l.y - r.y, l.x - r.x));
}

double? _torsoLean(PoseData p) {
  final ls = p.at(Lm.leftShoulder), rs = p.at(Lm.rightShoulder);
  final lh = p.at(Lm.leftHip), rh = p.at(Lm.rightHip);
  if (ls == null || rs == null || lh == null || rh == null) return null;
  final dx = (ls.x + rs.x - lh.x - rh.x) / 2;
  final dy = (ls.y + rs.y - lh.y - rh.y) / 2;
  return _deg(math.atan2(dx, -dy));
}

Map<Feature, double> extractAngles(PoseData p) {
  final raw = <Feature, double?>{
    Feature.leftShoulder: _jointAngle(p, Lm.leftHip, Lm.leftShoulder, Lm.leftElbow),
    Feature.rightShoulder: _jointAngle(p, Lm.rightHip, Lm.rightShoulder, Lm.rightElbow),
    Feature.leftElbow: _jointAngle(p, Lm.leftShoulder, Lm.leftElbow, Lm.leftWrist),
    Feature.rightElbow: _jointAngle(p, Lm.rightShoulder, Lm.rightElbow, Lm.rightWrist),
    Feature.leftHip: _jointAngle(p, Lm.leftShoulder, Lm.leftHip, Lm.leftKnee),
    Feature.rightHip: _jointAngle(p, Lm.rightShoulder, Lm.rightHip, Lm.rightKnee),
    Feature.leftKnee: _jointAngle(p, Lm.leftHip, Lm.leftKnee, Lm.leftAnkle),
    Feature.rightKnee: _jointAngle(p, Lm.rightHip, Lm.rightKnee, Lm.rightAnkle),
    Feature.torsoLean: _torsoLean(p),
    Feature.shoulderTilt: _lineTilt(p, Lm.rightShoulder, Lm.leftShoulder),
    Feature.headTilt: _lineTilt(p, Lm.rightEar, Lm.leftEar),
  };
  return {
    for (final e in raw.entries)
      if (e.value != null) e.key: e.value!,
  };
}

/// Joints that make the target pose distinctive count for more, so that
/// simply standing still does not pass.
double featureWeight(Feature f, double target) {
  final distinct = math.min((target.abs() - f.neutral).abs(), 90.0);
  return f.weight * (1 + distinct / 18);
}

MatchResult comparePose(
  Map<Feature, double> target,
  Map<Feature, double> user, {
  Strictness strictness = Strictness.balanced,
}) {
  var total = 0.0, visible = 0.0, sum = 0.0;
  final results = <FeatureResult>[];
  for (final e in target.entries) {
    final weight = featureWeight(e.key, e.value);
    total += weight;
    final u = user[e.key];
    var score = 0.0;
    if (u != null) {
      visible += weight;
      final error = wrapAngle(u - e.value).abs();
      score = (1 - (error - _deadZone) / (strictness.zeroAt - _deadZone))
          .clamp(0.0, 1.0)
          .toDouble();
    }
    sum += score * weight;
    results.add(FeatureResult(e.key, e.value, u, score, weight));
  }
  if (total == 0) return const MatchResult(0, 0, []);
  return MatchResult(100 * sum / total, visible / total, results);
}

/// Comfortable limits, so an adapted target is never an impossible position.
double _applyLimits(Feature f, double a) {
  double atLeast(double min) => a.abs() < min ? (a < 0 ? -min : min) : a;
  switch (f) {
    case Feature.leftElbow:
    case Feature.rightElbow:
      return atLeast(30);
    case Feature.leftKnee:
    case Feature.rightKnee:
      return atLeast(35);
    case Feature.leftHip:
    case Feature.rightHip:
      return atLeast(45);
    case Feature.torsoLean:
      return a.clamp(-60.0, 60.0).toDouble();
    case Feature.shoulderTilt:
      return a.clamp(-30.0, 30.0).toDouble();
    case Feature.headTilt:
      return a.clamp(-35.0, 35.0).toDouble();
    case Feature.leftShoulder:
    case Feature.rightShoulder:
      return a;
  }
}

/// theta_adjusted = theta_target + 0.5 * (theta_user - theta_target)
/// Joints the camera could not see reliably keep their original target.
Map<Feature, double> adaptTarget(
  Map<Feature, double> target,
  Map<Feature, double> user, {
  double factor = 0.5,
}) {
  return {
    for (final e in target.entries)
      e.key: user[e.key] == null
          ? e.value
          : _applyLimits(
              e.key,
              wrapAngle(e.value + factor * wrapAngle(user[e.key]! - e.value)),
            ),
  };
}

String difficultyOf(Map<Feature, double> target) {
  var hard = 0.0;
  for (final e in target.entries) {
    hard += math.min((e.value.abs() - e.key.neutral).abs(), 90.0);
  }
  if (hard < 120) return 'Easy';
  if (hard < 300) return 'Medium';
  return 'Hard';
}
