import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/televoris_api.dart';
import '../config.dart';

enum SaveState { saved, dirty, saving, error }

enum WorkspaceStep { idea, script, video }

/// The create flow: chat about an idea, generate and edit a script, then make the video.
class WorkspaceController extends ChangeNotifier {
  WorkspaceController(this.api) {
    loadOptions();
  }

  final TelevorisApi api;
  bool _disposed = false;

  WorkspaceStep step = WorkspaceStep.idea;

  /* Chat */
  String? sessionId;
  String? sessionTitle;
  List<ChatMessage> messages = [];
  bool chatPending = false;
  String? chatError;
  String? pendingIdea;

  /* Script */
  Script? draft;
  bool generating = false;
  bool loadingScript = false;
  String? generateError;
  SaveState saveState = SaveState.saved;
  String? saveError;
  Timer? _autosave;

  /* Video */
  VideoOptions? options;
  String? optionsError;
  VideoShape? aspectRatio;
  int? duration;
  bool submitting = false;
  ApiException? submitError;
  String? _idempotencyKey;
  VideoJob? job;
  String? pollError;
  Timer? _poll;

  void goTo(WorkspaceStep s) {
    step = s;
    _notify();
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
    _notify();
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

  Future<bool> generateScript([String? typedIdea]) async {
    if (generating) return false;
    generating = true;
    generateError = null;
    _notify();
    try {
      // The idea is the typed text, or else what the person said in the chat.
      final fromChat = messages
          .where((m) => m.isUser)
          .map((m) => m.content)
          .join('\n\n');
      var idea = (typedIdea?.trim().isNotEmpty ?? false)
          ? typedIdea!.trim()
          : fromChat;
      if (idea.length > AppConfig.maxIdeaChars)
        idea = idea.substring(idea.length - AppConfig.maxIdeaChars);
      if (idea.isEmpty) {
        generateError = 'Describe your idea first.';
        return false;
      }
      final s = await api.generateScript(idea, sessionId: sessionId);
      draft = s;
      saveState = SaveState.saved;
      _resetVideo();
      step = WorkspaceStep.script;
      return true;
    } catch (e) {
      generateError = errorMessage(e);
      return false;
    } finally {
      generating = false;
      _notify();
    }
  }

  /// Opens a saved script, from History.
  Future<void> openScript(String scriptId, {VideoJob? latestVideo}) async {
    startOver();
    loadingScript = true;
    step = WorkspaceStep.script;
    _notify();
    try {
      draft = await api.getScript(scriptId);
      sessionId = draft!.sessionId;
      if (latestVideo != null) {
        job = latestVideo;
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

  /// Applies an edit to the draft and saves it shortly after typing stops.
  void edit(void Function(Script s) change) {
    final d = draft;
    if (d == null) return;
    change(d);
    saveState = SaveState.dirty;
    saveError = null;
    _idempotencyKey = null; // an edited script is a different request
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
    // Send a snapshot, so edits made while the request is in flight are kept.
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

  /* ---------------- Video ---------------- */

  Future<void> loadOptions() async {
    optionsError = null;
    try {
      final o = await api.videoOptions();
      options = o;
      if (aspectRatio == null || !o.aspectRatios.contains(aspectRatio))
        aspectRatio = o.aspectRatios.first;
      if (duration == null || !o.durations.contains(duration))
        duration = o.durations.first;
    } catch (e) {
      optionsError = errorMessage(e);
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

  Future<void> submitVideo() async {
    final d = draft;
    if (d == null || aspectRatio == null || duration == null || submitting)
      return;
    submitting = true;
    submitError = null;
    _notify();
    try {
      if (saveState != SaveState.saved && !await save()) return;
      // The same key is reused if this exact request is retried after a network error.
      _idempotencyKey ??= _newKey();
      final created = await api.createVideo(
        scriptId: d.id,
        aspectRatio: aspectRatio!,
        durationSec: duration!,
        idempotencyKey: _idempotencyKey!,
      );
      _idempotencyKey = null;
      job = created;
      step = WorkspaceStep.video;
      _startPolling();
      loadOptions(); // refresh the usage counter
    } on ApiException catch (e) {
      if (!e.isNetwork) _idempotencyKey = null;
      final existing = e.details?['videoId'];
      if (e.status == 409 && existing is String && existing.isNotEmpty) {
        // The same request was already accepted: follow that video instead of failing.
        job = await api
            .video(existing)
            .catchError((_) => _placeholderJob(existing, d));
        step = WorkspaceStep.video;
        _startPolling();
        return;
      }
      submitError = e;
      if (e.isLimitReached) loadOptions();
    } catch (e) {
      submitError = ApiException(0, 'UNKNOWN', errorMessage(e));
    } finally {
      submitting = false;
      _notify();
    }
  }

  /// Polls until the job finishes. On errors it backs off (3s, 6s, 12s… up to 30s) and keeps
  /// the last known state on screen, as the web app does.
  void _startPolling() {
    _poll?.cancel();
    _pollFailures = 0;
    _scheduleNextPoll();
  }

  int _pollFailures = 0;

  void _scheduleNextPoll() {
    final base = AppConfig.videoPollInterval;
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
      if (job?.id != current.id) return; // the person moved on meanwhile
      job = fresh;
      pollError = null;
      _pollFailures = 0;
    } catch (e) {
      pollError = errorMessage(e);
      _pollFailures++;
    }
    _notify();
  }

  /// Back to the settings to make another video from the same script.
  void newVideo() {
    _resetVideo();
    step = WorkspaceStep.video;
    _notify();
  }

  VideoJob _placeholderJob(String id, Script d) => VideoJob(
    id: id,
    scriptId: d.id,
    scriptTitle: d.title,
    status: VideoStatus.queued,
    aspectRatio: aspectRatio ?? VideoShape.landscape,
    durationSec: duration ?? 5,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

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
