import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Workflow adını tüm dosya sistemleri için güvenli dosya adına dönüştürür.
///
/// - Türkçe karakterleri ASCII karşılığına çevirir (`ç→c`, `ğ→g`, `ı/İ→i`, `ö→o`, `ş→s`, `ü→u`).
/// - Boşluk ve güvensiz karakterleri (`/ \ : * ? " < > |`) `_` yapar.
/// - Sonuç boşsa `flowforge_workflow` varsayılanını kullanır.
String sanitizeFileName(String rawName, {required String extension}) {
  const trMap = <String, String>{
    'ç': 'c',
    'Ç': 'c',
    'ğ': 'g',
    'Ğ': 'g',
    'ı': 'i',
    'İ': 'i',
    'ö': 'o',
    'Ö': 'o',
    'ş': 's',
    'Ş': 's',
    'ü': 'u',
    'Ü': 'u',
  };

  final buffer = StringBuffer();
  for (final rune in rawName.trim().runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(trMap[ch] ?? ch);
  }

  var sanitized = buffer
      .toString()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9._-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^[._-]+|[._-]+$'), '');

  if (sanitized.isEmpty) {
    sanitized = 'flowforge_workflow';
  }

  final cleanExt = extension.startsWith('.') ? extension : '.$extension';
  return '$sanitized$cleanExt';
}

/// Dosya uzantısına göre MIME türünü döndürür.
String mimeTypeForFileName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.json')) return 'application/json';
  if (lower.endsWith('.drawio') || lower.endsWith('.xml')) {
    return 'application/xml';
  }
  if (lower.endsWith('.csv')) return 'text/csv';
  return 'text/plain';
}

/// Dışa aktarılan dosyaları yazma, sistem paylaşımı ve panoya kopyalama servisi (FR-10).
class ExportShareService {
  const ExportShareService({
    this.tempDirectoryProvider,
    this.shareFileHandler,
  });

  final Future<Directory> Function()? tempDirectoryProvider;
  final Future<void> Function(XFile file, String subject)? shareFileHandler;

  /// Metin içeriğini geçici dizine dosya olarak yazar, uygun MIME türüyle paylaşır
  /// ve paylaşım tamamlandıktan sonra geçici dosyayı temizler.
  Future<void> shareTextAsFile({
    required String content,
    required String fileName,
    required String subject,
  }) async {
    final tempDir =
        await (tempDirectoryProvider?.call() ?? getTemporaryDirectory());
    final file = File('${tempDir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsString(content);
    try {
      final xFile = XFile(
        file.path,
        mimeType: mimeTypeForFileName(fileName),
      );
      if (shareFileHandler != null) {
        await shareFileHandler!(xFile, subject);
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [xFile],
            subject: subject,
          ),
        );
      }
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  /// Verilen metni sistem panosuna kopyalar.
  Future<void> copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }
}
