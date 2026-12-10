/// Model çağrısını soyutlayan arayüz (cihaz içi, sahte veya bulut uygulaması — SDD 14.2).
abstract interface class LlmClient {
  /// Ham metin cevabını döndürür. Sıcaklık 0, kısa çıktı.
  Future<String> complete(String prompt, {int maxTokens = 64});
}
