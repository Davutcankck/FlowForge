import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/ai/flow_planner.dart';
import '../../core/ai/llm_client.dart';
import '../../services/local_llm_client.dart';
import '../../services/model_descriptor.dart';
import '../../services/model_manager.dart';

/// Varsayılan model tanımı sağlayıcısı.
final modelDescriptorProvider = Provider<ModelDescriptor>((ref) {
  return defaultLocalModelDescriptor;
});

/// Model yöneticisi sağlayıcısı (testlerde geçici dizin + sahte HTTP ile override edilir).
final modelManagerProvider = Provider<ModelManager>((ref) {
  final descriptor = ref.watch(modelDescriptorProvider);
  final manager = ModelManager(
    descriptor: descriptor,
    modelsDirectoryProvider: () async {
      final base = await getApplicationSupportDirectory();
      return Directory('${base.path}${Platform.pathSeparator}models');
    },
  );
  ref.onDispose(manager.dispose);
  return manager;
});

/// Reaktif model kurulum durumu sağlayıcısı.
final localModelStateProvider =
    StateNotifierProvider<LocalModelStateController, LocalModelState>((ref) {
  final manager = ref.watch(modelManagerProvider);
  final controller = LocalModelStateController(manager);
  return controller;
});

class LocalModelStateController extends StateNotifier<LocalModelState> {
  LocalModelStateController(this._manager) : super(_manager.currentState) {
    _sub = _manager.stateStream.listen((next) {
      if (mounted) {
        state = next;
      }
    });
    unawaited(refresh());
  }

  final ModelManager _manager;
  StreamSubscription<LocalModelState>? _sub;

  Future<void> refresh() async {
    final next = await _manager.refreshStatus();
    if (mounted) {
      state = next;
    }
  }

  Future<void> startApprovedDownload() async {
    final next = await _manager.downloadWithConsent();
    if (mounted) {
      state = next;
    }
  }

  Future<void> cancelDownload() async {
    await _manager.cancelDownload();
  }

  Future<void> deleteModel() async {
    final next = await _manager.deleteModel();
    if (mounted) {
      state = next;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Cihaz içi [LocalLlmClient] sağlayıcısı.
final localLlmClientProvider = Provider<LocalLlmClient>((ref) {
  final manager = ref.watch(modelManagerProvider);
  final client = LocalLlmClient(
    resolveModelPath: () async {
      final status = await manager.refreshStatus();
      return status.isReady ? status.filePath : null;
    },
  );
  ref.onDispose(() {
    unawaited(client.unload());
  });
  return client;
});

/// [FlowPlanner] tarafından kullanılan aktif [LlmClient]
/// (testlerde [FakeLlmClient] ile override edilebilir).
final activeLlmClientProvider = Provider<LlmClient>((ref) {
  return ref.watch(localLlmClientProvider);
});

/// `PromptScreen` tarafından kullanılan çalışma zamanı tür kontrolsüz
/// planlayıcı ayarları (Faz 9 Madde e).
@immutable
class PlannerOptions {
  const PlannerOptions({
    this.mode = PlannerMode.stepByStep,
    this.extractParameters = true,
    this.maxRepairRounds = 2,
  });

  final PlannerMode mode;
  final bool extractParameters;
  final int maxRepairRounds;
}

/// Varsayılan [PlannerOptions] sağlayıcısı.
final plannerOptionsProvider = Provider<PlannerOptions>((ref) {
  return const PlannerOptions();
});
