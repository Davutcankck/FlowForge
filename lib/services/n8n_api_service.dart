import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/export/n8n_api_payload.dart';
import '../core/layout/auto_layout.dart';
import '../core/models/id_generator.dart';
import '../core/models/workflow_model.dart';

/// n8n REST API gönderim hata türleri (SDD 15.2).
enum N8nApiErrorKind {
  invalidConfig,
  insecureHttpRejected,
  unauthorized,
  rejectedPayload,
  networkOrTimeout,
}

/// n8n REST API gönderim sonucu (API anahtarı hiçbir alanda taşınmaz).
class N8nSendResult {
  const N8nSendResult.success({
    required this.workflowId,
    required this.idempotencyKey,
    this.statusCode = 201,
  })  : isSuccess = true,
        errorKind = null,
        message = null;

  const N8nSendResult.failure({
    required this.errorKind,
    required this.idempotencyKey,
    this.statusCode,
    this.message,
  })  : isSuccess = false,
        workflowId = null;

  final bool isSuccess;
  final String? workflowId;
  final String idempotencyKey;
  final int? statusCode;
  final N8nApiErrorKind? errorKind;
  final String? message;
}

/// Kullanıcının kendi n8n sunucusuna REST API ile akış gönderen servis (FR-18, FR-19).
class N8nApiService {
  N8nApiService({
    http.Client? httpClient,
    this.payloadBuilder = const N8nApiPayload(),
    IdGenerator? idGenerator,
    this.timeout = const Duration(seconds: 15),
  })  : _injectedClient = httpClient,
        _idGenerator = idGenerator ?? UuidIdGenerator();

  final http.Client? _injectedClient;
  final N8nApiPayload payloadBuilder;
  final IdGenerator _idGenerator;
  final Duration timeout;

  String newIdempotencyKey() => _idGenerator.next();

  /// Akışı `POST {baseUrl}/workflows` uç noktasına pasif olarak gönderir.
  /// `/workflows/{id}/activate` çağrılmaz; API anahtarı hata mesajlarına yazılmaz.
  Future<N8nSendResult> sendWorkflow({
    required String baseUrl,
    required String apiKey,
    required WorkflowModel model,
    LayoutResult? layout,
    String? idempotencyKey,
    bool allowInsecureHttp = false,
  }) async {
    final key = idempotencyKey ?? newIdempotencyKey();
    final trimmedUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final trimmedApiKey = apiKey.trim();

    if (trimmedUrl.isEmpty || trimmedApiKey.isEmpty) {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.invalidConfig,
        idempotencyKey: key,
        message: 'n8n base URL and API key are required.',
      );
    }

    final baseUri = Uri.tryParse(trimmedUrl);
    if (baseUri == null || !baseUri.hasAuthority || baseUri.host.isEmpty) {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.invalidConfig,
        idempotencyKey: key,
        message: 'Invalid n8n base URL.',
      );
    }

    if (baseUri.userInfo.isNotEmpty) {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.invalidConfig,
        idempotencyKey: key,
        message: 'Credentials in URL are not allowed.',
      );
    }

    final scheme = baseUri.scheme.toLowerCase();
    if (scheme == 'http' && !allowInsecureHttp) {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.insecureHttpRejected,
        idempotencyKey: key,
        message: 'HTTPS is required unless insecure HTTP is explicitly approved.',
      );
    }
    if (scheme != 'https' && scheme != 'http') {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.invalidConfig,
        idempotencyKey: key,
        message: 'Unsupported URL scheme.',
      );
    }

    final endpoint = Uri.parse('$trimmedUrl/workflows');
    final body = payloadBuilder.encode(model, layout: layout);

    final ownsClient = _injectedClient == null;
    final client = _injectedClient ?? http.Client();
    try {
      final response = await client
          .post(
            endpoint,
            headers: <String, String>{
              'X-N8N-API-KEY': trimmedApiKey,
              'Content-Type': 'application/json',
              'Idempotency-Key': key,
            },
            body: body,
          )
          .timeout(timeout);

      final code = response.statusCode;
      if (code == 200 || code == 201) {
        String wfId = '';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['id'] != null) {
            wfId = decoded['id'].toString();
          }
        } catch (_) {}
        return N8nSendResult.success(
          workflowId: wfId,
          idempotencyKey: key,
          statusCode: code,
        );
      }

      if (code == 401 || code == 403) {
        return N8nSendResult.failure(
          errorKind: N8nApiErrorKind.unauthorized,
          idempotencyKey: key,
          statusCode: code,
          message: 'n8n API key rejected ($code).',
        );
      }

      if (code == 400 || code == 422) {
        return N8nSendResult.failure(
          errorKind: N8nApiErrorKind.rejectedPayload,
          idempotencyKey: key,
          statusCode: code,
          message: 'n8n rejected workflow payload ($code).',
        );
      }

      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.networkOrTimeout,
        idempotencyKey: key,
        statusCode: code,
        message: 'n8n server returned HTTP $code.',
      );
    } on TimeoutException {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.networkOrTimeout,
        idempotencyKey: key,
        message: 'Request to n8n timed out.',
      );
    } catch (_) {
      return N8nSendResult.failure(
        errorKind: N8nApiErrorKind.networkOrTimeout,
        idempotencyKey: key,
        message: 'Could not reach n8n server.',
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }
}
