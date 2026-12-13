import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../pose/session_controller.dart';
import '../services/cloud_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  AppState({StorageService? storage, CloudService? cloud, VoiceService? voice})
      : storage = storage ?? StorageService(),
        cloud = cloud ?? CloudService(),
        voice = voice ?? VoiceService();

  final StorageService storage;
  final CloudService cloud;
  final VoiceService voice;

  AppSettings settings = AppSettings();
  final List<Inspiration> inspirations = [];
  final List<Photo> photos = [];
  final List<SessionRecord> sessions = [];

  /// Last cloud problem, shown in Settings. Local data is never affected.
  String? syncError;

  static const _aiDayKey = 'ai_day';
  static const _aiCountKey = 'ai_count';
  String _aiDay = '';
  int _aiCount = 0;

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// AI photos taken today. A new day starts at midnight, phone time.
  int get aiUsedToday => _aiDay == _today() ? _aiCount : 0;
  int get aiRemainingToday => SessionController.dailyAiLimit - aiUsedToday;

  Future<void> recordAiPhoto() async {
    final today = _today();
    if (_aiDay != today) {
      _aiDay = today;
      _aiCount = 0;
    }
    _aiCount++;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_aiDayKey, _aiDay);
      await prefs.setInt(_aiCountKey, _aiCount);
    } catch (_) {}
  }

  Future<void> init() async {
    await storage.init();
    settings = await storage.loadSettings();
    try {
      final prefs = await SharedPreferences.getInstance();
      _aiDay = prefs.getString(_aiDayKey) ?? '';
      _aiCount = prefs.getInt(_aiCountKey) ?? 0;
    } catch (_) {}
    final data = await storage.loadLibrary();
    List<Map<String, dynamic>> list(String k) =>
        (data[k] as List? ?? []).cast<Map<String, dynamic>>();
    inspirations.addAll(list('inspirations').map(Inspiration.fromJson));
    photos.addAll(list('photos').map(Photo.fromJson));
    sessions.addAll(list('sessions').map(SessionRecord.fromJson));
    await cloud.init();
    _applyVoice();
    await voice.init();
    notifyListeners();
  }

  void _applyVoice() {
    voice.volume = settings.voiceVolume;
    voice.rate = settings.voiceRate;
    voice.enabled = settings.voiceEnabled;
  }

  Future<void> update(void Function(AppSettings s) change) async {
    change(settings);
    _applyVoice();
    notifyListeners();
    await storage.saveSettings(settings);
    _sync(() => cloud.setDoc('preferences', 'main', settings.toJson()));
  }

  Future<void> _saveLibrary() async {
    notifyListeners();
    await storage.saveLibrary({
      'inspirations': [for (final i in inspirations) i.toJson()],
      'photos': [for (final p in photos) p.toJson()],
      'sessions': [for (final s in sessions) s.toJson()],
    });
  }

  /// Runs cloud work in the background when backup is on.
  void _sync(Future<void> Function() work) {
    if (!settings.cloudBackup || cloud.user == null) return;
    _runSync(work);
  }

  Future<void> _runSync(Future<void> Function() work) async {
    try {
      await work();
      syncError = null;
    } catch (e) {
      syncError = e.toString();
      notifyListeners();
    }
  }

  Inspiration? inspiration(String id) {
    for (final i in inspirations) {
      if (i.id == id) return i;
    }
    return null;
  }

  File fileOf(String name) => File(storage.path(name));

  Future<void> addInspiration(Inspiration i) async {
    inspirations.insert(0, i);
    await _saveLibrary();
    _sync(() async {
      await cloud.upload('inspirations', i.file, fileOf(i.file));
      await cloud.setDoc('inspirations', i.id, i.toJson());
    });
  }

  Future<void> saveInspiration(Inspiration i) async {
    await _saveLibrary();
    _sync(() => cloud.setDoc('inspirations', i.id, i.toJson()));
  }

  Future<void> deleteInspiration(Inspiration i) async {
    inspirations.remove(i);
    await storage.delete(i.file);
    await _saveLibrary();
    _sync(() => cloud.remove('inspirations', i.id, i.file));
  }

  Future<void> addPhoto(Photo p) async {
    photos.insert(0, p);
    await _saveLibrary();
    _sync(() async {
      await cloud.upload('photos', p.file, fileOf(p.file));
      await cloud.setDoc('photos', p.id, p.toJson());
    });
  }

  Future<void> savePhoto(Photo p) async {
    await _saveLibrary();
    _sync(() => cloud.setDoc('photos', p.id, p.toJson()));
  }

  Future<void> deletePhoto(Photo p) async {
    photos.remove(p);
    await storage.delete(p.file);
    await _saveLibrary();
    _sync(() => cloud.remove('photos', p.id, p.file));
  }

  Future<void> addSession(SessionRecord s) async {
    sessions.insert(0, s);
    await _saveLibrary();
    _sync(() => cloud.setDoc('sessions', s.id, s.toJson()));
  }

  Future<void> deleteAllData() async {
    // Cloud first: if it fails, the user keeps local data and can retry.
    await cloud.deleteAllData();
    await storage.wipe();
    inspirations.clear();
    photos.clear();
    sessions.clear();
    await _saveLibrary();
    await update((s) {
      s.displayName = '';
      s.avatarFile = '';
      s.cloudBackup = false;
    });
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  /// Rebuilds the caller when state changes.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// One-off access, safe in initState and callbacks.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}