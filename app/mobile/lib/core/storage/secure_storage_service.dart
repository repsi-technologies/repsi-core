import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../shared/models/user_model.dart';

class SecureStorageService {
  final FlutterSecureStorage _secureStorage;
  final SharedPreferences? _prefs;
  final Map<String, Object> _memory = {};

  static const _tokenKey = 'repsi_access_token';
  static const _refreshTokenKey = 'repsi_refresh_token';
  static const _workspaceKey = 'repsi_active_workspace_id';
  static const _workspaceSlugKey = 'repsi_active_workspace_slug';
  static const _userKey = 'repsi_current_user_json';
  static const _onboardingCompleteKey = 'repsi_onboarding_completed';
  static const _themeKey = 'repsi_theme_mode';
  static const _healthSyncKey = 'repsi_health_sync_enabled';

  SecureStorageService({
    FlutterSecureStorage? secureStorage,
    SharedPreferences? prefs,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _prefs = prefs;

  // Token management.
  //
  // Tokens are kept in memory once saved or read (shared by every instance of this service).
  // On the web each secure-storage read decrypts with WebCrypto, and the burst of parallel reads
  // right after sign-in could fail and return null: screens then called the API without a token
  // ("Authentication token required") and needed a refresh to show data.
  static final Map<String, String?> _tokenCache = {};
  static final Map<String, Future<String?>> _tokenReads = {};

  Future<String?> _readToken(String key) {
    if (_tokenCache.containsKey(key) && _tokenCache[key] != null) return Future.value(_tokenCache[key]);
    return _tokenReads[key] ??= () async {
      try {
        String? value;
        for (var attempt = 0; attempt < 3 && value == null; attempt++) {
          if (attempt > 0) await Future<void>.delayed(Duration(milliseconds: 120 * attempt));
          try {
            value = await _secureStorage.read(key: key);
          } catch (_) {
            value = null;
          }
          // A missing key is a real "signed out", not a failed read: don't retry it.
          if (value == null && !await _hasKey(key)) break;
        }
        if (value != null) _tokenCache[key] = value;
        return value;
      } finally {
        _tokenReads.remove(key);
      }
    }();
  }

  Future<bool> _hasKey(String key) async {
    try {
      return await _secureStorage.containsKey(key: key);
    } catch (_) {
      return true; // can't tell: allow the retry
    }
  }

  Future<void> saveToken(String token) async {
    _tokenCache[_tokenKey] = token;
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  Future<String?> getToken() => _readToken(_tokenKey);

  Future<void> saveRefreshToken(String token) async {
    _tokenCache[_refreshTokenKey] = token;
    await _secureStorage.write(key: _refreshTokenKey, value: token);
  }

  Future<String?> getRefreshToken() => _readToken(_refreshTokenKey);

  Future<void> clearToken() async {
    _tokenCache.remove(_tokenKey);
    await _secureStorage.delete(key: _tokenKey);
  }

  // Active Workspace
  Future<void> saveActiveWorkspace(
      {required String id, required String slug}) async {
    await saveActiveWorkspaceId(id);
    await saveActiveWorkspaceSlug(slug);
  }

  Future<void> saveActiveWorkspaceId(String id) async {
    if (_prefs != null) {
      await _prefs.setString(_workspaceKey, id);
    } else {
      _memory[_workspaceKey] = id;
    }
  }

  Future<void> saveActiveWorkspaceSlug(String slug) async {
    if (_prefs != null) {
      await _prefs.setString(_workspaceSlugKey, slug);
    } else {
      _memory[_workspaceSlugKey] = slug;
    }
  }

  String? getActiveWorkspaceId() {
    return _prefs?.getString(_workspaceKey) ??
        _memory[_workspaceKey] as String?;
  }

  String? getActiveWorkspaceSlug() {
    return _prefs?.getString(_workspaceSlugKey) ??
        _memory[_workspaceSlugKey] as String?;
  }

  // User details cache
  Future<void> saveUserJson(String jsonStr) async {
    if (_prefs != null) {
      await _prefs.setString(_userKey, jsonStr);
    } else {
      _memory[_userKey] = jsonStr;
    }
  }

  String? getUserJson() {
    return _prefs?.getString(_userKey) ?? _memory[_userKey] as String?;
  }

  Future<void> saveUser(UserModel user) =>
      saveUserJson(jsonEncode(user.toJson()));

  UserModel? getCachedUser() {
    final json = getUserJson();
    if (json == null) return null;
    return UserModel.fromJson(jsonDecode(json) as Map<String, dynamic>);
  }

  // Onboarding status
  Future<void> setOnboardingCompleted(bool completed) async {
    if (_prefs != null) {
      await _prefs.setBool(_onboardingCompleteKey, completed);
    } else {
      _memory[_onboardingCompleteKey] = completed;
    }
  }

  bool isOnboardingCompleted() {
    return _prefs?.getBool(_onboardingCompleteKey) ??
        _memory[_onboardingCompleteKey] as bool? ??
        true;
  }

  // Theme
  Future<void> saveThemeMode(String mode) async {
    if (_prefs != null) {
      await _prefs.setString(_themeKey, mode);
    } else {
      _memory[_themeKey] = mode;
    }
  }

  String getThemeMode() {
    return _prefs?.getString(_themeKey) ??
        _memory[_themeKey] as String? ??
        'system';
  }

  // Health Connect consent (per device; the data itself lives on the server under the user)
  Future<void> setHealthSyncEnabled(bool enabled) async {
    if (_prefs != null) {
      await _prefs.setBool(_healthSyncKey, enabled);
    } else {
      _memory[_healthSyncKey] = enabled;
    }
  }

  bool isHealthSyncEnabled() {
    return _prefs?.getBool(_healthSyncKey) ??
        _memory[_healthSyncKey] as bool? ??
        false;
  }

  // Clear all on logout
  Future<void> clearAll() async {
    _tokenCache.clear();
    await _secureStorage.deleteAll();
    if (_prefs != null) {
      await _prefs.remove(_tokenKey);
      await _prefs.remove(_workspaceKey);
      await _prefs.remove(_workspaceSlugKey);
      await _prefs.remove(_userKey);
      await _prefs.remove(_healthSyncKey);
      // Watch workouts: the next person to sign in decides for themselves.
      await _prefs.remove('repsi_workout_sync_enabled');
      await _prefs.remove('repsi_workout_sync_seen');
    }
    _memory.clear();
  }
}
