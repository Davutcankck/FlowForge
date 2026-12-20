import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// n8n API anahtarı ve taban adresi için şifreli depo soyutlaması (FR-19, R-14).
abstract interface class SecureStore {
  Future<String?> readApiKey();
  Future<void> writeApiKey(String value);
  Future<void> deleteApiKey();

  Future<String?> readBaseUrl();
  Future<void> writeBaseUrl(String value);
  Future<void> deleteBaseUrl();

  Future<void> clearAll();
}

/// Üretimde Android Keystore / iOS Keychain üzerinde şifreli saklama yapan [SecureStore].
class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const String _apiKeyKey = 'flowforge_n8n_api_key';
  static const String _baseUrlKey = 'flowforge_n8n_base_url';

  @override
  Future<String?> readApiKey() => _storage.read(key: _apiKeyKey);

  @override
  Future<void> writeApiKey(String value) =>
      _storage.write(key: _apiKeyKey, value: value.trim());

  @override
  Future<void> deleteApiKey() => _storage.delete(key: _apiKeyKey);

  @override
  Future<String?> readBaseUrl() => _storage.read(key: _baseUrlKey);

  @override
  Future<void> writeBaseUrl(String value) =>
      _storage.write(key: _baseUrlKey, value: value.trim());

  @override
  Future<void> deleteBaseUrl() => _storage.delete(key: _baseUrlKey);

  @override
  Future<void> clearAll() async {
    await deleteApiKey();
    await deleteBaseUrl();
  }
}

/// Testler ve başsız ortamlar için bellek içi [SecureStore].
class InMemorySecureStore implements SecureStore {
  InMemorySecureStore({String? initialApiKey, String? initialBaseUrl})
      : _apiKey = initialApiKey,
        _baseUrl = initialBaseUrl;

  String? _apiKey;
  String? _baseUrl;

  @override
  Future<String?> readApiKey() async => _apiKey;

  @override
  Future<void> writeApiKey(String value) async {
    final trimmed = value.trim();
    _apiKey = trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<void> deleteApiKey() async {
    _apiKey = null;
  }

  @override
  Future<String?> readBaseUrl() async => _baseUrl;

  @override
  Future<void> writeBaseUrl(String value) async {
    final trimmed = value.trim();
    _baseUrl = trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<void> deleteBaseUrl() async {
    _baseUrl = null;
  }

  @override
  Future<void> clearAll() async {
    _apiKey = null;
    _baseUrl = null;
  }

  @override
  String toString() =>
      'InMemorySecureStore(hasApiKey: ${_apiKey != null && _apiKey!.isNotEmpty}, hasBaseUrl: ${_baseUrl != null && _baseUrl!.isNotEmpty})';
}
