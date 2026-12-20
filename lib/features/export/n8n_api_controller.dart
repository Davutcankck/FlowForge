import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/n8n_api_service.dart';
import '../../services/secure_store.dart';

/// Şifreli n8n bağlantı bilgisi deposu (testlerde [InMemorySecureStore] override edilir).
final secureStoreProvider = Provider<SecureStore>((ref) {
  return const FlutterSecureStore();
});

/// n8n REST API servisi sağlayıcısı (testlerde sahte HTTP istemcisi ile override edilir).
final n8nApiServiceProvider = Provider<N8nApiService>((ref) {
  return N8nApiService();
});
