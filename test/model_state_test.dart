import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:flowforge/core/ai/flow_planner.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'package:flowforge/services/local_llm_client.dart';
import 'package:flowforge/services/model_descriptor.dart';
import 'package:flowforge/services/model_manager.dart';

class _RecordingHttpClient extends http.BaseClient {
  _RecordingHttpClient({required this.handler});

  final Future<http.StreamedResponse> Function(http.BaseRequest request) handler;
  final List<http.BaseRequest> recordedRequests = <http.BaseRequest>[];

  int get requestCount => recordedRequests.length;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    recordedRequests.add(request);
    return handler(request);
  }
}

class _FakeInferenceEngine implements LocalInferenceEngine {
  _FakeInferenceEngine({
    this.loadDelay = Duration.zero,
    this.generateDelay = Duration.zero,
    this.shouldFailLoad = false,
    this.shouldFailGenerate = false,
    this.responseText = '0',
  });

  final Duration loadDelay;
  final Duration generateDelay;
  final bool shouldFailLoad;
  final bool shouldFailGenerate;
  final String responseText;

  int loadCount = 0;
  int generateCount = 0;
  int unloadCount = 0;
  String? loadedPath;

  @override
  Future<void> loadModel(String modelFilePath) async {
    loadCount++;
    if (loadDelay > Duration.zero) {
      await Future<void>.delayed(loadDelay);
    }
    if (shouldFailLoad) {
      throw Exception('Native MediaPipe init error');
    }
    loadedPath = modelFilePath;
  }

  @override
  Future<String> generate(String prompt, {required int maxTokens}) async {
    generateCount++;
    if (generateDelay > Duration.zero) {
      await Future<void>.delayed(generateDelay);
    }
    if (shouldFailGenerate) {
      throw Exception('Decode failure');
    }
    return responseText;
  }

  @override
  Future<void> unloadModel() async {
    unloadCount++;
    loadedPath = null;
  }
}

void main() {
  final samplePayload = utf8.encode('flowforge-verified-model-binary-payload');
  final sampleSha256 = sha256.convert(samplePayload).toString();
  final testDescriptor = ModelDescriptor(
    id: 'test-qwen-model',
    displayName: 'Test Qwen 0.5B',
    url: 'https://example.org/models/test-qwen.task',
    fileName: 'test-qwen.task',
    expectedBytes: samplePayload.length,
    sha256: sampleSha256,
    licenseId: 'Apache-2.0',
    licenseSummary: 'Apache License 2.0',
  );

  group('ModelDescriptor & ModelManager (Faz 8 a, b, e)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('flowforge_model_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('defaultLocalModelDescriptor tek merkezde doğrulanmış alanları taşır',
        () {
      expect(defaultLocalModelDescriptor.id, isNotEmpty);
      expect(defaultLocalModelDescriptor.url, startsWith('https://'));
      expect(defaultLocalModelDescriptor.expectedBytes, 546660344);
      expect(
        defaultLocalModelDescriptor.sha256,
        'e608953f169aeb1bd7b9155fec2559825e08453fc209b84eda3a781ed0452fd2',
      );
      expect(defaultLocalModelDescriptor.licenseId, 'Apache-2.0');
    });

    test(
        'başlangıçta notInstalled döner ve açık onay çağrılmadan hiçbir HTTP isteği yapılmaz',
        () async {
      final client = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          Stream<List<int>>.value(samplePayload),
          200,
        ),
      );
      final manager = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: client,
      );
      addTearDown(manager.dispose);

      final initial = await manager.refreshStatus();
      expect(initial.status, LocalModelStatus.notInstalled);
      expect(initial.isReady, isFalse);
      expect(client.requestCount, 0);
    });

    test('yetersiz boş disk alanında ağ isteği başlatmadan hata durumuna geçer',
        () async {
      final client = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          Stream<List<int>>.value(samplePayload),
          200,
        ),
      );
      final manager = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: client,
        freeDiskBytesCheck: (_) async => 1024, // Gerekenden çok az
      );
      addTearDown(manager.dispose);

      final result = await manager.downloadWithConsent();
      expect(result.status, LocalModelStatus.error);
      expect(result.errorKind, ModelErrorKind.insufficientDiskSpace);
      expect(client.requestCount, 0);
    });

    test(
        'geçerli indirmede .part yazar, SHA-256 doğrular, atomik rename yapar ve ready olur; deleteModel dosyayı siler',
        () async {
      final chunks = <List<int>>[
        samplePayload.sublist(0, 12),
        samplePayload.sublist(12),
      ];
      final client = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          Stream<List<int>>.fromIterable(chunks),
          200,
          contentLength: samplePayload.length,
        ),
      );
      final manager = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: client,
        freeDiskBytesCheck: (_) async => testDescriptor.requiredFreeBytes * 2,
      );
      addTearDown(manager.dispose);

      final states = <LocalModelState>[];
      final sub = manager.stateStream.listen(states.add);
      addTearDown(sub.cancel);

      final finalState = await manager.downloadWithConsent();
      expect(client.requestCount, 1);
      expect(finalState.status, LocalModelStatus.ready);
      expect(finalState.isReady, isTrue);
      expect(finalState.filePath, isNotNull);

      final targetFile = File(finalState.filePath!);
      final partFile = File('${finalState.filePath!}.part');
      expect(targetFile.existsSync(), isTrue);
      expect(partFile.existsSync(), isFalse);
      expect(targetFile.readAsBytesSync(), samplePayload);
      expect(states.any((s) => s.status == LocalModelStatus.downloading), isTrue);

      final afterDelete = await manager.deleteModel();
      expect(afterDelete.status, LocalModelStatus.notInstalled);
      expect(targetFile.existsSync(), isFalse);
    });

    test(
        'SHA-256 uyuşmazlığında dosya reddedilir, .part ve hedef dosya silinir ve error döner',
        () async {
      // Uzunluğu aynı ama içeriği farklı bozuk bayt dizisi
      final tampered = List<int>.filled(samplePayload.length, 0x42);
      final client = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          Stream<List<int>>.value(tampered),
          200,
          contentLength: tampered.length,
        ),
      );
      final manager = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: client,
        freeDiskBytesCheck: (_) async => testDescriptor.requiredFreeBytes * 2,
      );
      addTearDown(manager.dispose);

      final result = await manager.downloadWithConsent();
      expect(result.status, LocalModelStatus.error);
      expect(result.errorKind, ModelErrorKind.hashMismatch);

      final targetFile = File('${tempDir.path}/${testDescriptor.fileName}');
      final partFile = File('${tempDir.path}/${testDescriptor.fileName}.part');
      expect(targetFile.existsSync(), isFalse);
      expect(partFile.existsSync(), isFalse);
    });

    test('ağ hatasında yarım kalan .part dosyası temizlenir ve error döner',
        () async {
      Stream<List<int>> failingStream() async* {
        yield samplePayload.sublist(0, 8);
        throw const SocketException('Bağlantı koptu');
      }

      final client = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          failingStream(),
          200,
          contentLength: samplePayload.length,
        ),
      );
      final manager = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: client,
        freeDiskBytesCheck: (_) async => testDescriptor.requiredFreeBytes * 2,
      );
      addTearDown(manager.dispose);

      final result = await manager.downloadWithConsent();
      expect(result.status, LocalModelStatus.error);
      expect(result.errorKind, ModelErrorKind.networkOrIo);

      final partFile = File('${tempDir.path}/${testDescriptor.fileName}.part');
      final targetFile = File('${tempDir.path}/${testDescriptor.fileName}');
      expect(partFile.existsSync(), isFalse);
      expect(targetFile.existsSync(), isFalse);
    });

    test(
        'indirme sırasında cancelDownload çağrıldığında .part temizlenir, notInstalled döner; HTTP 404 hata üretir',
        () async {
      late ModelManager manager;
      Stream<List<int>> cancelableStream() async* {
        yield samplePayload.sublist(0, 8);
        await manager.cancelDownload();
        yield samplePayload.sublist(8);
      }

      final cancelClient = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          cancelableStream(),
          200,
          contentLength: samplePayload.length,
        ),
      );
      manager = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: cancelClient,
        freeDiskBytesCheck: (_) async => testDescriptor.requiredFreeBytes * 2,
      );
      addTearDown(manager.dispose);

      final canceledState = await manager.downloadWithConsent();
      expect(canceledState.status, LocalModelStatus.notInstalled);
      expect(
        File('${tempDir.path}/${testDescriptor.fileName}.part').existsSync(),
        isFalse,
      );

      // HTTP 404 durumu ve copyWith / yardımcı getter doğrulaması
      final notFoundClient = _RecordingHttpClient(
        handler: (_) async => http.StreamedResponse(
          const Stream<List<int>>.empty(),
          404,
        ),
      );
      final manager404 = ModelManager(
        descriptor: testDescriptor,
        modelsDirectoryProvider: () async => tempDir,
        httpClient: notFoundClient,
      );
      addTearDown(manager404.dispose);

      final err404 = await manager404.downloadWithConsent();
      expect(err404.status, LocalModelStatus.error);
      expect(err404.errorKind, ModelErrorKind.networkOrIo);
      expect(testDescriptor.requiredFreeMbLabel, isNotEmpty);

      final copied = err404.copyWith(
        status: LocalModelStatus.notInstalled,
        clearError: true,
        clearFilePath: true,
      );
      expect(copied.errorKind, isNull);
    });
  });

  group('LocalLlmClient (Faz 8 c & e: Tembel Yükleme, İkili Timeout, Unload)',
      () {
    late Directory tempDir;
    late File modelFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('flowforge_llm_test_');
      modelFile = File('${tempDir.path}/dummy.task')..writeAsStringSync('ok');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
        'model yalnızca ilk complete çağrısında tembel yüklenir ve unload() belleği serbest bırakır',
        () async {
      final engine = _FakeInferenceEngine(responseText: '1');
      final client = LocalLlmClient(
        resolveModelPath: () async => modelFile.path,
        engine: engine,
      );

      expect(client.isLoaded, isFalse);
      expect(engine.loadCount, 0);

      final first = await client.complete('Soru 1');
      final second = await client.complete('Soru 2');
      expect(first, '1');
      expect(second, '1');
      expect(client.isLoaded, isTrue);
      expect(engine.loadCount, 1);
      expect(engine.generateCount, 2);

      await client.unload();
      expect(client.isLoaded, isFalse);
      expect(engine.unloadCount, 1);
    });

    test('model yükleme (loadTimeout) ve çıkarım (inferenceTimeout) ayrı ayrı zaman aşımına uğrar',
        () async {
      final slowLoader = _FakeInferenceEngine(
        loadDelay: const Duration(milliseconds: 120),
      );
      final loadTimeoutClient = LocalLlmClient(
        resolveModelPath: () async => modelFile.path,
        engine: slowLoader,
        loadTimeout: const Duration(milliseconds: 30),
        inferenceTimeout: const Duration(seconds: 5),
      );

      await expectLater(
        () => loadTimeoutClient.complete('Test'),
        throwsA(
          isA<LocalLlmException>().having((e) => e.isTimeout, 'isTimeout', isTrue),
        ),
      );

      final slowGenerator = _FakeInferenceEngine(
        loadDelay: const Duration(milliseconds: 5),
        generateDelay: const Duration(milliseconds: 120),
      );
      final inferTimeoutClient = LocalLlmClient(
        resolveModelPath: () async => modelFile.path,
        engine: slowGenerator,
        loadTimeout: const Duration(seconds: 5),
        inferenceTimeout: const Duration(milliseconds: 30),
      );

      await expectLater(
        () => inferTimeoutClient.complete('Test'),
        throwsA(
          isA<LocalLlmException>().having((e) => e.isTimeout, 'isTimeout', isTrue),
        ),
      );
    });

    test(
        'LocalLlmException fırlatıldığında FlowPlanner çökmeden fallbackToWizard durumuna gider',
        () async {
      final missingModelClient = LocalLlmClient(
        resolveModelPath: () async => null,
        engine: _FakeInferenceEngine(),
      );
      final flowEngine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(
        engine: flowEngine,
        client: missingModelClient,
      );

      final result = await planner.planStepByStep(
        'Webhook gelince Telegram ile haber ver.',
      );
      expect(result.status, PlannerStatus.fallbackToWizard);
      expect(result.state.currentQuestionId, 'q_trigger');

      final failingLoadClient = LocalLlmClient(
        resolveModelPath: () async => modelFile.path,
        engine: _FakeInferenceEngine(shouldFailLoad: true),
      );
      await expectLater(
        () => failingLoadClient.complete('Test'),
        throwsA(isA<LocalLlmException>()),
      );

      final failingGenClient = LocalLlmClient(
        resolveModelPath: () async => modelFile.path,
        engine: _FakeInferenceEngine(shouldFailGenerate: true),
      );
      await expectLater(
        () => failingGenClient.complete('Test'),
        throwsA(isA<LocalLlmException>()),
      );
    });
  });
}
