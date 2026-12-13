import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posematch_camera/core/app_state.dart';
import 'package:posematch_camera/core/models.dart';
import 'package:posematch_camera/screens/camera_screen.dart';
import 'package:posematch_camera/screens/start_screens.dart';
import 'package:posematch_camera/services/voice_service.dart';

void main() {
  test('voice guidance is on by default', () {
    expect(AppSettings().voiceEnabled, isTrue);
    expect(AppSettings.fromJson({}).voiceEnabled, isTrue);
    expect(AppSettings().normalThreshold, 60);
    expect(AppSettings().smartThreshold, 80);
  });

  test('disabled voice says nothing', () async {
    final spoken = <String>[];
    final voice = VoiceService(
        speaker: (t) async => spoken.add(t), stopper: () async {});
    await voice.say('one', important: true);
    voice.enabled = false;
    await voice.say('two', important: true);
    expect(spoken, ['one']);
  });

  test('camera permission denial has a helpful message', () {
    expect(cameraErrorMessage('CameraAccessDenied'), contains('permission'));
  });

  testWidgets('onboarding shows the first page', (tester) async {
    await tester.pumpWidget(AppScope(
      state: AppState(),
      child: const MaterialApp(home: OnboardingScreen()),
    ));
    expect(find.text('Welcome to PoseMatch'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });
}
