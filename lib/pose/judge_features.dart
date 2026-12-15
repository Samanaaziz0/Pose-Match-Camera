import 'pose_math.dart';

/// Turns a (target, yours) pair into numbers for the judge model.
/// For each joint, in the order of Feature.values:
///   [how far off you are 0..1, visible 0/1, how distinctive the target is 0..1]
List<double> judgeFeatures(Map<Feature, double> target, Map<Feature, double> user) {
  final out = <double>[];
  for (final f in Feature.values) {
    final t = target[f];
    if (t == null) {
      out.addAll([0.0, 0.0, 0.0]);
      continue;
    }
    final distinct = (t.abs() - f.neutral).abs().clamp(0.0, 90.0) / 90;
    final u = user[f];
    if (u == null) {
      out.addAll([0.0, 0.0, distinct]);
      continue;
    }
    out.addAll([wrapAngle(u - t).abs() / 180, 1.0, distinct]);
  }
  return out;
}