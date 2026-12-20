import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/models/workflow_model.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'package:flowforge/services/n8n_api_service.dart';
import 'fixtures/answer_key_helper.dart';
import 'fixtures/scenarios.dart';

class _RecordingClient extends http.BaseClient {
  _RecordingClient({required this.handler});

  final Future<http.Response> Function(http.Request request) handler;
  final List<http.Request> requests = <http.Request>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = request as http.Request;
    requests.add(req);
    final res = await handler(req);
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(res.body)),
      res.statusCode,
      headers: res.headers,
    );
  }
}

WorkflowModel _buildLinearModel() {
  final engine = FlowEngine(gen: SequentialIdGenerator());
  var state = engine.start();
  for (final label in scenarioLinear.answers) {
    state = engine.answer(
      state,
      answerKey(engine.availableOptions(state), label),
    );
  }
  return state.effectiveModel;
}

void main() {
  const fakeKey = 'fake-n8n-api-key-not-real';
  const validHttpsBase = 'https://n8n.example.test/api/v1/';

  group('N8nApiService (FR-18, FR-19, SDD 15.2)', () {
    test(
        'POST {baseUrl}/workflows gönderir, X-N8N-API-KEY & Idempotency-Key başlıklarını ekler, /activate çağırmaz ve workflow id döner',
        () async {
      final client = _RecordingClient(
        handler: (_) async => http.Response('{"id": "wf-9876"}', 201),
      );
      final service = N8nApiService(
        httpClient: client,
        idGenerator: SequentialIdGenerator(),
      );

      final result = await service.sendWorkflow(
        baseUrl: validHttpsBase,
        apiKey: fakeKey,
        model: _buildLinearModel(),
      );

      expect(result.isSuccess, isTrue);
      expect(result.workflowId, 'wf-9876');
      expect(result.statusCode, 201);
      expect(client.requests.length, 1);

      final req = client.requests.single;
      expect(req.method, 'POST');
      expect(req.url.toString(), 'https://n8n.example.test/api/v1/workflows');
      expect(req.headers['X-N8N-API-KEY'], fakeKey);
      expect(req.headers['Content-Type'], contains('application/json'));
      expect(req.headers['Idempotency-Key'], result.idempotencyKey);

      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body.keys.toSet(), {'name', 'nodes', 'connections', 'settings'});
      expect(req.url.path, isNot(contains('activate')));
    });

    test('aynı idempotencyKey ile tekrar denemede başlık birebir korunur',
        () async {
      final client = _RecordingClient(
        handler: (_) async => http.Response('{"id": "wf-1"}', 201),
      );
      final service = N8nApiService(
        httpClient: client,
        idGenerator: SequentialIdGenerator(),
      );

      final key = service.newIdempotencyKey();
      await service.sendWorkflow(
        baseUrl: validHttpsBase,
        apiKey: fakeKey,
        model: _buildLinearModel(),
        idempotencyKey: key,
      );
      await service.sendWorkflow(
        baseUrl: validHttpsBase,
        apiKey: fakeKey,
        model: _buildLinearModel(),
        idempotencyKey: key,
      );

      expect(client.requests.length, 2);
      expect(
        client.requests[0].headers['Idempotency-Key'],
        client.requests[1].headers['Idempotency-Key'],
      );
    });

    test('onaysız http:// reddedilir; kullanıcı onayıyla (allowInsecureHttp: true) kabul edilir',
        () async {
      final client = _RecordingClient(
        handler: (_) async => http.Response('{"id": "wf-local"}', 201),
      );
      final service = N8nApiService(httpClient: client);

      final rejected = await service.sendWorkflow(
        baseUrl: 'http://192.168.1.50:5678/api/v1',
        apiKey: fakeKey,
        model: _buildLinearModel(),
      );
      expect(rejected.isSuccess, isFalse);
      expect(rejected.errorKind, N8nApiErrorKind.insecureHttpRejected);
      expect(client.requests, isEmpty);

      final allowed = await service.sendWorkflow(
        baseUrl: 'http://192.168.1.50:5678/api/v1',
        apiKey: fakeKey,
        model: _buildLinearModel(),
        allowInsecureHttp: true,
      );
      expect(allowed.isSuccess, isTrue);
      expect(allowed.workflowId, 'wf-local');
    });

    test('401, 400 ve ağ/zaman aşımı hataları doğru eşlenir ve anahtar mesajlara sızmaz',
        () async {
      final c401 = _RecordingClient(
        handler: (_) async => http.Response('Unauthorized', 401),
      );
      final r401 = await N8nApiService(httpClient: c401).sendWorkflow(
        baseUrl: validHttpsBase,
        apiKey: fakeKey,
        model: _buildLinearModel(),
      );
      expect(r401.isSuccess, isFalse);
      expect(r401.errorKind, N8nApiErrorKind.unauthorized);
      expect(r401.message ?? '', isNot(contains(fakeKey)));

      final c400 = _RecordingClient(
        handler: (_) async => http.Response('{"message":"bad body"}', 400),
      );
      final r400 = await N8nApiService(httpClient: c400).sendWorkflow(
        baseUrl: validHttpsBase,
        apiKey: fakeKey,
        model: _buildLinearModel(),
      );
      expect(r400.isSuccess, isFalse);
      expect(r400.errorKind, N8nApiErrorKind.rejectedPayload);

      final cNet = _RecordingClient(
        handler: (_) async => throw const SocketException('unreachable'),
      );
      final rNet = await N8nApiService(httpClient: cNet).sendWorkflow(
        baseUrl: validHttpsBase,
        apiKey: fakeKey,
        model: _buildLinearModel(),
      );
      expect(rNet.isSuccess, isFalse);
      expect(rNet.errorKind, N8nApiErrorKind.networkOrTimeout);
      expect(rNet.message ?? '', isNot(contains(fakeKey)));
    });
  });
}
