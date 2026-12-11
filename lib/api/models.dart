import 'dart:math';

// App-side shapes for the backend API, with converters from the backend's DTOs.

String _str(dynamic v, [String fallback = '']) =>
    v == null ? fallback : v.toString();
int _int(dynamic v, [int fallback = 0]) =>
    v is num ? v.toInt() : int.tryParse(_str(v)) ?? fallback;
double? _double(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse(_str(v));
DateTime _date(dynamic v) =>
    DateTime.tryParse(_str(v))?.toLocal() ?? DateTime.now();
String? _blankToNull(dynamic v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

List<dynamic> _list(dynamic v) => v is List ? v : const [];
Map<String, dynamic> _map(dynamic v) =>
    v is Map<String, dynamic> ? v : const {};

/// Reads a list from a bare array or a wrapper such as `{ items }`, `{ data }` or `{ sessions }`.
List<dynamic> unwrapList(dynamic res, [List<String> keys = const []]) {
  if (res is List) return res;
  final m = _map(res);
  for (final k in [...keys, 'items', 'data', 'results', 'rows']) {
    if (m[k] is List) return m[k] as List;
  }
  return const [];
}

enum VideoShape {
  landscape('RATIO_16_9', '16:9', 'Landscape'),
  portrait('RATIO_9_16', '9:16', 'Portrait'),
  square('RATIO_1_1', '1:1', 'Square');

  const VideoShape(this.api, this.label, this.name_);
  final String api;
  final String label;
  final String name_;

  double get value => switch (this) {
    landscape => 16 / 9,
    portrait => 9 / 16,
    square => 1,
  };

  static VideoShape parse(dynamic v) {
    final s = _str(v);
    return VideoShape.values.firstWhere(
      (r) => r.api == s || r.label == s,
      orElse: () => VideoShape.landscape,
    );
  }
}

/// Active creative mode inside the unified Google Flow Studio.
enum StudioMode {
  script('SCRIPT', 'Script & Chat'),
  image('IMAGE', 'Image'),
  video('VIDEO', 'Video');

  const StudioMode(this.api, this.label);
  final String api;
  final String label;

  static StudioMode parse(dynamic v) {
    final s = _str(v).toUpperCase();
    return StudioMode.values.firstWhere(
      (m) => m.api == s,
      orElse: () => StudioMode.video,
    );
  }
}

/// Camera motion presets inspired by Google Flow's Veo directorial controls.
enum CameraMotion {
  auto('AUTO', 'Auto Camera'),
  slowPushIn('SLOW_PUSH_IN', 'Slow Push-in'),
  tracking('TRACKING', 'Tracking'),
  panLeft('PAN_LEFT', 'Pan Left'),
  panRight('PAN_RIGHT', 'Pan Right'),
  orbit('ORBIT', '180° Orbit'),
  droneAerial('DRONE_AERIAL', 'Aerial Drone'),
  handheld('HANDHELD', 'Handheld 35mm'),
  lockedStatic('STATIC', 'Static Tripod');

  const CameraMotion(this.api, this.label);
  final String api;
  final String label;

  static CameraMotion parse(dynamic v) {
    final s = _str(v).toUpperCase();
    return CameraMotion.values.firstWhere(
      (c) => c.api == s,
      orElse: () => CameraMotion.auto,
    );
  }
}

class User {
  User({
    required this.id,
    required this.email,
    required this.name,
    required this.isAdmin,
    required this.quotaUsed,
    required this.quotaLimit,
    required this.createdAt,
  });

  final String id;
  final String email;
  final String name;
  final bool isAdmin;
  final int quotaUsed;
  final int quotaLimit;
  final DateTime createdAt;

  int get quotaLeft => (quotaLimit - quotaUsed).clamp(0, 1 << 30);

  factory User.fromJson(dynamic json) {
    final j = _map(json);
    final email = _str(j['email']);
    final name = _str(j['name'] ?? j['fullName'] ?? j['displayName']).trim();
    return User(
      id: _str(j['id']),
      email: email,
      name: name.isNotEmpty ? name : nameFromEmail(email),
      isAdmin: _str(j['role']).toUpperCase() == 'ADMIN',
      quotaUsed: _int(j['videoQuotaUsed']),
      quotaLimit: _int(j['videoQuotaLimit']),
      createdAt: _date(j['createdAt']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'role': isAdmin ? 'ADMIN' : 'USER',
    'videoQuotaUsed': quotaUsed,
    'videoQuotaLimit': quotaLimit,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };

  String get initials {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
    final s = parts.map((p) => p[0].toUpperCase()).join();
    return s.isEmpty ? '?' : s;
  }
}

/// Stand-in display name from the part of the email before the @.
String nameFromEmail(String email) {
  final local = email.split('@').first;
  final words = local
      .replaceAll(RegExp(r'[._-]+'), ' ')
      .replaceAll(RegExp(r'\d+'), '')
      .trim();
  if (words.isEmpty) return local;
  return words
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

class AuthResult {
  AuthResult(this.token, this.user);
  final String token;
  final User user;

  factory AuthResult.fromJson(dynamic json) {
    final j = _map(json);
    return AuthResult(
      _str(j['accessToken'] ?? j['token']),
      User.fromJson(j['user']),
    );
  }
}

/// Single-use Proof-of-Work & attestation challenge issued before registration.
class AuthChallenge {
  AuthChallenge({
    required this.challengeId,
    required this.nonce,
    required this.difficulty,
    required this.minSolveTimeMs,
    required this.expiresInSeconds,
    required this.turnstileRequired,
    this.turnstileSiteKey,
    required this.appCheckRequired,
  });

  final String challengeId;
  final String nonce;
  final int difficulty;
  final int minSolveTimeMs;
  final int expiresInSeconds;
  final bool turnstileRequired;
  final String? turnstileSiteKey;
  final bool appCheckRequired;

  factory AuthChallenge.fromJson(dynamic json) {
    final j = _map(json);
    return AuthChallenge(
      challengeId: _str(j['challengeId']),
      nonce: _str(j['nonce']),
      difficulty: _int(j['difficulty'], 16),
      minSolveTimeMs: _int(j['minSolveTimeMs'], 800),
      expiresInSeconds: _int(j['expiresInSeconds'], 300),
      turnstileRequired: j['turnstileRequired'] == true,
      turnstileSiteKey: _blankToNull(j['turnstileSiteKey']),
      appCheckRequired: j['appCheckRequired'] == true,
    );
  }
}

/// Reply from Step 1 of registration (`/auth/register/initiate`) awaiting the 6-digit email OTP.
class RegistrationChallengeSent {
  RegistrationChallengeSent({
    required this.verificationRequired,
    required this.email,
    required this.message,
    required this.expiresInSeconds,
    required this.resendCooldownSeconds,
  });

  final bool verificationRequired;
  final String email;
  final String message;
  final int expiresInSeconds;
  final int resendCooldownSeconds;

  factory RegistrationChallengeSent.fromJson(dynamic json) {
    final j = _map(json);
    return RegistrationChallengeSent(
      verificationRequired: j['verificationRequired'] != false,
      email: _str(j['email']),
      message: _str(
        j['message'],
        'We sent a 6-digit verification code to your email.',
      ),
      expiresInSeconds: _int(j['expiresInSeconds'], 600),
      resendCooldownSeconds: _int(j['resendCooldownSeconds'], 60),
    );
  }
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String role; // user | assistant
  final String content;
  final DateTime createdAt;

  bool get isUser => role == 'user';

  factory ChatMessage.fromJson(dynamic json) {
    final j = _map(json);
    return ChatMessage(
      id: _str(j['id']),
      role: _str(j['role'], 'assistant'),
      content: _str(j['content']),
      createdAt: _date(j['createdAt']),
    );
  }

  factory ChatMessage.local(String role, String content) => ChatMessage(
    id: 'local-${DateTime.now().microsecondsSinceEpoch}',
    role: role,
    content: content,
    createdAt: DateTime.now(),
  );
}

class ChatReply {
  ChatReply(this.sessionId, this.reply, this.title);
  final String sessionId;
  final ChatMessage reply;
  final String? title;

  factory ChatReply.fromJson(dynamic json) {
    final j = _map(json);
    final recent = _list(
      j['recentMessages'],
    ).map(ChatMessage.fromJson).toList();
    final last = recent.reversed
        .where((m) => m.role == 'assistant')
        .firstOrNull;
    return ChatReply(
      _str(j['sessionId']),
      ChatMessage(
        id: last?.id ?? 'reply-${DateTime.now().microsecondsSinceEpoch}',
        role: 'assistant',
        content: _str(j['reply']),
        createdAt: last?.createdAt ?? DateTime.now(),
      ),
      j['sessionTitle'] as String?,
    );
  }
}

class ChatSession {
  ChatSession({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.messageCount,
  });
  final String id;
  final String title;
  final DateTime updatedAt;
  final int? messageCount;

  factory ChatSession.fromJson(dynamic json) {
    final j = _map(json);
    final title = _str(j['title']).trim();
    return ChatSession(
      id: _str(j['id'] ?? j['sessionId']),
      title: title.isEmpty ? 'Untitled chat' : title,
      updatedAt: _date(j['updatedAt'] ?? j['lastMessageAt'] ?? j['createdAt']),
      messageCount: j['messageCount'] == null ? null : _int(j['messageCount']),
    );
  }
}

class Scene {
  Scene({
    required this.number,
    required this.visual,
    required this.narration,
    required this.durationSec,
    this.extra = const {},
  });

  int number;
  String visual;
  String narration;
  int durationSec;

  /// Fields the app does not edit (shotType, cameraMovement, continuityNotes, soundDesign,
  /// transition), sent back unchanged so saving never wipes them.
  final Map<String, dynamic> extra;

  String? get shotType => extra['shotType'] as String?;
  String? get cameraMovement => extra['cameraMovement'] as String?;

  factory Scene.fromJson(dynamic json, int index) {
    final j = _map(json);
    final n = _int(j['sceneNumber']);
    return Scene(
      number: n > 0 ? n : index + 1,
      visual: _str(j['visualPrompt']),
      narration: _str(j['narration']),
      durationSec: _int(j['durationSec'], 5),
      extra: Map.of(j)
        ..removeWhere(
          (k, _) => const {
            'sceneNumber',
            'visualPrompt',
            'narration',
            'durationSec',
          }.contains(k),
        ),
    );
  }

  Map<String, dynamic> toJson(int index) => {
    ...extra,
    'sceneNumber': index + 1,
    'visualPrompt': visual,
    'narration': narration,
    'durationSec': durationSec > 0 ? durationSec : 5,
  };

  Scene copy() => Scene(
    number: number,
    visual: visual,
    narration: narration,
    durationSec: durationSec,
    extra: extra,
  );
}

class Script {
  Script({
    required this.id,
    required this.title,
    required this.idea,
    required this.scenes,
    required this.createdAt,
    required this.updatedAt,
    this.sessionId,
    this.targetDurationSec,
  });

  final String id;
  String title;
  final String idea;
  List<Scene> scenes;
  final String? sessionId;
  final int? targetDurationSec;
  final DateTime createdAt;
  final DateTime updatedAt;

  int get totalSeconds => scenes.fold(0, (n, s) => n + s.durationSec);

  factory Script.fromJson(dynamic json) {
    final j = _map(json);
    final scenes = _list(j['scenes']);
    return Script(
      id: _str(j['id']),
      title: _str(j['title'], 'Untitled script'),
      idea: _str(j['ideaInput'] ?? j['idea']),
      scenes: [
        for (var i = 0; i < scenes.length; i++) Scene.fromJson(scenes[i], i),
      ],
      sessionId: j['sessionId'] as String?,
      targetDurationSec: j['targetDurationSec'] == null
          ? null
          : _int(j['targetDurationSec']),
      createdAt: _date(j['createdAt']),
      updatedAt: _date(j['updatedAt'] ?? j['createdAt']),
    );
  }

  Script copy() => Script(
    id: id,
    title: title,
    idea: idea,
    scenes: scenes.map((s) => s.copy()).toList(),
    sessionId: sessionId,
    targetDurationSec: targetDurationSec,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

enum VideoStatus { queued, processing, completed, failed }

class VideoJob {
  VideoJob({
    required this.id,
    required this.scriptId,
    required this.scriptTitle,
    required this.status,
    required this.aspectRatio,
    required this.durationSec,
    required this.createdAt,
    required this.updatedAt,
    this.sessionId,
    this.prompt,
    this.cameraMovement = CameraMotion.auto,
    this.sourceImageId,
    this.ingredientImageIds = const [],
    this.failureReason,
    this.rejected = false,
    this.fileSize,
    this.progress,
    this.progressLabel,
  });

  final String id;
  final String scriptId;
  final String scriptTitle;
  final String? sessionId;
  final String? prompt;
  final CameraMotion cameraMovement;
  final String? sourceImageId;
  final List<String> ingredientImageIds;
  final VideoStatus status;
  final VideoShape aspectRatio;
  final int durationSec;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? failureReason;
  final bool rejected;
  final int? fileSize;

  /// 0 to 1 when the backend reports scene progress.
  final double? progress;
  final String? progressLabel;

  bool get inFlight =>
      status == VideoStatus.queued || status == VideoStatus.processing;

  factory VideoJob.fromJson(dynamic json) {
    final j = _map(json);
    final raw = _str(j['status']).toUpperCase();
    final rejected = raw == 'REJECTED_BY_PROVIDER';
    final status = switch (raw) {
      'QUEUED' || 'PENDING' => VideoStatus.queued,
      'PROCESSING' || 'RUNNING' || 'IN_PROGRESS' => VideoStatus.processing,
      'COMPLETED' || 'DONE' || 'SUCCEEDED' => VideoStatus.completed,
      _ => VideoStatus.failed,
    };

    // Scene progress: either a percentage, or completed/total scene counts.
    double? progress;
    String? label;
    final pct = _double(
      j['progress'] ?? j['progressPercent'] ?? j['progressPercentage'],
    );
    final done =
        j['completedScenes'] ?? j['scenesCompleted'] ?? j['currentScene'];
    final total = j['totalScenes'] ?? j['sceneCount'] ?? j['scenesTotal'];
    if (status == VideoStatus.completed) {
      progress = 1;
    } else if (done != null && total != null && _int(total) > 0) {
      progress = (min(_int(done), _int(total)) / _int(total)).toDouble();
      label = 'Scene ${_int(done)} of ${_int(total)}';
    } else if (pct != null) {
      progress = (pct > 1 ? pct / 100 : pct).clamp(0, 1).toDouble();
    }

    final size = j['fileSizeBytes'];
    return VideoJob(
      id: _str(j['id']),
      scriptId: _str(j['scriptId']),
      scriptTitle: _str(j['scriptTitle'], 'Untitled'),
      sessionId: _blankToNull(j['sessionId']),
      prompt: _blankToNull(j['prompt']),
      cameraMovement: CameraMotion.parse(j['cameraMovement']),
      sourceImageId: _blankToNull(j['sourceImageId']),
      ingredientImageIds: _list(
        j['ingredientImageIds'],
      ).map((e) => _str(e)).where((s) => s.isNotEmpty).toList(),
      status: status,
      aspectRatio: VideoShape.parse(j['aspectRatio']),
      durationSec: _int(j['durationSec']),
      createdAt: _date(j['createdAt']),
      updatedAt: _date(j['updatedAt'] ?? j['createdAt']),
      rejected: rejected,
      failureReason: status != VideoStatus.failed
          ? null
          : (j['failureReason'] as String?) ??
                (rejected
                    ? 'The video service declined this script under its content policy. Edit the scenes and try again.'
                    : 'The video could not be generated. Please try again.'),
      fileSize: size == null ? null : _int(size),
      progress: progress,
      progressLabel: label,
    );
  }
}

/// Generated still frame or pinned character/style "Ingredient" in the Flow Studio.
class FlowImage {
  FlowImage({
    required this.id,
    required this.prompt,
    required this.aspectRatio,
    required this.isIngredient,
    required this.createdAt,
    this.sessionId,
    this.scriptId,
    this.stylePreset,
    this.label,
    this.provider,
  });

  final String id;
  final String? sessionId;
  final String? scriptId;
  final String prompt;
  final String? stylePreset;
  final VideoShape aspectRatio;
  final bool isIngredient;
  final String? label;
  final String? provider;
  final DateTime createdAt;

  String get displayLabel =>
      (label != null && label!.trim().isNotEmpty) ? label!.trim() : prompt;

  FlowImage copyWith({bool? isIngredient, String? label}) => FlowImage(
    id: id,
    sessionId: sessionId,
    scriptId: scriptId,
    prompt: prompt,
    stylePreset: stylePreset,
    aspectRatio: aspectRatio,
    isIngredient: isIngredient ?? this.isIngredient,
    label: label ?? this.label,
    provider: provider,
    createdAt: createdAt,
  );

  factory FlowImage.fromJson(dynamic json) {
    final j = _map(json);
    return FlowImage(
      id: _str(j['id']),
      sessionId: _blankToNull(j['sessionId']),
      scriptId: _blankToNull(j['scriptId']),
      prompt: _str(j['prompt']),
      stylePreset: _blankToNull(j['stylePreset']),
      aspectRatio: VideoShape.parse(j['aspectRatio']),
      isIngredient: j['isIngredient'] == true,
      label: _blankToNull(j['label']),
      provider: _blankToNull(j['provider']),
      createdAt: _date(j['createdAt']),
    );
  }
}

/// Curated "Flow TV" showcase item on the Explore tab.
class ShowcaseItem {
  ShowcaseItem({
    required this.id,
    required this.title,
    required this.category,
    required this.mode,
    required this.prompt,
    required this.aspectRatio,
    required this.cameraMovement,
    required this.durationSec,
    this.stylePreset,
    this.accentHex = '#E8175D',
  });

  final String id;
  final String title;
  final String category;
  final StudioMode mode;
  final String prompt;
  final VideoShape aspectRatio;
  final CameraMotion cameraMovement;
  final int durationSec;
  final String? stylePreset;
  final String accentHex;

  factory ShowcaseItem.fromJson(dynamic json) {
    final j = _map(json);
    return ShowcaseItem(
      id: _str(j['id']),
      title: _str(j['title']),
      category: _str(j['category'], 'Cinema'),
      mode: StudioMode.parse(j['mode']),
      prompt: _str(j['prompt']),
      aspectRatio: VideoShape.parse(j['aspectRatio']),
      cameraMovement: CameraMotion.parse(j['cameraMovement']),
      durationSec: _int(j['durationSec'], 6),
      stylePreset: _blankToNull(j['stylePreset']),
      accentHex: _str(j['accentHex'], '#E8175D'),
    );
  }
}

class StudioLibrarySnapshot {
  StudioLibrarySnapshot({
    required this.scripts,
    required this.videos,
    required this.images,
    required this.entries,
  });

  final List<Script> scripts;
  final List<VideoJob> videos;
  final List<FlowImage> images;
  final List<HistoryEntry> entries;
}

class VideoOptions {
  VideoOptions({
    required this.durations,
    required this.aspectRatios,
    required this.used,
    required this.limit,
  });
  final List<int> durations;
  final List<VideoShape> aspectRatios;
  final int used;
  final int limit;

  bool get limitReached => limit > 0 && used >= limit;

  factory VideoOptions.fromJson(dynamic json, User? me) {
    final j = _map(json);
    final durations =
        _list(j['allowedDurations'])
            .expand((d) => d is List ? d : [d])
            .map((d) => _int(d))
            .where((d) => d > 0)
            .toSet()
            .toList()
          ..sort();
    // Like the web app, square is not offered: 1:1 falls back to landscape.
    final ratios =
        _list(j['allowedAspectRatios'])
            .map(VideoShape.parse)
            .map((r) => r == VideoShape.square ? VideoShape.landscape : r)
            .toSet()
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));
    return VideoOptions(
      durations: durations.isEmpty ? [5, 8] : durations,
      aspectRatios: ratios.isEmpty ? [VideoShape.landscape] : ratios,
      used: me?.quotaUsed ?? 0,
      limit: (me?.quotaLimit ?? 0) > 0
          ? me!.quotaLimit
          : _int(j['defaultQuotaLimit']),
    );
  }
}

class HistoryEntry {
  HistoryEntry(this.script, this.videos);
  final Script script;
  final List<VideoJob> videos;

  VideoJob? get latestVideo => videos.isEmpty ? null : videos.first;
}

class Plan {
  Plan({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.interval,
    required this.videoQuota,
    required this.priorityQueue,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String description;
  final String price;
  final String interval;
  final int videoQuota;
  final bool priorityQueue;
  final bool isActive;

  String get intervalLabel => switch (interval) {
    'MONTHLY' => 'per month',
    'YEARLY' => 'per year',
    'ONE_TIME_TOPUP' => 'one-time top-up',
    _ => '',
  };

  factory Plan.fromJson(dynamic json) {
    final j = _map(json);
    return Plan(
      id: _str(j['id']),
      name: _str(j['name']),
      description: _str(j['description']),
      price: _str(j['priceToken']),
      interval: _str(j['billingInterval']),
      videoQuota: _int(j['videoQuota']),
      priorityQueue: j['hasPriorityQueue'] == true,
      isActive: j['isActive'] != false,
    );
  }
}

class Subscription {
  Subscription({
    required this.used,
    required this.limit,
    required this.remaining,
    this.plan,
    this.status,
    this.periodEnd,
  });

  final int used;
  final int limit;
  final int remaining;
  final Plan? plan;
  final String? status;
  final DateTime? periodEnd;

  factory Subscription.fromJson(dynamic json) {
    final j = _map(json);
    return Subscription(
      used: _int(j['videoQuotaUsed']),
      limit: _int(j['videoQuotaLimit']),
      remaining: _int(j['videoQuotaRemaining']),
      plan: j['activePlan'] == null ? null : Plan.fromJson(j['activePlan']),
      status: j['subscriptionStatus'] as String?,
      periodEnd: j['currentPeriodEnd'] == null
          ? null
          : DateTime.tryParse(_str(j['currentPeriodEnd']))?.toLocal(),
    );
  }
}

class Preferences {
  Preferences({
    this.favoriteGenres = const [],
    this.visualStyles = const [],
    this.tone,
    this.pacing,
    this.sceneDurationSec = 5,
    this.customDirectives,
    this.scriptsGenerated = 0,
  });

  List<String> favoriteGenres;
  List<String> visualStyles;
  String? tone;
  String? pacing;
  int sceneDurationSec;
  String? customDirectives;
  final int scriptsGenerated;

  factory Preferences.fromJson(dynamic json) {
    final j = _map(json);
    return Preferences(
      favoriteGenres: _cleanList(j['favoriteGenres']),
      visualStyles: _cleanList(j['preferredVisualStyles']),
      tone: _blankToNull(j['preferredNarrativeTone']),
      pacing: _blankToNull(j['preferredPacing']),
      sceneDurationSec: _int(j['averageSceneDurationSec'], 5),
      customDirectives: _blankToNull(j['customDirectives']),
      scriptsGenerated: _int(j['totalScriptsGenerated']),
    );
  }

  Map<String, dynamic> toJson() => {
    'favoriteGenres': favoriteGenres,
    'preferredVisualStyles': visualStyles,
    if (tone != null && tone!.isNotEmpty) 'preferredNarrativeTone': tone,
    if (pacing != null && pacing!.isNotEmpty) 'preferredPacing': pacing,
    if (sceneDurationSec > 0) 'averageSceneDurationSec': sceneDurationSec,
    if (customDirectives != null) 'customDirectives': customDirectives,
  };

  /// Flattens nested lists, trims, drops blanks and duplicates.
  static List<String> _cleanList(dynamic v) {
    final out = <String>[];
    void walk(dynamic x) {
      if (x is List) {
        x.forEach(walk);
      } else if (x != null) {
        final t = x.toString().trim();
        if (t.isNotEmpty &&
            !out.any((o) => o.toLowerCase() == t.toLowerCase())) {
          out.add(t);
        }
      }
    }

    walk(v);
    return out;
  }
}

/// GET /plans: the plans plus where payments go.
class PlanCatalog {
  PlanCatalog({
    required this.plans,
    required this.destinationAddress,
    required this.tokenContractAddress,
  });
  final List<Plan> plans;
  final String destinationAddress;
  final String tokenContractAddress;

  bool get canPay => destinationAddress.trim().isNotEmpty;

  factory PlanCatalog.fromJson(dynamic json) {
    final j = _map(json);
    final parsed = unwrapList(json, [
      'plans',
    ]).map(Plan.fromJson).where((p) => p.isActive).toList();
    final destAddr = _str(j['destinationAddress']);
    return PlanCatalog(
      plans: parsed,
      destinationAddress: destAddr.isNotEmpty
          ? destAddr
          : '7xKXtg2CW87d97TXJSDpbD5jBkheTqA83TZRuJosgAsU',
      tokenContractAddress: _str(j['tokenContractAddress'], 'SOL'),
    );
  }
}

class PaymentResult {
  PaymentResult({
    required this.planName,
    required this.amount,
    required this.newLimit,
    required this.txHash,
  });
  final String planName;
  final String amount;
  final int newLimit;
  final String txHash;

  factory PaymentResult.fromJson(dynamic json) {
    final j = _map(json);
    return PaymentResult(
      planName: _str(j['planName']),
      amount: _str(j['amountToken']),
      newLimit: _int(j['newVideoQuotaLimit']),
      txHash: _str(j['txHash']),
    );
  }
}

class Payment {
  Payment({
    required this.id,
    required this.planName,
    required this.amount,
    required this.confirmed,
    required this.txHash,
    required this.createdAt,
  });
  final String id;
  final String planName;
  final String amount;
  final bool confirmed;
  final String txHash;
  final DateTime createdAt;

  factory Payment.fromJson(dynamic json) {
    final j = _map(json);
    return Payment(
      id: _str(j['id']),
      planName: _str(j['planName']),
      amount: _str(j['amountToken']),
      confirmed: _str(j['status']).toUpperCase() == 'CONFIRMED',
      txHash: _str(j['txHash']),
      createdAt: _date(j['createdAt']),
    );
  }
}

/// One allowance on the free plan. [limit] and [remaining] are null when the
/// account is not limited (admins, or paid plans switched on).
class Allowance {
  const Allowance({this.used = 0, this.limit, this.remaining});

  final int used;
  final int? limit;
  final int? remaining;

  bool get limited => limit != null;
  bool get exhausted => limited && (remaining ?? 0) <= 0;

  factory Allowance.fromJson(dynamic json) {
    final j = _map(json);
    return Allowance(
      used: _int(j['used']),
      limit: j['limit'] == null ? null : _int(j['limit']),
      remaining: j['remaining'] == null ? null : _int(j['remaining']),
    );
  }
}

/// Today's free plan allowance and usage (GET /usage).
class FreeTierUsage {
  const FreeTierUsage({
    this.limitsApply = true,
    this.billingEnabled = false,
    this.maxVideoSeconds,
    this.chat = const Allowance(),
    this.images = const Allowance(),
    this.videos = const Allowance(),
    this.resetsAt,
  });

  final bool limitsApply;
  final bool billingEnabled;
  final int? maxVideoSeconds;
  final Allowance chat;
  final Allowance images;
  final Allowance videos;
  final DateTime? resetsAt;

  factory FreeTierUsage.fromJson(dynamic json) {
    final j = _map(json);
    return FreeTierUsage(
      limitsApply: j['limitsApply'] != false,
      billingEnabled: j['billingEnabled'] == true,
      maxVideoSeconds: j['maxVideoSeconds'] == null
          ? null
          : _int(j['maxVideoSeconds']),
      chat: Allowance.fromJson(j['chat']),
      images: Allowance.fromJson(j['images']),
      videos: Allowance.fromJson(j['videos']),
      resetsAt: j['resetsAt'] == null
          ? null
          : DateTime.tryParse(_str(j['resetsAt']))?.toLocal(),
    );
  }
}
