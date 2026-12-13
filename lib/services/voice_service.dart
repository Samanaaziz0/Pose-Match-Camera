import 'package:flutter_tts/flutter_tts.dart';

/// Spoken guidance that never repeats itself or talks over important messages.
class VoiceService {
  VoiceService({Future<void> Function(String)? speaker, Future<void> Function()? stopper})
      : _speaker = speaker,
        _stopper = stopper;

  final Future<void> Function(String)? _speaker;
  final Future<void> Function()? _stopper;
  FlutterTts? _tts;

  bool _enabled = true;
  double volume = 1;
  double rate = 0.48;

  String _lastText = '';
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _speaking = false;

  bool get enabled => _enabled;
  set enabled(bool value) {
    _enabled = value;
    if (!value) stop();
  }

  Future<void> init() async {
    if (_speaker != null) return;
    try {
      final tts = FlutterTts();
      await tts.setLanguage('en-US');
      await tts.setSpeechRate(rate);
      await tts.setVolume(volume);
      tts.setStartHandler(() => _speaking = true);
      tts.setCompletionHandler(() => _speaking = false);
      tts.setCancelHandler(() => _speaking = false);
      tts.setErrorHandler((_) => _speaking = false);
      _tts = tts;
    } catch (_) {
      // No speech engine on this device: on-screen text still works.
    }
  }

  Future<void> say(String text, {bool important = false}) async {
    if (!_enabled || text.isEmpty) return;
    final now = DateTime.now();
    final since = now.difference(_lastAt);
    if (!important) {
      if (_speaking && since < const Duration(seconds: 6)) return;
      if (since < const Duration(seconds: 3)) return;
      if (text == _lastText && since < const Duration(seconds: 8)) return;
    }
    _lastText = text;
    _lastAt = now;
    try {
      if (important) await stop();
      if (_speaker != null) {
        await _speaker(text);
      } else {
        await _tts?.setVolume(volume);
        await _tts?.setSpeechRate(rate);
        await _tts?.speak(text);
      }
    } catch (_) {
      _speaking = false;
    }
  }

  Future<void> stop() async {
    _speaking = false;
    if (_stopper != null) {
      await _stopper();
    } else {
      await _tts?.stop();
    }
  }
}
