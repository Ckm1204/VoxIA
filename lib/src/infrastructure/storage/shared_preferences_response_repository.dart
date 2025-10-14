import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/voxia_exception.dart';
import '../../domain/entities/response_record.dart';
import '../../domain/repositories/response_repository.dart';

/// Stores questionnaire responses using [SharedPreferences].
class SharedPreferencesResponseRepository implements ResponseRepository {
  SharedPreferencesResponseRepository({
    SharedPreferences? sharedPreferences,
    this.storageKeyPrefix = 'voxia_session_',
  }) : _sharedPreferences = sharedPreferences;

  final String storageKeyPrefix;
  SharedPreferences? _sharedPreferences;

  @override
  Future<void> init() async {
    _sharedPreferences ??= await SharedPreferences.getInstance();
  }

  @override
  Future<void> saveResponse({
    required String sessionId,
    required ResponseRecord record,
  }) async {
    final prefs = _ensurePrefs();
    final key = _key(sessionId);
    final existing = prefs.getStringList(key) ?? <String>[];
    final updated = List<String>.from(existing)
      ..add(jsonEncode(record.toJson()));
    final saved = await prefs.setStringList(key, updated);
    if (!saved) {
      throw VoxiaException('Unable to persist response for session $sessionId');
    }
  }

  @override
  Future<List<ResponseRecord>> loadResponses(String sessionId) async {
    final prefs = _ensurePrefs();
    final key = _key(sessionId);
    final raw = prefs.getStringList(key) ?? <String>[];
    return raw
        .map((encoded) => ResponseRecord.fromJson(
              jsonDecode(encoded) as Map<String, Object?>,
            ))
        .toList(growable: false);
  }

  @override
  Future<void> clearSession(String sessionId) async {
    final prefs = _ensurePrefs();
    await prefs.remove(_key(sessionId));
  }

  SharedPreferences _ensurePrefs() {
    final prefs = _sharedPreferences;
    if (prefs == null) {
      throw VoxiaException('SharedPreferences instance has not been initialised');
    }
    return prefs;
  }

  String _key(String sessionId) => '$storageKeyPrefix$sessionId';
}
