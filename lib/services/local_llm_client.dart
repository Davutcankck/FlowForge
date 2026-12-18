import 'dart:async';
import 'dart:io';

import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_mediapipe/flutter_edge_ai_mediapipe.dart';

import '../core/ai/llm_client.dart';

/// Cihaz içi LLM yükleme, zaman aşımı veya çıkarım hatası.
class LocalLlmException implements Exception {
  const LocalLlmException(this.message, {this.isTimeout = false});

  final String message;
  final bool isTimeout;

  @override
  String toString() => 'LocalLlmException(isTimeout: $isTimeout, $message)';
}

/// Platforma bağlı çıkarım motorunu soyutlayan arayüz (testlerde mock'lanır).
abstract interface class LocalInferenceEngine {
  Future<void> loadModel(String modelFilePath);

  Future<String> generate(String prompt, {required int maxTokens});

  Future<void> unloadModel();
}

/// `flutter_edge_ai` + `flutter_edge_ai_mediapipe` (`.task`) üretim motoru.
class MediaPipeInferenceEngine implements LocalInferenceEngine {
  static bool _sdkInitialized = false;
  InferenceModel? _activeModel;
  InferenceModelSession? _activeSession;

  @override
  Future<void> loadModel(String modelFilePath) async {
    if (!_sdkInitialized) {
      await FlutterEdgeAi.initialize(
        inferenceEngines: [MediaPipeEngine()],
      );
      _sdkInitialized = true;
    }

    await FlutterEdgeAi.installModel(
      modelType: ModelType.qwen,
      fileType: ModelFileType.task,
    ).fromFile(modelFilePath).install();

    _activeModel = await FlutterEdgeAi.getActiveModel(
      maxTokens: 1024,
      preferredBackend: PreferredBackend.cpu,
    );
  }

  @override
  Future<String> generate(String prompt, {required int maxTokens}) async {
    final model = _activeModel;
    if (model == null) {
      throw const LocalLlmException('Model bellekte yüklü değil.');
    }

    final session = await model.openSession(
      temperature: 0.0,
      topK: 1,
    );
    _activeSession = session;
    try {
      await session.addQueryChunk(Message(text: prompt, isUser: true));
      final buffer = StringBuffer();
      var produced = 0;
      final cap = maxTokens > 0 ? maxTokens : 64;
      await for (final token in session.getResponseAsync()) {
        buffer.write(token);
        produced++;
        if (produced >= cap) {
          await session.stopGeneration();
          break;
        }
      }
      return buffer.toString();
    } finally {
      if (identical(_activeSession, session)) {
        _activeSession = null;
      }
      try {
        await session.close();
      } catch (_) {}
    }
  }

  @override
  Future<void> unloadModel() async {
    final session = _activeSession;
    _activeSession = null;
    if (session != null) {
      try {
        await session.stopGeneration();
      } catch (_) {}
    }

    final model = _activeModel;
    _activeModel = null;
    if (model != null) {
      await model.close();
    }
  }
}

/// Cihaz içi modeli tembel (lazy) yükleyen, yükleme ve çıkarım zaman aşımlarını
/// ayrı yöneten, iptal ve ekran kapanışında bellekten bırakan [LlmClient]
/// (Faz 8 Madde c & Faz 9 İptal/Yeniden Yükleme Güvenliği).
class LocalLlmClient implements LlmClient {
  LocalLlmClient({
    required this.resolveModelPath,
    LocalInferenceEngine? engine,
    this.loadTimeout = const Duration(seconds: 90),
    this.inferenceTimeout = const Duration(seconds: 25),
  }) : _engine = engine ?? MediaPipeInferenceEngine();

  final Future<String?> Function() resolveModelPath;
  final LocalInferenceEngine _engine;
  final Duration loadTimeout;
  final Duration inferenceTimeout;

  bool _isLoaded = false;
  bool _isLoading = false;
  String? _loadedPath;
  int _lifecycleEpoch = 0;

  bool get isLoaded => _isLoaded;

  Future<void> _ensureLoaded() async {
    final path = await resolveModelPath();
    if (path == null || path.isEmpty || !File(path).existsSync()) {
      throw const LocalLlmException(
        'Cihaz içi model dosyası yüklü değil.',
      );
    }

    if (_isLoaded && _loadedPath == path) {
      return;
    }

    if (_isLoaded) {
      await unload();
    }

    final loadEpoch = ++_lifecycleEpoch;
    _isLoading = true;
    try {
      await _engine.loadModel(path).timeout(loadTimeout);
      if (loadEpoch != _lifecycleEpoch) {
        await _safeEngineUnload();
        throw const LocalLlmException('Model yüklemesi iptal edildi.');
      }
      _isLoaded = true;
      _loadedPath = path;
    } on TimeoutException {
      await _safeEngineUnload();
      throw const LocalLlmException(
        'Model belleğe yüklenirken zaman aşımı oluştu.',
        isTimeout: true,
      );
    } on LocalLlmException {
      await _safeEngineUnload();
      rethrow;
    } catch (error) {
      await _safeEngineUnload();
      throw LocalLlmException('Model yüklenemedi: $error');
    } finally {
      _isLoading = false;
    }
  }

  @override
  Future<String> complete(String prompt, {int maxTokens = 64}) async {
    await _ensureLoaded();

    try {
      return await _engine
          .generate(prompt, maxTokens: maxTokens)
          .timeout(inferenceTimeout);
    } on TimeoutException {
      throw const LocalLlmException(
        'Model çıkarımı zaman aşımına uğradı.',
        isTimeout: true,
      );
    } on LocalLlmException {
      rethrow;
    } catch (error) {
      throw LocalLlmException('Model çıkarım hatası: $error');
    }
  }

  /// Modeli bellekten bırakır (planlama iptal edildiğinde veya ekran kapandığında çağrılır).
  Future<void> unload() async {
    final shouldUnloadEngine = _isLoaded || _isLoading;
    _lifecycleEpoch++;
    _isLoaded = false;
    _loadedPath = null;
    if (!shouldUnloadEngine) return;
    await _safeEngineUnload();
  }

  Future<void> _safeEngineUnload() async {
    try {
      await _engine.unloadModel();
    } catch (_) {}
  }
}
