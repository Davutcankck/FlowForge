import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'model_descriptor.dart';

/// Cihaz içi model dosyasının kurulum durumu.
enum LocalModelStatus {
  notInstalled,
  downloading,
  ready,
  error,
}

/// Model indirme hata türleri (yerelleştirilmiş mesaj eşlemesi için).
enum ModelErrorKind {
  insufficientDiskSpace,
  hashMismatch,
  networkOrIo,
}

/// Model yöneticisinin değiştirilemez anlık durumu.
@immutable
class LocalModelState {
  const LocalModelState({
    required this.descriptor,
    required this.status,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.filePath,
    this.errorKind,
    this.errorDetail,
  });

  final ModelDescriptor descriptor;
  final LocalModelStatus status;
  final int downloadedBytes;
  final int totalBytes;
  final String? filePath;
  final ModelErrorKind? errorKind;
  final String? errorDetail;

  bool get isReady => status == LocalModelStatus.ready && filePath != null;
  bool get isDownloading => status == LocalModelStatus.downloading;

  double get progress {
    final target = totalBytes > 0 ? totalBytes : descriptor.expectedBytes;
    if (target <= 0) return 0;
    return (downloadedBytes / target).clamp(0.0, 1.0);
  }

  LocalModelState copyWith({
    LocalModelStatus? status,
    int? downloadedBytes,
    int? totalBytes,
    String? filePath,
    bool clearFilePath = false,
    ModelErrorKind? errorKind,
    bool clearError = false,
    String? errorDetail,
  }) {
    return LocalModelState(
      descriptor: descriptor,
      status: status ?? this.status,
      downloadedBytes: downloadedBytes ??
          (this.status == LocalModelStatus.ready
              ? descriptor.expectedBytes
              : this.downloadedBytes),
      totalBytes: totalBytes ?? this.totalBytes,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      errorKind: clearError ? null : (errorKind ?? this.errorKind),
      errorDetail: clearError ? null : (errorDetail ?? this.errorDetail),
    );
  }
}

/// Hedef dizindeki boş disk alanını (bayt) döndüren soyutlama.
typedef FreeDiskBytesCheck = Future<int?> Function(Directory directory);

/// Android `StatFs` platform kanalından boş disk alanını sorgular;
/// masaüstü/test veya başsız izolat ortamında kanal yoksa `null` döner.
Future<int?> defaultPlatformFreeDiskBytes(Directory directory) async {
  const channel = MethodChannel('com.example.flowforge/storage');
  try {
    final bytes = await channel.invokeMethod<int>(
      'getFreeBytes',
      <String, Object>{'path': directory.path},
    );
    return bytes;
  } catch (_) {
    return null;
  }
}

class _SingleDigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

class _DownloadCanceledException implements Exception {
  const _DownloadCanceledException();
}

/// Cihaz içi model dosyasını açık kullanıcı onayı, boş disk kontrolü,
/// `.part` geçici yazımı, akışlı SHA-256 doğrulaması ve atomik `rename` ile yönetir.
class ModelManager {
  ModelManager({
    this.descriptor = defaultLocalModelDescriptor,
    required this.modelsDirectoryProvider,
    http.Client? httpClient,
    FreeDiskBytesCheck? freeDiskBytesCheck,
  })  : _injectedHttpClient = httpClient,
        _freeDiskBytesCheck =
            freeDiskBytesCheck ?? defaultPlatformFreeDiskBytes,
        _state = LocalModelState(
          descriptor: descriptor,
          status: LocalModelStatus.notInstalled,
        );

  final ModelDescriptor descriptor;
  final Future<Directory> Function() modelsDirectoryProvider;
  final http.Client? _injectedHttpClient;
  final FreeDiskBytesCheck _freeDiskBytesCheck;

  http.Client? _ownedHttpClient;
  http.Client get _client =>
      _injectedHttpClient ?? (_ownedHttpClient ??= http.Client());

  final StreamController<LocalModelState> _controller =
      StreamController<LocalModelState>.broadcast();

  LocalModelState _state;
  bool _cancelRequested = false;

  LocalModelState get currentState => _state;
  Stream<LocalModelState> get stateStream => _controller.stream;

  void _emit(LocalModelState next) {
    _state = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  String _joinPath(Directory dir, String name) {
    final sep = Platform.pathSeparator;
    final cleanDir = dir.path.endsWith(sep)
        ? dir.path.substring(0, dir.path.length - 1)
        : dir.path;
    return '$cleanDir$sep$name';
  }

  /// Disk üzerindeki mevcut model dosyasını ağ çağrısı yapmadan kontrol eder.
  Future<LocalModelState> refreshStatus() async {
    if (_state.isDownloading) return _state;

    try {
      final dir = await modelsDirectoryProvider();
      final targetFile = File(_joinPath(dir, descriptor.fileName));
      if (targetFile.existsSync() &&
          targetFile.lengthSync() == descriptor.expectedBytes) {
        _emit(
          LocalModelState(
            descriptor: descriptor,
            status: LocalModelStatus.ready,
            downloadedBytes: descriptor.expectedBytes,
            totalBytes: descriptor.expectedBytes,
            filePath: targetFile.path,
          ),
        );
        return _state;
      }
    } catch (_) {
      // Başsız widget testi gibi path_provider olmayan ortamlarda güvenli geri dönüş.
    }

    _emit(
      LocalModelState(
        descriptor: descriptor,
        status: LocalModelStatus.notInstalled,
      ),
    );
    return _state;
  }

  /// Yalnızca kullanıcı açık onay verdiğinde çağrılır (NFR-09).
  ///
  /// Sıra: boş disk kontrolü -> `.part` dosyasına akışlı yazım + SHA-256 ->
  /// boyut & SHA-256 karşılaştırması -> atomik `rename`.
  Future<LocalModelState> downloadWithConsent() async {
    if (_state.isDownloading) return _state;

    Directory dir;
    try {
      dir = await modelsDirectoryProvider();
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
    } catch (error) {
      _emit(
        LocalModelState(
          descriptor: descriptor,
          status: LocalModelStatus.error,
          errorKind: ModelErrorKind.networkOrIo,
          errorDetail: '$error',
        ),
      );
      return _state;
    }

    // 1. Boş disk alanı kontrolü (ağ isteği başlamadan önce!)
    final freeBytes = await _freeDiskBytesCheck(dir);
    if (freeBytes != null && freeBytes < descriptor.requiredFreeBytes) {
      _emit(
        LocalModelState(
          descriptor: descriptor,
          status: LocalModelStatus.error,
          errorKind: ModelErrorKind.insufficientDiskSpace,
        ),
      );
      return _state;
    }

    final targetPath = _joinPath(dir, descriptor.fileName);
    final targetFile = File(targetPath);
    final partFile = File('$targetPath.part');

    if (partFile.existsSync()) {
      partFile.deleteSync();
    }

    _cancelRequested = false;
    _emit(
      LocalModelState(
        descriptor: descriptor,
        status: LocalModelStatus.downloading,
        downloadedBytes: 0,
        totalBytes: descriptor.expectedBytes,
      ),
    );

    RandomAccessFile? raf;
    try {
      final request = http.Request('GET', Uri.parse(descriptor.url));
      final response = await _client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}');
      }

      final digestSink = _SingleDigestSink();
      final ByteConversionSink hashSink =
          sha256.startChunkedConversion(digestSink);
      raf = partFile.openSync(mode: FileMode.write);

      var downloaded = 0;
      final declaredTotal =
          response.contentLength != null && response.contentLength! > 0
              ? response.contentLength!
              : descriptor.expectedBytes;

      await for (final chunk in response.stream) {
        if (_cancelRequested) {
          throw const _DownloadCanceledException();
        }
        raf.writeFromSync(chunk);
        hashSink.add(chunk);
        downloaded += chunk.length;
        _emit(
          LocalModelState(
            descriptor: descriptor,
            status: LocalModelStatus.downloading,
            downloadedBytes: downloaded,
            totalBytes: declaredTotal,
          ),
        );
      }

      raf.flushSync();
      raf.closeSync();
      raf = null;
      hashSink.close();

      final actualHash = digestSink.value?.toString().toLowerCase() ?? '';
      final expectedHash = descriptor.sha256.toLowerCase();

      // 2. Boyut ve SHA-256 bütünlük doğrulaması
      if (downloaded != descriptor.expectedBytes ||
          actualHash != expectedHash) {
        _safeDeleteSync(partFile);
        _safeDeleteSync(targetFile);
        _emit(
          LocalModelState(
            descriptor: descriptor,
            status: LocalModelStatus.error,
            errorKind: ModelErrorKind.hashMismatch,
          ),
        );
        return _state;
      }

      // 3. Atomik rename (.part -> nihai dosya adı)
      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }
      partFile.renameSync(targetPath);

      _emit(
        LocalModelState(
          descriptor: descriptor,
          status: LocalModelStatus.ready,
          downloadedBytes: downloaded,
          totalBytes: descriptor.expectedBytes,
          filePath: targetPath,
        ),
      );
      return _state;
    } on _DownloadCanceledException {
      _safeCloseSync(raf);
      _safeDeleteSync(partFile);
      _emit(
        LocalModelState(
          descriptor: descriptor,
          status: LocalModelStatus.notInstalled,
        ),
      );
      return _state;
    } catch (error) {
      _safeCloseSync(raf);
      _safeDeleteSync(partFile);
      _emit(
        LocalModelState(
          descriptor: descriptor,
          status: LocalModelStatus.error,
          errorKind: ModelErrorKind.networkOrIo,
          errorDetail: '$error',
        ),
      );
      return _state;
    }
  }

  /// Devam eden indirmeyi iptal eder ve `.part` dosyasını temizler.
  Future<void> cancelDownload() async {
    _cancelRequested = true;
  }

  /// Yüklü modeli ve varsa yarım kalan `.part` dosyasını diskten siler.
  Future<LocalModelState> deleteModel() async {
    _cancelRequested = true;
    try {
      final dir = await modelsDirectoryProvider();
      final targetFile = File(_joinPath(dir, descriptor.fileName));
      final partFile = File('${targetFile.path}.part');
      _safeDeleteSync(partFile);
      _safeDeleteSync(targetFile);
    } catch (_) {
      // Silinecek dizine erişilemiyorsa durum yine sıfırlanır.
    }

    _emit(
      LocalModelState(
        descriptor: descriptor,
        status: LocalModelStatus.notInstalled,
      ),
    );
    return _state;
  }

  void _safeCloseSync(RandomAccessFile? raf) {
    try {
      raf?.closeSync();
    } catch (_) {}
  }

  void _safeDeleteSync(File file) {
    try {
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {}
  }

  void dispose() {
    _cancelRequested = true;
    _ownedHttpClient?.close();
    if (!_controller.isClosed) {
      _controller.close();
    }
  }
}
