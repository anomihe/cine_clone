import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../brand.dart';

enum AuthStatus { loading, signedOut, signedIn }

/// Holds the signed-in user and keeps the token in the device's secure storage.
class AuthController extends ChangeNotifier {
  AuthController(this.api, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage() {
    api.client.onUnauthorized = _expire;
  }

  final AppApi api;
  final FlutterSecureStorage _storage;

  static const _tokenKey = '${AppBrand.storagePrefix}.token';
  static const _userKey = '${AppBrand.storagePrefix}.user';

  AuthStatus status = AuthStatus.loading;
  User? user;

  /// Today's free plan allowance. Null until first loaded.
  FreeTierUsage? usage;

  /// Shown once on the sign-in screen after the session ends on its own.
  String? notice;

  Future<void> restore() async {
    try {
      final token = await _storage
          .read(key: _tokenKey)
          .timeout(const Duration(seconds: 5));
      final cached = await _storage
          .read(key: _userKey)
          .timeout(const Duration(seconds: 5));
      if (token == null || _expired(token)) {
        await _clear();
        return;
      }
      api.client.token = token;
      if (cached != null) user = User.fromJson(jsonDecode(cached));
      status = AuthStatus.signedIn;
      notifyListeners();
      await refreshUser();
    } on ApiException {
      // Offline or a server error: keep the cached user and carry on.
      // Unauthorized is handled by _expire.
    } catch (_) {
      await _clear();
    }
  }

  Future<void>? _pendingRefreshUser;

  Future<void> refreshUser() {
    if (_pendingRefreshUser != null) return _pendingRefreshUser!;
    final future = () async {
      final fresh = await api.me();
      user = fresh;
      await _storage.write(key: _userKey, value: jsonEncode(fresh.toJson()));
      notifyListeners();
    }();
    refreshUsage();
    _pendingRefreshUser = future;
    return future.whenComplete(() => _pendingRefreshUser = null);
  }

  Future<void> login(String email, String password) =>
      _signIn(api.login(email.trim(), password));

  Future<void> register(String name, String email, String password) =>
      _signIn(api.register(name.trim(), email.trim(), password));

  /// Step 1 of hardened registration: validates PoW challenge and dispatches a 6-digit email OTP.
  Future<RegistrationChallengeSent> initiateRegistration({
    required String name,
    required String email,
    required String password,
    required String challengeId,
    required String powSolution,
    String? turnstileToken,
    String? appCheckToken,
  }) => api.initiateRegistration(
    name: name.trim(),
    email: email.trim(),
    password: password,
    challengeId: challengeId,
    powSolution: powSolution,
    turnstileToken: turnstileToken,
    appCheckToken: appCheckToken,
  );

  /// Step 2 of hardened registration: verifies the 6-digit OTP and signs the user in.
  Future<void> verifyRegistration(String email, String code) =>
      _signIn(api.verifyRegistration(email: email.trim(), code: code.trim()));

  Future<void> _signIn(Future<AuthResult> call) async {
    final res = await call;
    api.client.token = res.token;
    user = res.user;
    notice = null;
    status = AuthStatus.signedIn;
    await _storage.write(key: _tokenKey, value: res.token);
    await _storage.write(key: _userKey, value: jsonEncode(res.user.toJson()));
    notifyListeners();
    refreshUsage();
  }

  /// Reloads today's allowance. Failures keep the last known value: the
  /// server still enforces the limits.
  Future<void> refreshUsage() async {
    try {
      usage = await api.usage();
      notifyListeners();
    } catch (_) {
      // Offline or older backend.
    }
  }

  Future<void> logout() => _clear();

  /// Deletes the account on the server, then signs out and forgets the saved
  /// session. Throws (and stays signed in) if the server refuses.
  Future<void> deleteAccount(String password) async {
    await api.deleteAccount(password: password);
    // Set before signing out so the log in screen shows it straight away.
    notice = 'Your account has been deleted.';
    await _clear();
  }

  void _expire() {
    if (status != AuthStatus.signedIn) return;
    notice = 'Your session has ended. Please log in again.';
    _clear();
  }

  Future<void> _clear() async {
    api.client.token = null;
    user = null;
    usage = null;
    status = AuthStatus.signedOut;
    notifyListeners();
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (_) {
      // Nothing to clean up.
    }
  }

  /// True when the JWT's own expiry has passed.
  static bool _expired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload['exp'];
      if (exp is! num) return false;
      return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp;
    } catch (_) {
      return false;
    }
  }
}
