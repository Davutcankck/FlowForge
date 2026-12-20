import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/services/secure_store.dart';

void main() {
  group('SecureStore (FR-19 / R-14)', () {
    test('kaydet, oku, sil ve clearAll işlemleri çalışır; toString anahtarı sızdırmaz',
        () async {
      const fakeSecret = 'n8n-fake-test-secret-0000';
      final store = InMemorySecureStore();

      expect(await store.readApiKey(), isNull);
      expect(await store.readBaseUrl(), isNull);

      await store.writeBaseUrl('https://n8n.example.test/api/v1');
      await store.writeApiKey(fakeSecret);

      expect(await store.readBaseUrl(), 'https://n8n.example.test/api/v1');
      expect(await store.readApiKey(), fakeSecret);
      expect(store.toString(), isNot(contains(fakeSecret)));

      await store.deleteApiKey();
      expect(await store.readApiKey(), isNull);
      expect(await store.readBaseUrl(), 'https://n8n.example.test/api/v1');

      await store.writeApiKey(fakeSecret);
      await store.clearAll();
      expect(await store.readApiKey(), isNull);
      expect(await store.readBaseUrl(), isNull);
    });
  });
}
