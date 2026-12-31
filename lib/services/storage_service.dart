import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/belt_and_meta.dart';
import '../models/run_state.dart';

/// Offline JSON persistence over [SharedPreferences] with safe corruption recovery.
class StorageService {
  StorageService(this._prefs);

  static const String metaKey = 'taegeuk_meta_v1';
  static const String activeRunKey = 'taegeuk_active_run_v1';

  final SharedPreferences _prefs;

  MetaProgress loadMeta() {
    try {
      final raw = _prefs.getString(metaKey);
      if (raw == null || raw.isEmpty) {
        return MetaProgress.initial();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return MetaProgress.fromJson(decoded);
      }
      if (decoded is Map) {
        return MetaProgress.fromJson(Map<String, dynamic>.from(decoded));
      }
      return MetaProgress.initial();
    } catch (_) {
      return MetaProgress.initial();
    }
  }

  Future<void> saveMeta(MetaProgress meta) async {
    await _prefs.setString(metaKey, jsonEncode(meta.toJson()));
  }

  RunState? loadActiveRun() {
    try {
      final raw = _prefs.getString(activeRunKey);
      if (raw == null || raw.isEmpty) {
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return RunState.fromJson(decoded);
      }
      if (decoded is Map) {
        return RunState.fromJson(Map<String, dynamic>.from(decoded));
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveRun(RunState run) async {
    await _prefs.setString(activeRunKey, jsonEncode(run.toJson()));
  }

  Future<void> clearActiveRun() async {
    await _prefs.remove(activeRunKey);
  }
}
