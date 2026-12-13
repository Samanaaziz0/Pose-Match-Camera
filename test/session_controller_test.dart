import 'package:flutter_test/flutter_test.dart';
import 'package:posematch_camera/pose/session_controller.dart';

/// Runs the session in 0.25 s steps, taking photos whenever asked.
List<SessionEvent> run(SessionController s, double seconds, double? score) {
  final all = <SessionEvent>[];
  for (var i = 0; i < seconds * 4; i++) {
    final events = s.advance(0.25, score);
    for (final e in events) {
      all.add(e);
      if (e.type == EventType.capture || e.type == EventType.simple) {
        all.addAll(s.captureSucceeded());
      }
      if (e.type == EventType.ai) {
        all.addAll(s.captureSucceeded(ai: true));
      }
    }
  }
  return all;
}

SessionController smart() => SessionController(
    mode: CaptureMode.smart, threshold: 80, simpleTimes: [5, 12, 20])
  ..start();

SessionController normal() =>
    SessionController(mode: CaptureMode.normal, threshold: 60)..start();

void main() {
  test('normal mode captures at 60 percent', () {
    final s = normal();
    run(s, 6, 61);
    expect(s.captures, 1);
  });

  test('normal mode has no photo limit or timer', () {
    final s = normal();
    run(s, 600, 90);
    expect(s.captures, greaterThan(12));
    expect(s.phase, SessionPhase.guiding);
    expect(s.secondsLeft, isNull);
    expect(s.adapted, isFalse);
  });

  test('smart session: 3 quick photos then 1 AI photo, then it ends', () {
    final s = smart();
    run(s, 60, 50);
    expect(s.simpleTaken, 3);
    expect(s.aiTaken, isTrue);
    expect(s.captures, 4);
    expect(s.phase, SessionPhase.finished);
  });

  test('smart mode does not take an AI photo early', () {
    final s = smart();
    run(s, 30, 95);
    expect(s.captures, 3);
    expect(s.aiTaken, isFalse);
  });

  test('the guide adapts at 25 seconds only if never matched', () {
    final a = smart();
    run(a, 24, 50);
    expect(a.adapted, isFalse);
    run(a, 2, 50);
    expect(a.adapted, isTrue);

    final b = smart();
    run(b, 10, 95);
    run(b, 40, 50);
    expect(b.adapted, isFalse);
  });

  test('smart session ends without a photo if nobody is visible', () {
    final s = smart();
    run(s, 100, null);
    expect(s.captures, 0);
    expect(s.phase, SessionPhase.finished);
  });

  test('final countdown is cancelled when the person leaves the frame', () {
    final s = smart();
    run(s, 38, 90);
    expect(s.countdownValue, isNotNull);
    run(s, 0.5, null);
    expect(s.countdownValue, isNull);
    expect(s.captures, 3);
  });

  test('a failed AI photo is retried, then the session gives up', () {
    final s = smart();
    var ai = 0;
    for (var i = 0; i < 400; i++) {
      for (final e in s.advance(0.25, 90)) {
        if (e.type == EventType.simple) s.captureSucceeded();
        if (e.type == EventType.ai) {
          ai++;
          s.captureFailed(ai: true);
        }
      }
    }
    expect(ai, 3);
    expect(s.phase, SessionPhase.finished);
    expect(s.aiTaken, isFalse);
  });

  test('manual shutter works in normal mode only', () {
    expect(smart().requestManualCapture(), isFalse);
    final s = SessionController(
        mode: CaptureMode.normal, threshold: 60, autoCapture: false)
      ..start();
    run(s, 30, 99);
    expect(s.captures, 0);
    expect(s.requestManualCapture(), isTrue);
  });

  test('normal countdown is cancelled when the pose is lost', () {
    final s = normal();
    run(s, 2, 90);
    expect(s.countdownValue, isNotNull);
    run(s, 1, 20);
    expect(s.countdownValue, isNull);
    expect(s.captures, 0);
  });
}