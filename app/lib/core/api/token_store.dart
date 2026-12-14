import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the session token.
///
/// Mobile and desktop use the platform keystore. The web (and any platform
/// where the keystore is unavailable) falls back to local preferences so that
/// signing in always works.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class PersistentTokenStore implements TokenStore {
  PersistentTokenStore({FlutterSecureStorage? secure}) : _secure = secure ?? const FlutterSecureStorage();

  static const _key = 'manarat_auth_token';

  final FlutterSecureStorage _secure;
  bool _secureBroken = kIsWeb;

  @override
  Future<String?> read() async {
    if (!_secureBroken) {
      try {
        final token = await _secure.read(key: _key);
        if (token != null && token.isNotEmpty) return token;
      } catch (_) {
        _secureBroken = true;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  @override
  Future<void> write(String token) async {
    if (!_secureBroken) {
      try {
        await _secure.write(key: _key, value: token);
        return;
      } catch (_) {
        _secureBroken = true;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
  }

  @override
  Future<void> clear() async {
    try {
      if (!kIsWeb) await _secure.delete(key: _key);
    } catch (_) {
      // Nothing useful to do: the fallback below still clears the local copy.
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

/// In-memory store for tests.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);

  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}
