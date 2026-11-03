import 'dart:typed_data';

import 'api_client.dart';
import 'models.dart';

/// The Televoris REST API (v1), typed for the app.
class TelevorisApi {
  TelevorisApi(this.client);

  final ApiClient client;

  String _id(String v) => Uri.encodeComponent(v);

  /* ---------------- Auth ---------------- */

  Future<AuthResult> login(String email, String password) async =>
      AuthResult.fromJson(
        await client.post(
          '/auth/login',
          body: {'email': email, 'password': password},
          anonymous: true,
        ),
      );

  Future<AuthResult> register(
    String name,
    String email,
    String password,
  ) async => AuthResult.fromJson(
    await client.post(
      '/auth/register',
      body: {'name': name, 'email': email, 'password': password},
      anonymous: true,
    ),
  );

  Future<void> forgotPassword(String email) => client.post(
    '/auth/forgot-password',
    body: {'email': email},
    anonymous: true,
  );

  Future<void> resetPassword(String token, String newPassword) => client.post(
    '/auth/reset-password',
    body: {'token': token, 'newPassword': newPassword},
    anonymous: true,
  );

  Future<User>? _pendingMe;

  Future<User> me() {
    if (_pendingMe != null) return _pendingMe!;
    final future = () async {
      return User.fromJson(await client.get('/auth/me'));
    }();
    _pendingMe = future;
    return future.whenComplete(() => _pendingMe = null);
  }

  /// SAMPLE endpoint for permanently deleting the signed-in account. The
  /// backend doesn't have this yet: confirm the real path with the backend
  /// team and change it here only.
  ///
  /// Expected contract:
  /// ```
  /// DELETE /api/v1/auth/me
  /// Authorization: Bearer <token>
  /// Body: {"password": "<current password>"}
  /// 204 No Content (or 200)  account and all its data erased
  /// 403 Forbidden            password is wrong
  /// 401 Unauthorized         token invalid/expired (the app signs out, so
  ///                          never use 401 for a wrong password)
  /// 404                      endpoint not deployed yet
  /// ```
  static const deleteAccountPath = '/auth/me';

  /// Permanently deletes the account. The password is re-checked by the
  /// server so a stolen, unlocked phone can't delete the account alone.
  Future<void> deleteAccount({required String password}) =>
      client.send('DELETE', deleteAccountPath, body: {'password': password});

  /* ---------------- Chat ---------------- */

  Future<ChatReply> chat(String message, {String? sessionId}) async =>
      ChatReply.fromJson(
        await client.post(
          '/chat',
          body: {'message': message, 'sessionId': ?sessionId},
        ),
      );

  Future<List<ChatSession>> chatSessions() async =>
      unwrapList(await client.get('/chat/sessions'), [
          'sessions',
        ]).map(ChatSession.fromJson).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Future<List<ChatMessage>> chatMessages(String sessionId) async {
    final res = await client.get('/chat/sessions/${_id(sessionId)}');
    final list = res is Map<String, dynamic> && res['messages'] is List
        ? res['messages'] as List
        : unwrapList(res, ['messages']);
    return list
        .map(ChatMessage.fromJson)
        .where((m) => m.role != 'system')
        .toList();
  }

  /* ---------------- Scripts ---------------- */

  Future<Script> generateScript(String idea, {String? sessionId}) async =>
      Script.fromJson(
        await client.post(
          '/scripts/generate',
          body: {'idea': idea, 'sessionId': ?sessionId},
        ),
      );

  Future<Script> getScript(String id) async =>
      Script.fromJson(await client.get('/scripts/${_id(id)}'));

  Future<Script> updateScript(Script s) async => Script.fromJson(
    await client.put(
      '/scripts/${_id(s.id)}',
      body: {
        'title': s.title,
        'scenes': [
          for (var i = 0; i < s.scenes.length; i++) s.scenes[i].toJson(i),
        ],
      },
    ),
  );

  /* ---------------- Videos ---------------- */

  Future<VideoOptions> videoOptions() async {
    final results = await Future.wait([client.get('/videos/options'), me()]);
    return VideoOptions.fromJson(results[0], results[1] as User);
  }

  Future<VideoJob> createVideo({
    required String scriptId,
    required VideoShape aspectRatio,
    required int durationSec,
    required String idempotencyKey,
  }) async => VideoJob.fromJson(
    await client.post(
      '/videos',
      body: {
        'scriptId': scriptId,
        'aspectRatio': aspectRatio.api,
        'durationSec': durationSec,
      },
      headers: {'X-Idempotency-Key': idempotencyKey},
    ),
  );

  Future<VideoJob> video(String id) async =>
      VideoJob.fromJson(await client.get('/videos/${_id(id)}'));

  /// URL the video player streams from; needs [ApiClient.authHeaders].
  Uri videoFileUrl(String id) => client.uri('/videos/${_id(id)}/file');

  Future<Uint8List> videoFile(String id) =>
      client.bytes('/videos/${_id(id)}/file');

  /* ---------------- Plans and preferences ---------------- */

  Future<PlanCatalog> plans() async =>
      PlanCatalog.fromJson(await client.get('/plans'));

  /// Confirms an on-chain payment for [planId] by its transaction hash; the backend raises the quota.
  Future<PaymentResult> verifyPayment(String planId, String txHash) async =>
      PaymentResult.fromJson(
        await client.post(
          '/payments/verify-hash',
          body: {'planId': planId, 'txHash': txHash},
        ),
      );

  Future<List<Payment>> paymentHistory() async =>
      unwrapList(await client.get('/payments/history'), [
          'items',
        ]).map(Payment.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Null when the account has no subscription record yet.
  Future<Subscription?> mySubscription() async {
    final res = await client.get('/plans/my-subscription');
    return res is Map<String, dynamic> ? Subscription.fromJson(res) : null;
  }

  Future<Preferences> preferences() async =>
      Preferences.fromJson(await client.get('/user/preferences'));

  Future<Preferences> updatePreferences(Preferences p) async =>
      Preferences.fromJson(
        await client.put('/user/preferences', body: p.toJson()),
      );

  /* ---------------- History ---------------- */

  Future<List<HistoryEntry>> history() async {
    final res = await client.get('/history');
    final m = res is Map<String, dynamic> ? res : const <String, dynamic>{};
    final scripts = unwrapList(m['scripts']).map(Script.fromJson).toList();
    final videos = unwrapList(m['videos']).map(VideoJob.fromJson).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final byScript = <String, List<VideoJob>>{};
    for (final v in videos) {
      byScript.putIfAbsent(v.scriptId, () => []).add(v);
    }
    return scripts
        .map((s) => HistoryEntry(s, byScript[s.id] ?? const []))
        .toList()
      ..sort((a, b) => b.script.updatedAt.compareTo(a.script.updatedAt));
  }
}
