import 'package:flutter_test/flutter_test.dart';
import 'package:posematch_camera/pose/guidance.dart';
import 'package:posematch_camera/pose/pose_math.dart';
import 'package:posematch_camera/pose/pose_models.dart';

/// A person facing the camera. Image x grows toward the person's left.
PoseData standing({bool leftArmUp = false, bool rightArmUp = false, double scale = 1}) {
  final raw = <int, List<double>>{
    Lm.nose: [200, 80],
    Lm.leftEar: [220, 80],
    Lm.rightEar: [180, 80],
    Lm.leftShoulder: [250, 150],
    Lm.rightShoulder: [150, 150],
    Lm.leftElbow: leftArmUp ? [265, 80] : [265, 230],
    Lm.leftWrist: leftArmUp ? [275, 10] : [275, 305],
    Lm.rightElbow: rightArmUp ? [135, 80] : [135, 230],
    Lm.rightWrist: rightArmUp ? [125, 10] : [125, 305],
    Lm.leftHip: [235, 330],
    Lm.rightHip: [165, 330],
    Lm.leftKnee: [237, 460],
    Lm.rightKnee: [163, 460],
    Lm.leftAnkle: [238, 590],
    Lm.rightAnkle: [162, 590],
  };
  return PoseData(
    width: 400 * scale,
    height: 640 * scale,
    points: {
      for (final e in raw.entries)
        e.key: PosePoint(e.value[0] * scale, e.value[1] * scale, 0.99),
    },
  );
}

void main() {
  test('identical poses score 100 at any camera distance', () {
    final m = comparePose(extractAngles(standing()), extractAngles(standing(scale: 2.5)));
    expect(m.score, closeTo(100, 0.01));
    expect(m.usable, isTrue);
  });

  test('standing still does not pass a raised-arm target', () {
    final one = comparePose(
        extractAngles(standing(leftArmUp: true)), extractAngles(standing()));
    expect(one.score, lessThan(60));
    final both = comparePose(
        extractAngles(standing(leftArmUp: true, rightArmUp: true)),
        extractAngles(standing()));
    expect(both.score, lessThan(60));
  });

  test('gives a raise-arm instruction', () {
    final m = comparePose(
        extractAngles(standing(leftArmUp: true)), extractAngles(standing()));
    expect(jointInstruction(m), 'Raise your left arm');
  });

  test('50 percent adaptation formula', () {
    final out = adaptTarget(
        {Feature.leftShoulder: 120}, {Feature.leftShoulder: 40});
    expect(out[Feature.leftShoulder], closeTo(80, 0.001));
  });

  test('adaptation takes the short way around the circle', () {
    final out = adaptTarget(
        {Feature.leftElbow: 170}, {Feature.leftElbow: -170});
    expect(out[Feature.leftElbow]!.abs(), closeTo(180, 0.001));
  });

  test('adaptation keeps unseen joints and respects limits', () {
    final out = adaptTarget(
      {Feature.leftKnee: 20, Feature.headTilt: 10},
      {Feature.leftKnee: 20},
    );
    expect(out[Feature.leftKnee], 35);
    expect(out[Feature.headTilt], 10);
  });

  test('missing landmarks lower coverage', () {
    final target = extractAngles(standing());
    final m = comparePose(target, {Feature.headTilt: 0});
    expect(m.usable, isFalse);
  });

  test('mirroring twice returns the original pose', () {
    final p = standing(leftArmUp: true);
    final a = extractAngles(p), b = extractAngles(p.mirrored().mirrored());
    expect(comparePose(a, b).score, closeTo(100, 0.01));
  });
}
