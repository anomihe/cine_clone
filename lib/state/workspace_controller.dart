import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/app_api.dart';
import '../config.dart';

enum SaveState { saved, dirty, saving, error }

enum WorkspaceStep { idea, script, video }

/// Unified Google Flow Studio controller managing:
/// 1. Script & AI Director Chat
/// 2. Image Generation ("Ingredients" & Storyboard Keyframes)
/// 3. Video Generation (Text-to-Video, Script-to-Video, Frame/Ingredients-to-Video & Scenebuilder)
class WorkspaceController extends ChangeNotifier {
  WorkspaceController(this.api) {
    loadOptions();
    loadImages();
  }

  static const List<String> imageStylePresets = [
    '35mm Anamorphic',
    'Cyberpunk Neon',
    'Golden Hour',
    'Film Noir',
    'Anime Keyframe',
    'Studio Portrait',
    'Documentary Raw',
    '3D Cinema',
  ];

  /// Target story/ad durations supported by CINEQO AI's multi-scene stitcher (up to 5 minutes).
  static const List<int> storyDurationPresets = [15, 30, 60, 120, 300];

  static String formatDurationLabel(int sec) {
    if (sec >= 60 && sec % 60 == 0) {
      final mins = sec ~/ 60;
      return '${mins}m';
    }
    if (sec > 60) {
      return '${sec ~/ 60}m ${sec % 60}s';
    }
    return '${sec}s';
  }

  static int creditCostForDuration(int sec) {
    if (sec <= 15) return 1;
    if (sec <= 30) return 2;
    if (sec <= 60) return 4;
    if (sec <= 120) return 8;
    return 15;
  }

  final AppApi api;
  bool _disposed = false;

  StudioMode mode = StudioMode.script;
  WorkspaceStep step = WorkspaceStep.idea;

  /// Pre-populated text pushed into the bottom Omnibox when remixing or sending across modes.
  String? composerDraft;
  int composerRevision = 0;

  /* ---------------- Chat ---------------- */
  String? sessionId;
  String? sessionTitle;
  List<ChatMessage> messages = [];
  bool chatPending = false;
  String? chatError;
  String? pendingIdea;

  /* ---------------- Script ---------------- */
  Script? draft;
  int scriptTargetDurationSec = 60;
  bool generating = false;
  bool loadingScript = false;
  String? generateError;
  SaveState saveState = SaveState.saved;
  String? saveError;
  Timer? _autosave;

  /* ---------------- Images & Ingredients ---------------- */
  List<FlowImage> images = [];
  final Map<String, Uint8List> imageBytesCache = {};
  final Set<String> _fetchingImageIds = {};
  bool loadingImages = false;
  bool generatingImage = false;
  String? imageError;
  VideoShape imageAspectRatio = VideoShape.landscape;
  String imageStyle = imageStylePresets.first;
  bool pinNextAsIngredient = false;

  List<FlowImage> get ingredients =>
      images.where((img) => img.isIngredient).toList();

  /* ---------------- Video & Scenebuilder ---------------- */
  VideoOptions? options;
  String? optionsError;
  VideoShape? aspectRatio;
  int? duration;
  CameraMotion cameraMotion = CameraMotion.auto;
  FlowImage? startFrame;
  final Set<String> selectedIngredientIds = {};
  List<VideoJob> projectVideos = [];
  bool submitting = false;
  ApiException? submitError;
  String? _idempotencyKey;
  VideoJob? job;
  String? pollError;
  Timer? _poll;

  String get projectTitle {
    if (draft != null && draft!.title.trim().isNotEmpty) return draft!.title;
    if (sessionTitle != null && sessionTitle!.trim().isNotEmpty) {
      return sessionTitle!;
    }
    return 'New Flow Project';
  }

  void setMode(StudioMode m) {
    mode = m;
    step = switch (m) {
      StudioMode.script =>
        draft != null ? WorkspaceStep.script : WorkspaceStep.idea,
      StudioMode.image => WorkspaceStep.idea,
      StudioMode.video => WorkspaceStep.video,
    };
    _notify();
  }

  void goTo(WorkspaceStep s) {
    step = s;
    mode = switch (s) {
      WorkspaceStep.idea || WorkspaceStep.script => StudioMode.script,
      WorkspaceStep.video => StudioMode.video,
    };
    _notify();
  }

  void setComposerPrompt(String text) {
    composerDraft = text;
    composerRevision++;
    _notify();
  }

  /* ---------------- Flow Flywheel Cross-Mode Bridges ---------------- */

  /// Remixes a Showcase card from Explore directly into the Studio omnibox & settings.
  void applyShowcase(ShowcaseItem item) {
    aspectRatio = item.aspectRatio;
    imageAspectRatio = item.aspectRatio;
    cameraMotion = item.cameraMovement;
    if (item.stylePreset != null && item.stylePreset!.isNotEmpty) {
      imageStyle = item.stylePreset!;
    }
    if (options != null && options!.durations.contains(item.durationSec)) {
      duration = item.durationSec;
    }
    setMode(item.mode);
    setComposerPrompt(item.prompt);
  }

  /// Generates a keyframe image right from a script scene card and switches to Image mode.
  Future<FlowImage?> generateFrameForScene(Scene scene) async {
    setMode(StudioMode.image);
    return generateFlowImage(
      scene.visual,
      asIngredient: true,
      label: 'Scene ${scene.number} Keyframe',
    );
  }

  /// Pins a generated image as the Video Start Frame and opens Video mode.
  void animateImageToVideo(FlowImage img) {
    startFrame = img;
    aspectRatio = img.aspectRatio;
    _idempotencyKey = null;
    setMode(StudioMode.video);
    setComposerPrompt(img.prompt);
  }

  /// Sends a script scene's visual description & timing into Video mode.
  void animateSceneToVideo(Scene scene) {
    if (options != null && options!.durations.contains(scene.durationSec)) {
      duration = scene.durationSec;
    }
    if (scene.cameraMovement != null) {
      cameraMotion = CameraMotion.parse(scene.cameraMovement);
    }
    _idempotencyKey = null;
    setMode(StudioMode.video);
    setComposerPrompt(scene.visual);
  }

  /* ---------------- Chat ---------------- */

  Future<void> send(String text) async {
    final content = text.trim();
    if (content.isEmpty || chatPending) return;
    final optimistic = ChatMessage.local('user', content);
    messages = [...messages, optimistic];
    chatPending = true;
    chatError = null;
    _notify();
    try {
      final res = await api.chat(content, sessionId: sessionId);
      sessionId = res.sessionId;
      sessionTitle = res.title ?? sessionTitle;
      messages = [...messages, res.reply];
    } catch (e) {
      messages = messages.where((m) => m.id != optimistic.id).toList();
      chatError = errorMessage(e);
      rethrow;
    } finally {
      chatPending = false;
      _notify();
    }
  }

  void startWithIdea(String idea) {
    startOver();
    pendingIdea = idea;
    setComposerPrompt(idea);
  }

  /// Reopens a past chat from the server.
  Future<void> openSession(ChatSession s) async {
    startOver();
    sessionId = s.id;
    sessionTitle = s.title;
    chatPending = true;
    _notify();
    try {
      messages = await api.chatMessages(s.id);
    } catch (e) {
      chatError = errorMessage(e);
    } finally {
      chatPending = false;
      _notify();
    }
  }

  /* ---------------- Script ---------------- */

  /// Longest video the free plan allows; null when unlimited.
  int? maxVideoSeconds;

  /// Applies the free plan video cap to the script length and video duration.
  void setMaxVideoSeconds(int? seconds) {
    if (seconds == maxVideoSeconds) return;
    maxVideoSeconds = seconds;
    if (seconds != null) {
      if (scriptTargetDurationSec > seconds) scriptTargetDurationSec = seconds;
      if ((duration ?? 0) > seconds) duration = seconds;
    }
    _notify();
  }

  /// Whether a length fits the free plan cap.
  bool fitsPlan(int seconds) =>
      maxVideoSeconds == null || seconds <= maxVideoSeconds!;

  void setScriptTargetDuration(int seconds) {
    scriptTargetDurationSec = seconds.clamp(15, maxVideoSeconds ?? 300);
    duration = scriptTargetDurationSec;
    _notify();
  }

  Future<bool> generateScript([String? typedIdea]) async {
    if (generating) return false;
    generating = true;
    generateError = null;
    _notify();
    try {
      final fromChat = messages
          .where((m) => m.isUser)
          .map((m) => m.content)
          .join('\n\n');
      var idea = (typedIdea?.trim().isNotEmpty ?? false)
          ? typedIdea!.trim()
          : fromChat;
      if (idea.length > AppConfig.maxIdeaChars) {
        idea = idea.substring(idea.length - AppConfig.maxIdeaChars);
      }
      if (idea.isEmpty) {
        generateError = 'Describe your story or ad idea first.';
        return false;
      }
      final s = await api.generateScript(
        idea,
        sessionId: sessionId,
        targetDurationSec: scriptTargetDurationSec,
      );
      draft = s;
      sessionId ??= s.sessionId;
      duration = scriptTargetDurationSec;
      saveState = SaveState.saved;
      step = WorkspaceStep.script;
      mode = StudioMode.script;
      return true;
    } catch (e) {
      generateError = errorMessage(e);
      return false;
    } finally {
      generating = false;
      _notify();
    }
  }

  /// Generates up to 4 keyframe Ingredient images from the active script scenes (capped at 4 per
  /// batch so long 2–5 min scripts never exhaust image API credits) and switches to Image mode.
  Future<void> generateScriptKeyframes() async {
    final d = draft;
    if (d == null || d.scenes.isEmpty || generatingImage) return;
    setMode(StudioMode.image);
    final maxKeyframes = min(3, d.scenes.length);
    for (var i = 0; i < maxKeyframes; i++) {
      final scene = d.scenes[i];
      if (scene.visual.trim().isEmpty) continue;
      final created = await generateFlowImage(
        scene.visual,
        asIngredient: true,
        label: 'Scene ${scene.number} Keyframe',
      );
      if (created != null && i == 0 && startFrame == null) {
        startFrame = created;
      }
    }
  }

  /// Opens a saved script from Library / Explore.
  Future<void> openScript(String scriptId, {VideoJob? latestVideo}) async {
    startOver();
    loadingScript = true;
    step = WorkspaceStep.script;
    mode = StudioMode.script;
    _notify();
    try {
      draft = await api.getScript(scriptId);
      sessionId = draft!.sessionId;
      if (latestVideo != null) {
        job = latestVideo;
        _upsertProjectVideo(latestVideo);
        if (latestVideo.inFlight) _startPolling();
      }
    } catch (e) {
      generateError = e is ApiException && e.status == 404
          ? 'That script is no longer available.'
          : errorMessage(e);
    } finally {
      loadingScript = false;
      _notify();
    }
  }

  void edit(void Function(Script s) change) {
    final d = draft;
    if (d == null) return;
    change(d);
    saveState = SaveState.dirty;
    saveError = null;
    _idempotencyKey = null;
    _autosave?.cancel();
    _autosave = Timer(const Duration(milliseconds: 1500), save);
    _notify();
  }

  void addScene() => edit(
    (s) => s.scenes.add(
      Scene(
        number: s.scenes.length + 1,
        visual: '',
        narration: '',
        durationSec: s.scenes.isEmpty ? 5 : s.scenes.last.durationSec,
      ),
    ),
  );

  void removeScene(int index) => edit((s) => s.scenes.removeAt(index));

  void moveScene(int from, int to) => edit((s) {
    final scene = s.scenes.removeAt(from);
    s.scenes.insert(to.clamp(0, s.scenes.length), scene);
  });

  Future<bool> save() async {
    _autosave?.cancel();
    final d = draft;
    if (d == null) return false;
    if (saveState == SaveState.saved) return true;
    saveState = SaveState.saving;
    _notify();
    final snapshot = d.copy();
    try {
      await api.updateScript(snapshot);
      if (saveState == SaveState.saving) saveState = SaveState.saved;
      return true;
    } catch (e) {
      saveState = SaveState.error;
      saveError = errorMessage(e);
      return false;
    } finally {
      _notify();
    }
  }

  /* ---------------- Images & Ingredients ---------------- */

  Future<void> loadImages() async {
    if (loadingImages) return;
    loadingImages = true;
    imageError = null;
    _notify();
    try {
      images = await api.images();
    } catch (e) {
      // Silently ignore before auth token is ready (e.g. widget tests)
      if (api.client.token != null) imageError = errorMessage(e);
    } finally {
      loadingImages = false;
      _notify();
    }
  }

  void setImageAspectRatio(VideoShape r) {
    imageAspectRatio = r;
    _notify();
  }

  void setImageStyle(String style) {
    imageStyle = style;
    _notify();
  }

  void setPinNextAsIngredient(bool value) {
    pinNextAsIngredient = value;
    _notify();
  }

  Future<FlowImage?> generateFlowImage(
    String promptText, {
    bool? asIngredient,
    String? label,
  }) async {
    final clean = promptText.trim();
    if (clean.isEmpty || generatingImage) return null;
    generatingImage = true;
    imageError = null;
    _notify();
    try {
      final created = await api.generateImage(
        prompt: clean,
        aspectRatio: imageAspectRatio,
        stylePreset: imageStyle,
        isIngredient: asIngredient ?? pinNextAsIngredient,
        label: label,
        sessionId: sessionId,
        scriptId: draft?.id,
      );
      images = [created, ...images];
      unawaited(ensureImageBytes(created.id));
      return created;
    } catch (e) {
      imageError = errorMessage(e);
      return null;
    } finally {
      generatingImage = false;
      _notify();
    }
  }

  Future<void> toggleIngredient(FlowImage img) async {
    final nextVal = !img.isIngredient;
    final idx = images.indexWhere((i) => i.id == img.id);
    if (idx != -1) {
      images = [
        ...images.sublist(0, idx),
        img.copyWith(isIngredient: nextVal),
        ...images.sublist(idx + 1),
      ];
      if (!nextVal) selectedIngredientIds.remove(img.id);
      _notify();
    }
    try {
      final saved = await api.updateImage(img.id, isIngredient: nextVal);
      final i2 = images.indexWhere((i) => i.id == img.id);
      if (i2 != -1) {
        images = [...images.sublist(0, i2), saved, ...images.sublist(i2 + 1)];
        _notify();
      }
    } catch (e) {
      imageError = errorMessage(e);
      _notify();
    }
  }

  Future<void> deleteFlowImage(FlowImage img) async {
    images = images.where((i) => i.id != img.id).toList();
    imageBytesCache.remove(img.id);
    selectedIngredientIds.remove(img.id);
    if (startFrame?.id == img.id) startFrame = null;
    _notify();
    try {
      await api.deleteImage(img.id);
    } catch (_) {
      // Best-effort cleanup
    }
  }

  Future<Uint8List?> ensureImageBytes(String imageId) async {
    final cached = imageBytesCache[imageId];
    if (cached != null) return cached;
    if (_fetchingImageIds.contains(imageId)) return null;
    _fetchingImageIds.add(imageId);
    try {
      final bytes = await api.imageBytes(imageId);
      imageBytesCache[imageId] = bytes;
      _notify();
      return bytes;
    } catch (_) {
      return null;
    } finally {
      _fetchingImageIds.remove(imageId);
    }
  }

  /* ---------------- Video & Scenebuilder ---------------- */

  Future<void> loadOptions() async {
    optionsError = null;
    try {
      final o = await api.videoOptions();
      options = o;
      if (aspectRatio == null || !o.aspectRatios.contains(aspectRatio)) {
        aspectRatio = o.aspectRatios.first;
      }
      if (duration == null || !o.durations.contains(duration)) {
        duration = o.durations.first;
      }
    } catch (e) {
      if (api.client.token != null) optionsError = errorMessage(e);
    }
    _notify();
  }

  void setAspectRatio(VideoShape r) {
    aspectRatio = r;
    _idempotencyKey = null;
    _notify();
  }

  void setDuration(int d) {
    duration = d;
    _idempotencyKey = null;
    _notify();
  }

  void setCameraMotion(CameraMotion motion) {
    cameraMotion = motion;
    _idempotencyKey = null;
    _notify();
  }

  void attachStartFrame(FlowImage? img) {
    startFrame = img;
    if (img != null) aspectRatio = img.aspectRatio;
    _idempotencyKey = null;
    _notify();
  }

  void toggleVideoIngredient(String imageId) {
    if (selectedIngredientIds.contains(imageId)) {
      selectedIngredientIds.remove(imageId);
    } else if (selectedIngredientIds.length < 4) {
      selectedIngredientIds.add(imageId);
    }
    _idempotencyKey = null;
    _notify();
  }

  void selectProjectVideo(VideoJob v) {
    job = v;
    if (v.inFlight) {
      _startPolling();
    } else {
      _poll?.cancel();
    }
    _notify();
  }

  /// Legacy script-based video submission entry point.
  Future<void> submitVideo() => submitFlowVideo('');

  /// Unified Google-Flow video generation: works from a direct prompt, an attached Start Frame /
  /// Ingredients, or the active Script scenes!
  Future<void> submitFlowVideo(String typedPrompt) async {
    if (submitting) return;
    final cleanPrompt = typedPrompt.trim();
    final d = draft;
    final frame = startFrame;

    if (cleanPrompt.isEmpty && d == null && frame == null) {
      submitError = ApiException(
        400,
        'VALIDATION_FAILED',
        'Describe your shot, attach a Start Frame, or generate a script first.',
      );
      _notify();
      return;
    }

    final targetRatio = aspectRatio ?? VideoShape.landscape;
    final targetDuration = duration ?? (options?.durations.firstOrNull ?? 6);

    submitting = true;
    submitError = null;
    _notify();
    try {
      if (d != null && cleanPrompt.isEmpty && saveState != SaveState.saved) {
        if (!await save()) return;
      }
      _idempotencyKey ??= _newKey();

      final created = await api.createFlowVideo(
        prompt: cleanPrompt.isNotEmpty ? cleanPrompt : frame?.prompt,
        scriptId: cleanPrompt.isEmpty ? d?.id : null,
        sessionId: sessionId,
        sourceImageId: frame?.id,
        ingredientImageIds: selectedIngredientIds.toList(),
        cameraMovement: cameraMotion,
        aspectRatio: targetRatio,
        durationSec: targetDuration,
        idempotencyKey: _idempotencyKey!,
      );
      _idempotencyKey = null;
      job = created;
      _upsertProjectVideo(created);
      step = WorkspaceStep.video;
      mode = StudioMode.video;
      _startPolling();
      loadOptions();
    } on ApiException catch (e) {
      if (!e.isNetwork) _idempotencyKey = null;
      submitError = e;
      if (e.isLimitReached) loadOptions();
    } catch (e) {
      submitError = ApiException(0, 'UNKNOWN', errorMessage(e));
    } finally {
      submitting = false;
      _notify();
    }
  }

  void _upsertProjectVideo(VideoJob v) {
    final idx = projectVideos.indexWhere((item) => item.id == v.id);
    if (idx == -1) {
      projectVideos = [v, ...projectVideos];
    } else {
      projectVideos = [
        ...projectVideos.sublist(0, idx),
        v,
        ...projectVideos.sublist(idx + 1),
      ];
    }
  }

  static const int _maxPollAttempts = 600; // ~3 min at 3s, then ~90 min at 10s
  int _pollFailures = 0;
  int _pollAttempts = 0;

  void _startPolling() {
    _poll?.cancel();
    _pollFailures = 0;
    _pollAttempts = 0;
    _scheduleNextPoll();
  }

  void _scheduleNextPoll() {
    if (_pollAttempts >= _maxPollAttempts) {
      pollError =
          'Background render is taking longer than expected. Tap Refresh or check your Library shortly.';
      _notify();
      return;
    }
    _pollAttempts++;
    // Fast checks for the first few minutes, then every 10s: long multi-scene renders can take
    // well over half an hour, and the server fails + refunds anything stuck for 30 minutes.
    final base = _pollAttempts > 60
        ? const Duration(seconds: 10)
        : AppConfig.videoPollInterval;
    final delay = _pollFailures == 0
        ? base
        : base * (1 << _pollFailures.clamp(0, 4));
    _poll = Timer(
      delay > const Duration(seconds: 30) ? const Duration(seconds: 30) : delay,
      () async {
        await refreshJob();
        if (!_disposed && (job?.inFlight ?? false)) _scheduleNextPoll();
      },
    );
  }

  Future<void> refreshJob() async {
    final current = job;
    if (current == null) return;
    try {
      final fresh = await api.video(current.id);
      _upsertProjectVideo(fresh);
      if (job?.id != current.id) return;
      job = fresh;
      pollError = null;
      _pollFailures = 0;
    } catch (e) {
      pollError = errorMessage(e);
      _pollFailures++;
    }
    _notify();
  }

  void newVideo() {
    _resetVideo();
    step = WorkspaceStep.video;
    mode = StudioMode.video;
    _notify();
  }

  void _resetVideo() {
    _poll?.cancel();
    job = null;
    pollError = null;
    submitError = null;
    _idempotencyKey = null;
  }

  void startOver() {
    _autosave?.cancel();
    _resetVideo();
    sessionId = null;
    sessionTitle = null;
    messages = [];
    chatError = null;
    draft = null;
    generateError = null;
    saveState = SaveState.saved;
    saveError = null;
    startFrame = null;
    selectedIngredientIds.clear();
    projectVideos = [];
    step = WorkspaceStep.idea;
    _notify();
  }

  static String _newKey() {
    final r = Random.secure();
    String hex(int n) =>
        List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _autosave?.cancel();
    _poll?.cancel();
    super.dispose();
  }
}
