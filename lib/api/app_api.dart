import 'dart:typed_data';

import 'api_client.dart';
import 'models.dart';

/// The backend REST API (v1), typed for the app.
class AppApi {
  AppApi(this.client);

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

  /// Fetches a single-use SHA-256 Proof-of-Work challenge before initiating registration.
  Future<AuthChallenge> authChallenge() async => AuthChallenge.fromJson(
    await client.send('GET', '/auth/challenge', anonymous: true),
  );

  /// Step 1 of hardened registration: submits Proof-of-Work + empty honeypot and triggers 6-digit email OTP.
  Future<RegistrationChallengeSent> initiateRegistration({
    required String name,
    required String email,
    required String password,
    required String challengeId,
    required String powSolution,
    String website = '',
    String? turnstileToken,
    String? appCheckToken,
  }) async => RegistrationChallengeSent.fromJson(
    await client.post(
      '/auth/register/initiate',
      body: {
        'name': name,
        'email': email,
        'password': password,
        'challengeId': challengeId,
        'powSolution': powSolution,
        'website': website,
        if (turnstileToken != null && turnstileToken.isNotEmpty)
          'turnstileToken': turnstileToken,
      },
      headers: {
        if (appCheckToken != null && appCheckToken.isNotEmpty)
          'X-Firebase-AppCheck': appCheckToken,
      },
      anonymous: true,
    ),
  );

  /// Step 2 of hardened registration: verifies the 6-digit OTP to create the account and issue a token.
  Future<AuthResult> verifyRegistration({
    required String email,
    required String code,
  }) async => AuthResult.fromJson(
    await client.post(
      '/auth/register/verify',
      body: {'email': email, 'code': code},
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

  Future<Script> generateScript(
    String idea, {
    String? sessionId,
    int? targetDurationSec,
  }) async => Script.fromJson(
    await client.post(
      '/scripts/generate',
      body: {
        'idea': idea,
        'sessionId': ?sessionId,
        'targetDurationSec': ?targetDurationSec,
      },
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

  /* ---------------- Explore & Flow Images ("Ingredients") ---------------- */

  Future<List<ShowcaseItem>> explore() async {
    // The backend requires a signed-in user for the showcase (auth:sanctum).
    final res = await client.get('/explore');
    return unwrapList(res, ['showcase']).map(ShowcaseItem.fromJson).toList();
  }

  Future<List<FlowImage>> images({
    String? sessionId,
    bool ingredientsOnly = false,
  }) async {
    final res = await client.get(
      '/images',
      query: {
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (ingredientsOnly) 'ingredientsOnly': '1',
      },
    );
    return unwrapList(res, ['items']).map(FlowImage.fromJson).toList();
  }

  Future<FlowImage> generateImage({
    required String prompt,
    VideoShape aspectRatio = VideoShape.landscape,
    String? stylePreset,
    bool isIngredient = false,
    String? label,
    String? sessionId,
    String? scriptId,
  }) async => FlowImage.fromJson(
    await client.post(
      '/images/generate',
      body: {
        'prompt': prompt,
        'aspectRatio': aspectRatio.api,
        if (stylePreset != null && stylePreset.isNotEmpty)
          'stylePreset': stylePreset,
        'isIngredient': isIngredient,
        if (label != null && label.isNotEmpty) 'label': label,
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (scriptId != null && scriptId.isNotEmpty) 'scriptId': scriptId,
      },
    ),
  );

  Future<FlowImage> updateImage(
    String id, {
    bool? isIngredient,
    String? label,
  }) async => FlowImage.fromJson(
    await client.patch(
      '/images/${_id(id)}',
      body: {'isIngredient': ?isIngredient, 'label': ?label},
    ),
  );

  Future<void> deleteImage(String id) => client.delete('/images/${_id(id)}');

  Uri imageFileUrl(String id) => client.uri('/images/${_id(id)}/file');

  Future<Uint8List> imageBytes(String id) =>
      client.bytes('/images/${_id(id)}/file');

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

  /// Google-Flow direct Text-to-Video / Frame-to-Video / Ingredients-to-Video creation.
  Future<VideoJob> createFlowVideo({
    String? prompt,
    String? scriptId,
    String? sessionId,
    String? sourceImageId,
    List<String> ingredientImageIds = const [],
    CameraMotion cameraMovement = CameraMotion.auto,
    required VideoShape aspectRatio,
    required int durationSec,
    required String idempotencyKey,
  }) async => VideoJob.fromJson(
    await client.post(
      '/videos',
      body: {
        if (scriptId != null && scriptId.isNotEmpty) 'scriptId': scriptId,
        if (prompt != null && prompt.trim().isNotEmpty) 'prompt': prompt.trim(),
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (sourceImageId != null && sourceImageId.isNotEmpty)
          'sourceImageId': sourceImageId,
        if (ingredientImageIds.isNotEmpty)
          'ingredientImageIds': ingredientImageIds,
        'cameraMovement': cameraMovement.api,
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

  /// Today's free plan allowance and usage.
  Future<FreeTierUsage> usage() async =>
      FreeTierUsage.fromJson(await client.get('/usage'));

  Future<Preferences> preferences() async =>
      Preferences.fromJson(await client.get('/user/preferences'));

  Future<Preferences> updatePreferences(Preferences p) async =>
      Preferences.fromJson(
        await client.put('/user/preferences', body: p.toJson()),
      );

  /* ---------------- Reporting ---------------- */

  /// Reports offensive AI-generated content for review.
  /// [targetType] is VIDEO, IMAGE, SCRIPT or CHAT_MESSAGE; [reason] is a key of
  /// `reportReasons` in widgets/report_sheet.dart.
  Future<void> reportContent({
    required String targetType,
    String? targetId,
    required String reason,
    String? details,
  }) => client.post(
    '/reports',
    body: {
      'targetType': targetType,
      if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
      'reason': reason,
      if (details != null && details.trim().isNotEmpty)
        'details': details.trim(),
    },
  );

  /* ---------------- History ---------------- */

  Future<StudioLibrarySnapshot> studioLibrary() async {
    final res = await client.get('/history');
    final m = res is Map<String, dynamic> ? res : const <String, dynamic>{};
    final scripts = unwrapList(m['scripts']).map(Script.fromJson).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final videos = unwrapList(m['videos']).map(VideoJob.fromJson).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final images = unwrapList(m['images']).map(FlowImage.fromJson).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final byScript = <String, List<VideoJob>>{};
    for (final v in videos) {
      if (v.scriptId.isNotEmpty) {
        byScript.putIfAbsent(v.scriptId, () => []).add(v);
      }
    }
    final entries = scripts
        .map((s) => HistoryEntry(s, byScript[s.id] ?? const []))
        .toList();
    return StudioLibrarySnapshot(
      scripts: scripts,
      videos: videos,
      images: images,
      entries: entries,
    );
  }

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
