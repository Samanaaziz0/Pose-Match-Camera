import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Your answers: 1 = the photo matches the inspiration, 0 = it does not.
class LabelStore {
  static const _key = 'pose_labels';

  static Future<Map<String, int>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v as int));
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Map<String, int> labels) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(labels));
    } catch (_) {}
  }
}