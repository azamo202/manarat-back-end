import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/utils/json.dart';
import '../../models/user.dart';

enum AuthStatus {
  /// The stored session has not been checked yet (app start).
  unknown,
  guest,
  signedIn,
}

class AuthState {
  const AuthState({required this.status, this.user});

  const AuthState.unknown() : this(status: AuthStatus.unknown);
  const AuthState.guest() : this(status: AuthStatus.guest);

  final AuthStatus status;
  final AppUser? user;

  bool get isSignedIn => status == AuthStatus.signedIn && user != null;
  bool get isAdmin => user?.isAdmin ?? false;
  bool get isReady => status != AuthStatus.unknown;
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Owns the session: restores it on start, signs in/out and keeps the API
/// client's token in step.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final client = ref.watch(apiClientProvider);
    client.onSessionExpired = _expire;
    ref.onDispose(() => client.onSessionExpired = null);
    Future.microtask(_restore);
    return const AuthState.unknown();
  }

  ApiClient get _client => ref.read(apiClientProvider);

  Future<void> _restore() async {
    try {
      final token = await ref.read(tokenStoreProvider).read();
      if (token == null || token.isEmpty) {
        state = const AuthState.guest();
        return;
      }
      _client.token = token;
      final user = AppUser.fromJson(await _client.getMap('/user'));
      state = AuthState(status: AuthStatus.signedIn, user: user);
    } on ApiException catch (error) {
      // Offline at start-up: keep the token for the next launch, but the
      // user browses as a guest for now. A rejected token is discarded.
      if (error.isUnauthorized) await _forget();
      _client.token = null;
      state = const AuthState.guest();
    } catch (_) {
      _client.token = null;
      state = const AuthState.guest();
    }
  }

  Future<void> login({required String email, required String password}) async {
    final response = asMap(await _client.post('/login', body: {
      'email': email.trim(),
      'password': password,
      'device_name': 'manarat-app',
    }));
    await _accept(response);
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String city,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = asMap(await _client.post('/register', body: {
      'full_name': fullName.trim(),
      'email': email.trim(),
      'phone_number': phoneNumber.trim(),
      'city': city.trim(),
      'password': password,
      'password_confirmation': passwordConfirmation,
      'device_name': 'manarat-app',
    }));
    await _accept(response);
  }

  Future<String> updateProfile({required String fullName, required String phoneNumber, required String city}) async {
    final response = asMap(await _client.put('/user', body: {
      'full_name': fullName.trim(),
      'phone_number': phoneNumber.trim(),
      'city': city.trim(),
    }));
    state = AuthState(status: AuthStatus.signedIn, user: AppUser.fromJson(asMap(response['user'])));
    return asString(response['message'], 'تم تحديث بياناتك.');
  }

  Future<String> updatePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async {
    final response = asMap(await _client.put('/user/password', body: {
      'current_password': current,
      'password': password,
      'password_confirmation': confirmation,
    }));
    return asString(response['message'], 'تم تغيير كلمة المرور.');
  }

  Future<void> logout() async {
    try {
      await _client.post('/logout');
    } on ApiException {
      // The local session is cleared regardless: signing out must always work.
    }
    await _forget();
    _client.token = null;
    state = const AuthState.guest();
  }

  Future<void> _accept(Json response) async {
    final token = asString(response['token']);
    if (token.isEmpty) throw const ApiException('تعذّر إنشاء الجلسة. حاول مرة أخرى.');
    _client.token = token;
    await ref.read(tokenStoreProvider).write(token);
    state = AuthState(status: AuthStatus.signedIn, user: AppUser.fromJson(asMap(response['user'])));
  }

  /// The server rejected the token mid-session.
  void _expire() {
    if (!state.isSignedIn) return;
    _client.token = null;
    state = const AuthState.guest();
    unawaited(_forget());
  }

  Future<void> _forget() async {
    try {
      await ref.read(tokenStoreProvider).clear();
    } catch (_) {
      // Storage failures must not block signing out.
    }
  }
}
