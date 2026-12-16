import 'package:flutter/foundation.dart';

/// Cihaz içi dil modelinin tek merkezli tanımı (Faz 8 Madde a).
///
/// URL, dosya adı, beklenen bayt boyutu, SHA-256 özeti ve lisans bilgisi
/// başka hiçbir dosyada tekrarlanmaz.
@immutable
class ModelDescriptor {
  const ModelDescriptor({
    required this.id,
    required this.displayName,
    required this.url,
    required this.fileName,
    required this.expectedBytes,
    required this.sha256,
    required this.licenseId,
    required this.licenseSummary,
  });

  final String id;
  final String displayName;
  final String url;
  final String fileName;
  final int expectedBytes;
  final String sha256;
  final String licenseId;
  final String licenseSummary;

  /// Kullanıcı arayüzünde gösterilecek yaklaşık MB boyutu (örn. `521.3`).
  String get sizeMbLabel =>
      (expectedBytes / (1024 * 1024)).toStringAsFixed(1);

  /// İndirme öncesi gereken minimum boş disk alanı (`expectedBytes + 64 MB` güvenlik payı).
  int get requiredFreeBytes => expectedBytes + 64 * 1024 * 1024;

  String get requiredFreeMbLabel =>
      (requiredFreeBytes / (1024 * 1024)).ceil().toString();
}

/// FlowForge varsayılan açık erişimli (`gated: false`) Apache-2.0 cihaz içi modeli.
const ModelDescriptor defaultLocalModelDescriptor = ModelDescriptor(
  id: 'qwen2.5-0.5b-instruct-q8-ekv1280',
  displayName: 'Qwen2.5-0.5B-Instruct (INT8)',
  url:
      'https://huggingface.co/litert-community/Qwen2.5-0.5B-Instruct/resolve/main/Qwen2.5-0.5B-Instruct_multi-prefill-seq_q8_ekv1280.task',
  fileName: 'Qwen2.5-0.5B-Instruct_multi-prefill-seq_q8_ekv1280.task',
  expectedBytes: 546660344,
  sha256: 'e608953f169aeb1bd7b9155fec2559825e08453fc209b84eda3a781ed0452fd2',
  licenseId: 'Apache-2.0',
  licenseSummary:
      'Copyright 2024 Alibaba Cloud · Apache License 2.0 (MODEL_LICENSES.md)',
);
