/// Desteklenen uygulama dilleri.
enum AppLang {
  tr,
  en,
}

/// Uygulama metinleri ve yerelleştirme yardımcı sınıfı (FR-12).
abstract final class AppStrings {
  static const Map<String, Map<AppLang, String>> _strings = {
    // Uygulama Adı (Tek kaynak)
    'app_name': {
      AppLang.tr: 'FlowForge',
      AppLang.en: 'FlowForge',
    },

    // Ortak Aksiyonlar
    'common.cancel': {
      AppLang.tr: 'İptal',
      AppLang.en: 'Cancel',
    },
    'common.done': {
      AppLang.tr: 'Tamam',
      AppLang.en: 'Done',
    },
    'common.save': {
      AppLang.tr: 'Kaydet',
      AppLang.en: 'Save',
    },
    'common.close': {
      AppLang.tr: 'Kapat',
      AppLang.en: 'Close',
    },
    'common.delete': {
      AppLang.tr: 'Sil',
      AppLang.en: 'Delete',
    },

    // Soru Başlıkları
    'q_trigger': {
      AppLang.tr: 'Akışı ne tetikleyecek?',
      AppLang.en: 'What triggers the workflow?',
    },
    'q_action': {
      AppLang.tr: 'Tetikleme sonrası ne yapılsın?',
      AppLang.en: 'What should happen after trigger?',
    },
    'q_condition': {
      AppLang.tr: 'Bir koşul kontrolü eklensin mi?',
      AppLang.en: 'Add a condition check?',
    },
    'q_output': {
      AppLang.tr: 'Sonuç nereye gönderilsin?',
      AppLang.en: 'Where should the output be sent?',
    },
    'q_branch_true': {
      AppLang.tr: 'Koşul DOĞRU ise ne yapılsın?',
      AppLang.en: 'If condition is TRUE, what to do?',
    },
    'q_branch_false': {
      AppLang.tr: 'Koşul YANLIŞ ise ne yapılsın?',
      AppLang.en: 'If condition is FALSE, what to do?',
    },
    'q_branch_continue': {
      AppLang.tr: 'Bu dala başka bir adım eklensin mi?',
      AppLang.en: 'Add another step to this branch?',
    },

    // Tetikleyici Seçenekleri
    'trigger.webhook': {
      AppLang.tr: 'Webhook (HTTP İsteği)',
      AppLang.en: 'Webhook (HTTP Request)',
    },
    'trigger.schedule': {
      AppLang.tr: 'Zamanlayıcı (Cron)',
      AppLang.en: 'Schedule (Cron)',
    },
    'trigger.telegramTrigger': {
      AppLang.tr: 'Telegram Mesajı',
      AppLang.en: 'Telegram Message',
    },

    // Aksiyon Seçenekleri
    'action.httpRequest': {
      AppLang.tr: 'HTTP İsteği Gönder',
      AppLang.en: 'Send HTTP Request',
    },
    'action.gmail': {
      AppLang.tr: 'Gmail E-postası Gönder',
      AppLang.en: 'Send Gmail Email',
    },
    'action.googleSheets': {
      AppLang.tr: 'Google Sheets\'e Satır Ekle',
      AppLang.en: 'Append to Google Sheets',
    },
    'action.telegram': {
      AppLang.tr: 'Telegram Mesajı Gönder',
      AppLang.en: 'Send Telegram Message',
    },
    'action.set': {
      AppLang.tr: 'Veri Alanlarını Düzenle (Set)',
      AppLang.en: 'Edit Fields (Set)',
    },
    'action.none': {
      AppLang.tr: 'İşlem yapmadan geç',
      AppLang.en: 'Skip action',
    },

    // Koşul Seçenekleri
    'cond.none': {
      AppLang.tr: 'Koşul yok, doğrudan devam et',
      AppLang.en: 'No condition, continue',
    },
    'cond.if': {
      AppLang.tr: 'Koşul ekle (IF / Else)',
      AppLang.en: 'Add condition (IF / Else)',
    },

    // Çıktı Seçenekleri
    'out.googleSheets': {
      AppLang.tr: 'Google Sheets\'e Kaydet',
      AppLang.en: 'Save to Google Sheets',
    },
    'out.telegram': {
      AppLang.tr: 'Telegram ile Bildir',
      AppLang.en: 'Notify via Telegram',
    },
    'out.gmail': {
      AppLang.tr: 'E-posta ile Bildir',
      AppLang.en: 'Notify via Email',
    },
    'out.respondToWebhook': {
      AppLang.tr: 'Webhook\'a Yanıt Dön',
      AppLang.en: 'Respond to Webhook',
    },

    // Dal Seçenekleri
    'branch.empty': {
      AppLang.tr: 'Bu dalda bir şey yapma (Boş bırak)',
      AppLang.en: 'Do nothing in this branch',
    },
    'branch.end': {
      AppLang.tr: 'Bu dalı tamamla',
      AppLang.en: 'Complete this branch',
    },

    // Ana Ekran & Kayıtlı Akışlar
    'saved.deleteTitle': {
      AppLang.tr: 'Workflow Silinsin mi?',
      AppLang.en: 'Delete Workflow?',
    },
    'saved.deleteBody': {
      AppLang.tr: '"{name}" akışı cihazdan kalıcı olarak silinecek.',
      AppLang.en: '"{name}" will be permanently deleted from this device.',
    },
    'saved.deleteCorruptedTitle': {
      AppLang.tr: 'Bozuk Kayıtlar Silinsin mi?',
      AppLang.en: 'Delete Corrupted Records?',
    },
    'saved.deleteCorruptedBody': {
      AppLang.tr:
          '{count} okunamayan veya desteklenmeyen sürümdeki kayıt kalıcı olarak silinecek.',
      AppLang.en:
          '{count} unreadable or unsupported record(s) will be permanently deleted.',
    },
    'saved.corruptedBanner': {
      AppLang.tr: '{count} bozuk kayıt okunamadığı için atlandı.',
      AppLang.en: '{count} corrupted record(s) skipped.',
    },
    'saved.cleanCorrupted': {
      AppLang.tr: 'Temizle',
      AppLang.en: 'Clean up',
    },
    'saved.emptyTitle': {
      AppLang.tr: 'Henüz kayıtlı akış yok',
      AppLang.en: 'No saved workflows yet',
    },
    'saved.emptySubtitle': {
      AppLang.tr:
          'Birkaç kısa soruyu cevaplayarak çevrimdışı olarak n8n JSON ve draw.io diyagramı oluşturabilirsiniz.',
      AppLang.en:
          'Answer a few quick questions to build n8n JSON and draw.io diagrams offline.',
    },
    'saved.nodeCount': {
      AppLang.tr: '{count} düğüm',
      AppLang.en: '{count} nodes',
    },
    'saved.rename': {
      AppLang.tr: 'Yeniden Adlandır',
      AppLang.en: 'Rename',
    },
    'saved.startNew': {
      AppLang.tr: 'Yeni Workflow Başlat',
      AppLang.en: 'Start New Workflow',
    },
    'workflow.renameTitle': {
      AppLang.tr: 'Workflow Adını Düzenle',
      AppLang.en: 'Rename Workflow',
    },
    'workflow.nameLabel': {
      AppLang.tr: 'Workflow adı',
      AppLang.en: 'Workflow name',
    },
    'storage.initFailedBanner': {
      AppLang.tr:
          'Yerel depolama başlatılamadı. Değişiklikler yalnızca bu oturumda geçici olarak tutulur.',
      AppLang.en:
          'Local storage could not be initialized. Changes will only persist for this session.',
    },

    // Soru Ekranı (Wizard)
    'wizard.branchTrue': {
      AppLang.tr: 'Koşul: DOĞRU dalı',
      AppLang.en: 'Condition: TRUE branch',
    },
    'wizard.branchFalse': {
      AppLang.tr: 'Koşul: YANLIŞ dalı',
      AppLang.en: 'Condition: FALSE branch',
    },
    'wizard.undo': {
      AppLang.tr: 'Geri al',
      AppLang.en: 'Undo',
    },
    'wizard.preview': {
      AppLang.tr: 'Önizleme',
      AppLang.en: 'Preview',
    },
    'wizard.previewCount': {
      AppLang.tr: 'Önizleme ({count})',
      AppLang.en: 'Preview ({count})',
    },
    'wizard.step': {
      AppLang.tr: 'Adım {step}',
      AppLang.en: 'Step {step}',
    },
    'wizard.completedTitle': {
      AppLang.tr: 'Akış Tasarımı Tamamlandı',
      AppLang.en: 'Workflow Design Complete',
    },
    'wizard.completedBody': {
      AppLang.tr:
          '{count} düğümden oluşan akışınız hazır. Önizlemede parametreleri düzenleyebilir veya doğrulama özetini inceleyebilirsiniz.',
      AppLang.en:
          'Your {count}-node workflow is ready. You can edit parameters in Preview or inspect the validation summary.',
    },
    'wizard.openPreview': {
      AppLang.tr: 'Canlı Önizlemeyi Aç',
      AppLang.en: 'Open Live Preview',
    },
    'wizard.openExport': {
      AppLang.tr: 'Doğrulama ve Dışa Aktarma Özeti',
      AppLang.en: 'Validation & Export Summary',
    },

    // Önizleme & Parametre Düzenleme
    'preview.fitScreen': {
      AppLang.tr: 'Ekrana sığdır',
      AppLang.en: 'Fit to screen',
    },
    'preview.zoomIn': {
      AppLang.tr: 'Yakınlaştır',
      AppLang.en: 'Zoom in',
    },
    'preview.zoomOut': {
      AppLang.tr: 'Uzaklaştır',
      AppLang.en: 'Zoom out',
    },
    'preview.renameTooltip': {
      AppLang.tr: 'Workflow adını düzenle',
      AppLang.en: 'Rename workflow',
    },
    'preview.summary': {
      AppLang.tr: 'Özet',
      AppLang.en: 'Summary',
    },
    'preview.hint': {
      AppLang.tr:
          'Parametre düzenlemek için bir düğüme dokunun. Yakınlaştırmak için sıkıştırın.',
      AppLang.en: 'Tap a node to edit parameters. Pinch to zoom.',
    },
    'preview.dismissHint': {
      AppLang.tr: 'İpucunu kapat',
      AppLang.en: 'Dismiss hint',
    },
    'preview.emptyTitle': {
      AppLang.tr: 'Henüz düğüm eklenmedi',
      AppLang.en: 'No nodes added yet',
    },
    'preview.emptySubtitle': {
      AppLang.tr:
          'İlk soruyu cevapladığınızda akış diyagramınız burada canlı olarak görünecek.',
      AppLang.en:
          'Your workflow diagram will appear here live after your first answer.',
    },
    'preview.backToWizard': {
      AppLang.tr: 'Soru Ekranına Dön',
      AppLang.en: 'Back to Questions',
    },
    'params.emptyInfo': {
      AppLang.tr:
          'Bu düğüm için önceden tanımlı parametre yok. İsterseniz aşağıdan özel anahtar/değer parametresi ekleyebilirsiniz.',
      AppLang.en:
          'No predefined parameters for this node. You can add custom key/value parameters below.',
    },
    'params.requiredHelper': {
      AppLang.tr: 'Zorunlu parametre',
      AppLang.en: 'Required parameter',
    },
    'params.addCustomTitle': {
      AppLang.tr: 'Özel Parametre Ekle',
      AppLang.en: 'Add Custom Parameter',
    },
    'params.keyLabel': {
      AppLang.tr: 'Anahtar',
      AppLang.en: 'Key',
    },
    'params.valueLabel': {
      AppLang.tr: 'Değer',
      AppLang.en: 'Value',
    },
    'params.addTooltip': {
      AppLang.tr: 'Parametre ekle',
      AppLang.en: 'Add parameter',
    },
    'params.saveButton': {
      AppLang.tr: 'Değişiklikleri Kaydet',
      AppLang.en: 'Save Changes',
    },

    // Dışa Aktarma
    'export.title': {
      AppLang.tr: 'Dışa Aktarma ve Kayıt',
      AppLang.en: 'Export & Save',
    },
    'export.warningsDialogTitle': {
      AppLang.tr: 'Uyarılar Mevcut',
      AppLang.en: 'Warnings Present',
    },
    'export.warningsDialogBody': {
      AppLang.tr:
          'Akışta uyarı seviyesinde bulgular var. Yine de dışa aktarmak istiyor musunuz?',
      AppLang.en: 'The workflow has warnings. Do you still want to export?',
    },
    'export.proceedAnyway': {
      AppLang.tr: 'Yine de aktar',
      AppLang.en: 'Export anyway',
    },
    'export.copiedSnack': {
      AppLang.tr: 'n8n JSON panoya kopyalandı.',
      AppLang.en: 'n8n JSON copied to clipboard.',
    },
    'export.fileErrorTitle': {
      AppLang.tr: 'Dosya Dışa Aktarılamadı',
      AppLang.en: 'File Export Failed',
    },
    'export.fileErrorBody': {
      AppLang.tr:
          'Dosya yazma veya paylaşım sırasında bir sorun oluştu ({error}). İsterseniz n8n JSON çıktısını doğrudan panoya kopyalayabilirsiniz.',
      AppLang.en:
          'Failed to write or share file ({error}). You can copy the n8n JSON directly to the clipboard instead.',
    },
    'export.fallbackCopyJson': {
      AppLang.tr: 'JSON\'u Panoya Kopyala',
      AppLang.en: 'Copy JSON to Clipboard',
    },
    'export.savedSnack': {
      AppLang.tr: '"{name}" cihaza kaydedildi.',
      AppLang.en: '"{name}" saved to device.',
    },
    'export.blockedBody': {
      AppLang.tr:
          'Kritik doğrulama hataları giderilmeden dışa aktarma çıktısı üretilmez.',
      AppLang.en: 'Fix critical validation errors before exporting.',
    },
    'export.shareN8n': {
      AppLang.tr: 'n8n JSON Paylaş',
      AppLang.en: 'Share n8n JSON',
    },
    'export.shareDrawio': {
      AppLang.tr: 'draw.io Paylaş',
      AppLang.en: 'Share draw.io',
    },
    'export.copyClipboard': {
      AppLang.tr: 'Panoya Kopyala',
      AppLang.en: 'Copy to Clipboard',
    },
    'export.bannerErrorTitle': {
      AppLang.tr: 'Dışa Aktarma Engellendi',
      AppLang.en: 'Export Blocked',
    },
    'export.bannerErrorBody': {
      AppLang.tr: 'Devam etmek için hata seviyesindeki bulguları düzeltin.',
      AppLang.en: 'Fix error-level issues to continue.',
    },
    'export.bannerWarningTitle': {
      AppLang.tr: 'Uyarılar Mevcut (Yine de Aktarılabilir)',
      AppLang.en: 'Warnings Found (Can Still Export)',
    },
    'export.bannerWarningBody': {
      AppLang.tr:
          'Eksik parametre veya bağlantısız düğüm uyarısı var; isterseniz yine de aktarabilirsiniz.',
      AppLang.en:
          'There are missing parameter or disconnected node warnings; you can still export if desired.',
    },
    'export.bannerCleanTitle': {
      AppLang.tr: 'Akış Dışa Aktarmaya Hazır',
      AppLang.en: 'Workflow Ready to Export',
    },
    'export.bannerCleanBody': {
      AppLang.tr: 'Tüm doğrulama kontrolleri sorunsuz geçti.',
      AppLang.en: 'All validation checks passed.',
    },

    // Ayarlar
    'settings.title': {
      AppLang.tr: 'Ayarlar',
      AppLang.en: 'Settings',
    },
    'settings.languageTitle': {
      AppLang.tr: 'Dil',
      AppLang.en: 'Language',
    },
    'settings.languageTr': {
      AppLang.tr: 'Türkçe',
      AppLang.en: 'Turkish',
    },
    'settings.languageEn': {
      AppLang.tr: 'İngilizce',
      AppLang.en: 'English',
    },
    'settings.themeTitle': {
      AppLang.tr: 'Tema',
      AppLang.en: 'Theme',
    },
    'settings.themeSystem': {
      AppLang.tr: 'Sistem',
      AppLang.en: 'System',
    },
    'settings.themeLight': {
      AppLang.tr: 'Açık',
      AppLang.en: 'Light',
    },
    'settings.themeDark': {
      AppLang.tr: 'Koyu',
      AppLang.en: 'Dark',
    },

    // Faz 8 — Yazarak Kur & Cihaz İçi Model Yönetimi
    'saved.writePrompt': {
      AppLang.tr: 'Yazarak Kur (Cihaz İçi AI)',
      AppLang.en: 'Build by Writing (On-Device AI)',
    },
    'prompt.title': {
      AppLang.tr: 'Yazarak Kur',
      AppLang.en: 'Build by Writing',
    },
    'prompt.subtitle': {
      AppLang.tr:
          'Otomasyon fikrinizi düz cümleyle yazın; cihaz içi model akış taslağını hazırlasın.',
      AppLang.en:
          'Describe your automation in plain language; the on-device model will draft the workflow.',
    },
    'prompt.inputLabel': {
      AppLang.tr: 'Otomasyon isteğiniz',
      AppLang.en: 'Your automation request',
    },
    'prompt.inputHint': {
      AppLang.tr:
          'Örn: Webhook gelince bir HTTP isteği gönder ve sonucu Telegram ile bildir.',
      AppLang.en:
          'E.g., When a webhook arrives, send an HTTP request and notify via Telegram.',
    },
    'prompt.generateButton': {
      AppLang.tr: 'Akışı Oluştur',
      AppLang.en: 'Generate Workflow',
    },
    'prompt.generating': {
      AppLang.tr: 'Akış adımları planlanıyor...',
      AppLang.en: 'Planning workflow steps...',
    },
    'prompt.useWizardButton': {
      AppLang.tr: 'Soru Sihirbazıyla Kur',
      AppLang.en: 'Use Question Wizard',
    },
    'prompt.modelReadyBadge': {
      AppLang.tr: 'Cihaz içi model hazır ({name})',
      AppLang.en: 'On-device model ready ({name})',
    },
    'prompt.modelMissingBadge': {
      AppLang.tr: 'Cihaz içi model henüz indirilmedi ({size} MB)',
      AppLang.en: 'On-device model not downloaded yet ({size} MB)',
    },
    'prompt.openDownloadButton': {
      AppLang.tr: 'Modeli İndir',
      AppLang.en: 'Download Model',
    },
    'prompt.emptyError': {
      AppLang.tr: 'Lütfen önce otomasyon isteğinizi yazın.',
      AppLang.en: 'Please type your automation request first.',
    },
    'prompt.fallbackSnack': {
      AppLang.tr:
          'Cihaz içi model isteği tamamlayamadı; soru sihirbazı ile devam edebilirsiniz.',
      AppLang.en:
          'The on-device model could not finish planning; continuing with the question wizard.',
    },
    'prompt.planningStepProgress': {
      AppLang.tr: 'Adım {steps} işleniyor...',
      AppLang.en: 'Processing step {steps}...',
    },
    'prompt.planningParamsProgress': {
      AppLang.tr: 'Parametreler doğrulanıyor ({steps} adım tamamlandı)...',
      AppLang.en: 'Verifying parameters ({steps} steps completed)...',
    },
    'prompt.cancelPlanningButton': {
      AppLang.tr: 'İptal',
      AppLang.en: 'Cancel',
    },
    'prompt.planningCancelledSnack': {
      AppLang.tr: 'Planlama iptal edildi ve model bellekten bırakıldı.',
      AppLang.en: 'Planning cancelled and model released from memory.',
    },
    'model.downloadTitle': {
      AppLang.tr: 'Cihaz İçi Dil Modeli İndirme',
      AppLang.en: 'Download On-Device Language Model',
    },
    'model.rationaleTitle': {
      AppLang.tr: 'Neden İndiriliyor?',
      AppLang.en: 'Why Download This Model?',
    },
    'model.rationaleBody': {
      AppLang.tr:
          'Bu küçük dil modeli yazdığınız doğal dil cümlelerini tamamen telefonunuzun içinde, hiçbir sunucuya veri göndermeden ve internet gerektirmeden akış adımlarına çevirir.',
      AppLang.en:
          'This compact language model translates your natural-language requests into workflow steps entirely on your device, offline and without sending data to any server.',
    },
    'model.sizeLabel': {
      AppLang.tr: 'İndirme Boyutu',
      AppLang.en: 'Download Size',
    },
    'model.licenseLabel': {
      AppLang.tr: 'Lisans',
      AppLang.en: 'License',
    },
    'model.wifiNotice': {
      AppLang.tr:
          'Dosya boyutu ({size} MB) nedeniyle Wi-Fi bağlantısı üzerinden indirmeniz önerilir. Açık onayınız olmadan hiçbir ağ isteği başlatılmaz.',
      AppLang.en:
          'Due to the file size ({size} MB), downloading over Wi-Fi is recommended. No network request starts without your explicit approval.',
    },
    'model.confirmDownloadButton': {
      AppLang.tr: 'Onayla ve İndir ({size} MB)',
      AppLang.en: 'Approve & Download ({size} MB)',
    },
    'model.cancelDownloadButton': {
      AppLang.tr: 'İndirmeyi İptal Et',
      AppLang.en: 'Cancel Download',
    },
    'model.skipToWizardButton': {
      AppLang.tr: 'İndirmeden Soru Sihirbazıyla Devam Et',
      AppLang.en: 'Skip & Continue with Question Wizard',
    },
    'model.downloadingStatus': {
      AppLang.tr:
          'İndiriliyor ve SHA-256 doğrulanıyor: %{percent} ({done} / {total} MB)',
      AppLang.en:
          'Downloading & verifying SHA-256: {percent}% ({done} / {total} MB)',
    },
    'model.readyStatus': {
      AppLang.tr: 'Model doğrulandı ve kullanıma hazır.',
      AppLang.en: 'Model verified and ready to use.',
    },
    'model.errorInsufficientDisk': {
      AppLang.tr:
          'Cihazda yeterli boş depolama alanı yok (en az {required} MB gerekli).',
      AppLang.en:
          'Insufficient free storage space on device (at least {required} MB required).',
    },
    'model.errorHashMismatch': {
      AppLang.tr:
          'İndirilen dosyanın SHA-256 bütünlük doğrulaması başarısız oldu; güvenlik için dosya silindi.',
      AppLang.en:
          'SHA-256 integrity verification failed for the downloaded file; the file was deleted for safety.',
    },
    'model.errorNetwork': {
      AppLang.tr: 'Model indirme sırasında ağ veya dosya hatası oluştu.',
      AppLang.en:
          'A network or file error occurred while downloading the model.',
    },
    'settings.modelSectionTitle': {
      AppLang.tr: 'Cihaz İçi Dil Modeli',
      AppLang.en: 'On-Device Language Model',
    },
    'settings.modelStatusReady': {
      AppLang.tr: 'Yüklü ({size} MB · {license})',
      AppLang.en: 'Installed ({size} MB · {license})',
    },
    'settings.modelStatusNotInstalled': {
      AppLang.tr: 'İndirilmedi ({size} MB · {license})',
      AppLang.en: 'Not downloaded ({size} MB · {license})',
    },
    'settings.modelDeleteButton': {
      AppLang.tr: 'Modeli Sil',
      AppLang.en: 'Delete Model',
    },
    'settings.modelDeleteTitle': {
      AppLang.tr: 'Dil Modeli Silinsin mi?',
      AppLang.en: 'Delete Language Model?',
    },
    'settings.modelDeleteBody': {
      AppLang.tr:
          '{name} modeli cihazdan silinecek ({size} MB alan açılır). Soru sihirbazı çalışmaya devam eder.',
      AppLang.en:
          '{name} will be removed from this device (frees {size} MB). The question wizard will continue to work.',
    },
    'settings.versionFooter': {
      AppLang.tr: 'FlowForge v1.0.0',
      AppLang.en: 'FlowForge v1.0.0',
    },
    'eval.title': {
      AppLang.tr: 'Geliştirici Ölçüm Aracı (SDD 14.7)',
      AppLang.en: 'Developer Evaluation Runner (SDD 14.7)',
    },
    'eval.subtitle': {
      AppLang.tr:
          'Gerçek cihaz içi modelle Koşul A/B/C/D ölçümünü çalıştırır (temperature=0, 3 tekrar) ve CSV paylaşır.',
      AppLang.en:
          'Runs Conditions A/B/C/D on the device model (temperature=0, 3 repeats) and shares a CSV report.',
    },
    'eval.splitLabel': {
      AppLang.tr: 'Veri Alt Kümesi',
      AppLang.en: 'Dataset Split',
    },
    'eval.splitDev': {
      AppLang.tr: 'Geliştirme (30)',
      AppLang.en: 'Dev (30)',
    },
    'eval.splitTest': {
      AppLang.tr: 'Test (70)',
      AppLang.en: 'Test (70)',
    },
    'eval.splitAll': {
      AppLang.tr: 'Tümü (100)',
      AppLang.en: 'All (100)',
    },
    'eval.conditionsLabel': {
      AppLang.tr: 'Koşullar',
      AppLang.en: 'Conditions',
    },
    'eval.startButton': {
      AppLang.tr: 'Ölçümü Başlat',
      AppLang.en: 'Start Evaluation',
    },
    'eval.cancelButton': {
      AppLang.tr: 'Ölçümü İptal Et',
      AppLang.en: 'Cancel Evaluation',
    },
    'eval.shareCsvButton': {
      AppLang.tr: 'CSV Paylaş',
      AppLang.en: 'Share CSV',
    },
    'eval.progressStatus': {
      AppLang.tr: '{cond} · {done}/{total} · Tekrar {repeat}',
      AppLang.en: '{cond} · {done}/{total} · Repeat {repeat}',
    },
    'eval.completedSummary': {
      AppLang.tr: 'Tamamlandı: {count} koşu CSV\'ye hazır.',
      AppLang.en: 'Completed: {count} runs ready for CSV export.',
    },
    'eval.cancelledSnack': {
      AppLang.tr: 'Ölçüm iptal edildi ve model bellekten bırakıldı.',
      AppLang.en: 'Evaluation cancelled and model unloaded.',
    },
    'eval.shareErrorSnack': {
      AppLang.tr: 'CSV paylaşımı başarısız oldu: {error}',
      AppLang.en: 'CSV share failed: {error}',
    },
    'settings.n8nSectionTitle': {
      AppLang.tr: 'n8n Sunucu Bağlantısı',
      AppLang.en: 'n8n Server Connection',
    },
    'settings.n8nUrlLabel': {
      AppLang.tr: 'n8n Taban Adresi',
      AppLang.en: 'n8n Base URL',
    },
    'settings.n8nUrlHint': {
      AppLang.tr: 'https://sunucunuz/api/v1',
      AppLang.en: 'https://your-server/api/v1',
    },
    'settings.n8nApiKeyLabel': {
      AppLang.tr: 'n8n API Anahtarı',
      AppLang.en: 'n8n API Key',
    },
    'settings.n8nSecurityNote': {
      AppLang.tr:
          'API anahtarınız yalnızca cihazın şifreli deposunda saklanır; Hive, log veya dosyalara yazılmaz.',
      AppLang.en:
          'Your API key is stored only in encrypted device storage and never written to Hive, logs, or files.',
    },
    'settings.n8nSavedSnack': {
      AppLang.tr: 'n8n bağlantı bilgileri şifreli depoya kaydedildi.',
      AppLang.en: 'n8n connection settings saved securely.',
    },
    'settings.n8nClearedSnack': {
      AppLang.tr: 'n8n bağlantı bilgileri temizlendi.',
      AppLang.en: 'n8n connection settings cleared.',
    },
    'settings.n8nClearButton': {
      AppLang.tr: 'Temizle',
      AppLang.en: 'Clear',
    },
    'export.sendToN8nButton': {
      AppLang.tr: 'n8n\'e Gönder',
      AppLang.en: 'Send to n8n',
    },
    'export.n8nNotConfiguredSnack': {
      AppLang.tr: 'Önce Ayarlar ekranından n8n adresi ve API anahtarını girin.',
      AppLang.en: 'Configure n8n base URL and API key in Settings first.',
    },
    'export.n8nSendSuccessTitle': {
      AppLang.tr: 'n8n\'e Gönderildi',
      AppLang.en: 'Sent to n8n',
    },
    'export.n8nSendSuccessBody': {
      AppLang.tr:
          'Akış pasif olarak oluşturuldu (ID: {id}). Gmail, Telegram ve Google Sheets kimlik bilgilerini n8n içinde tanımlamayı unutmayın.',
      AppLang.en:
          'Workflow created as inactive (ID: {id}). Remember to attach Gmail, Telegram, and Google Sheets credentials inside n8n.',
    },
    'export.n8nSendErrorTitle': {
      AppLang.tr: 'n8n Gönderimi Başarısız',
      AppLang.en: 'n8n Upload Failed',
    },
    'export.n8nErrorUnauthorized': {
      AppLang.tr:
          'API anahtarı geçersiz veya yetkisiz (401/403). İsterseniz JSON dosyasını paylaşabilir veya panoya kopyalayabilirsiniz.',
      AppLang.en:
          'API key is invalid or unauthorized (401/403). You can share the JSON file or copy it to the clipboard instead.',
    },
    'export.n8nErrorRejected': {
      AppLang.tr:
          'n8n sunucusu akış gövdesini reddetti (400/422). Dosya paylaşımı veya pano kopyalama alternatifini kullanabilirsiniz.',
      AppLang.en:
          'The n8n server rejected the workflow payload (400/422). You can share or copy the JSON instead.',
    },
    'export.n8nErrorNetwork': {
      AppLang.tr:
          'n8n sunucusuna ulaşılamadı veya zaman aşımı oluştu. Dosya paylaşımı veya pano kopyalama alternatifini kullanabilirsiniz.',
      AppLang.en:
          'Could not reach the n8n server or the request timed out. You can share or copy the JSON instead.',
    },
    'export.n8nInsecureHttpTitle': {
      AppLang.tr: 'Güvensiz HTTP Adresi',
      AppLang.en: 'Insecure HTTP Address',
    },
    'export.n8nInsecureHttpBody': {
      AppLang.tr:
          'Girilen n8n adresi HTTPS değil. API anahtarı şifresiz gönderileceği için yalnızca güvendiğiniz yerel ağda onaylayın.',
      AppLang.en:
          'The configured n8n address uses plain HTTP. Approve only on a trusted local network.',
    },
    'export.n8nSendInsecureAnyway': {
      AppLang.tr: 'Yine de HTTP ile Gönder',
      AppLang.en: 'Send over HTTP anyway',
    },
  };

  /// Katalogda tanımlı tüm çeviri anahtarları.
  static Iterable<String> get allKeys => _strings.keys;

  /// Belirtilen [key] ve [lang] için metni döndürür.
  ///
  /// Anahtar veya dil bulunamazsa, anahtar adını içeren bir [StateError] fırlatır.
  static String lookup(String key, AppLang lang) {
    final entry = _strings[key];
    if (entry == null || !entry.containsKey(lang)) {
      throw StateError('Çeviri anahtarı bulunamadı: "$key" ($lang)');
    }
    return entry[lang]!;
  }

  /// Yer tutucu (`{name}`, `{count}` vb.) içeren çeviri metnini biçimlendirir.
  static String format(
    String key,
    AppLang lang,
    Map<String, Object> args,
  ) {
    var text = lookup(key, lang);
    for (final entry in args.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value.toString());
    }
    return text;
  }
}
