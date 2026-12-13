import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';

/// Local, offline-first library. Images live in the app's private folder.
class StorageService {
  Directory? _dir;
  Future<void> _writing = Future.value();

  Future<void> init() async {
    final base = await getApplicationDocumentsDirectory();
    _dir = await Directory('${base.path}/posematch').create(recursive: true);
  }

  String path(String file) => '${_dir!.path}/$file';

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('settings');
    if (raw == null) return AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings', jsonEncode(s.toJson()));
  }

  Future<Map<String, dynamic>> loadLibrary() async {
    final f = File(path('library.json'));
    if (!await f.exists()) return {};
    try {
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      // Keep the damaged file for recovery instead of overwriting it.
      await f.copy(path('library.damaged.json'));
      return {};
    }
  }

  /// Writes are queued so two saves can never interleave.
  Future<void> saveLibrary(Map<String, dynamic> data) {
    final text = jsonEncode(data);
    return _writing = _writing.catchError((_) {}).then((_) async {
      final tmp = File(path('library.tmp'));
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(path('library.json'));
    });
  }

  Future<String> importFile(String source, String name) async {
    await File(source).copy(path(name));
    return name;
  }

  Future<void> writeBytes(String name, List<int> bytes) async {
    await File(path(name)).writeAsBytes(bytes, flush: true);
  }

  Future<void> delete(String file) async {
    final f = File(path(file));
    if (await f.exists()) await f.delete();
  }

  Future<void> wipe() async {
    await for (final e in _dir!.list()) {
      await e.delete(recursive: true);
    }
  }
}
