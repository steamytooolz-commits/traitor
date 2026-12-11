import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_mediapipe/flutter_gemma_mediapipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ModelState { unknown, missing, downloading, ready, loading, error }

/// Owns the on-device Gemma model: install, progress, load and one-shot
/// generation. Every failure is caught and reported as state, never thrown
/// into the game loop.
class ModelManager extends ChangeNotifier {
  static const String modelUrl =
      'https://huggingface.co/AfiOne/gemma3-1b-it-int4.task/resolve/main/gemma3-1b-it-int4.task';
  static const String modelFileName = 'gemma3-1b-it-int4.task';

  ModelState state = ModelState.unknown;
  int progress = 0;
  String? error;
  bool useLlm = true;
  bool degraded = false;
  int slowCalls = 0;

  InferenceModel? _model;
  InferenceChat? _chat;
  bool _busy = false;
  Timer? _slowTimer;
  int _unusualTimeouts = 0;

  bool get isReady => _model != null && state == ModelState.ready;
  bool get isBusy => _busy;
  bool get wantsLlm => useLlm && !degraded;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    useLlm = prefs.getBool('use_llm') ?? true;
    notifyListeners();
    await refreshInstalled();
  }

  /// Does the phone already have the model?
  Future<void> refreshInstalled() async {
    try {
      safeInit();
      if (FlutterGemma.hasActiveModel()) {
        state = ModelState.ready;
      } else {
        state = ModelState.missing;
      }
    } catch (e) {
      state = ModelState.missing;
      error = _shortError(e);
    }
    notifyListeners();
  }

  void safeInit() {
    // initialize() is idempotent enough: the registry keeps the last engine.
    unawaited(FlutterGemma.initialize(
      inferenceEngines: const [MediaPipeEngine()],
    ));
  }

  Future<void> setUseLlm(bool value) async {
    useLlm = value;
    if (value) degraded = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_llm', value);
    notifyListeners();
  }

  /// Downloads and installs the model. Reports 0..100 progress.
  Future<void> download({String? url, String? token}) async {
    if (state == ModelState.downloading) return;
    state = ModelState.downloading;
    progress = 0;
    error = null;
    notifyListeners();
    try {
      await FlutterGemma.initialize(
        inferenceEngines: const [MediaPipeEngine()],
      );
      await FlutterGemma.installModel(
        modelType: ModelType.gemmaIt,
        fileType: ModelFileType.task,
      )
          .fromNetwork(url ?? modelUrl, token: token)
          .withProgress((p) {
        progress = p.clamp(0, 100);
        notifyListeners();
      }).install();
      state = ModelState.ready;
      progress = 100;
    } catch (e) {
      state = ModelState.error;
      error = _shortError(e);
    }
    notifyListeners();
  }

  /// Loads the model into memory. Slow; call it before the first speech.
  Future<bool> load() async {
    if (isReady) return true;
    if (state != ModelState.ready) return false;
    state = ModelState.loading;
    notifyListeners();
    try {
      _model = await FlutterGemma.getActiveModel(maxTokens: 1024);
      _chat = await _model!.createChat(
        systemInstruction:
            'You are a contestant in a hidden role game in a castle. '
            'You answer with one short JSON object and nothing else. '
            'You speak simple English, in first person, under 30 words.',
        temperature: 0.9,
        topK: 40,
        randomSeed: 7,
      );
      state = ModelState.ready;
      notifyListeners();
      return true;
    } catch (e) {
      state = ModelState.error;
      error = _shortError(e);
      _model = null;
      notifyListeners();
      return false;
    }
  }

  /// One short generation. Returns null when the model is not usable, and
  /// the caller falls back to the built-in brain.
  Future<String?> complete(
    String prompt, {
    Duration timeout = const Duration(seconds: 14),
  }) async {
    if (!wantsLlm) return null;
    if (!await load()) return null;
    if (_busy) return null;
    _busy = true;
    try {
      final chat = _chat;
      if (chat == null) return null;
      await chat.clearHistory();
      await chat.addQueryChunk(Message(text: prompt, isUser: true));

      final buffer = StringBuffer();
      final completer = Completer<String?>();
      _slowTimer?.cancel();
      _slowTimer = Timer(timeout, () {
        slowCalls += 1;
        unawaited(chat.stopGeneration().catchError((_) {}));
        if (!completer.isCompleted) completer.complete(null);
      });

      final sub = chat.generateChatResponseAsync().listen(
        (response) {
          if (response is TextResponse) buffer.write(response.token);
        },
        onError: (Object e) {
          if (!completer.isCompleted) completer.complete(null);
        },
        onDone: () {
          if (!completer.isCompleted) {
            completer.complete(buffer.toString());
          }
        },
        cancelOnError: true,
      );

      final result = await completer.future;
      if (result == null) {
        _unusualTimeouts += 1;
        if (_unusualTimeouts >= 2) {
          degraded = true;
          notifyListeners();
        }
      } else {
        _unusualTimeouts = 0;
      }
      await sub.cancel();
      return result;
    } catch (e) {
      slowCalls += 1;
      return null;
    } finally {
      _slowTimer?.cancel();
      _busy = false;
    }
  }

  Future<void> unload() async {
    try {
      await _chat?.close();
    } catch (_) {}
    try {
      await _model?.close();
    } catch (_) {}
    _chat = null;
    _model = null;
  }

  String _shortError(Object e) {
    final text = e.toString();
    return text.length > 220 ? '${text.substring(0, 220)}...' : text;
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    unload();
    super.dispose();
  }
}
