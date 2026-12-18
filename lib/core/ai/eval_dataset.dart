import '../l10n/app_strings.dart';
import 'eval_models.dart';

/// Faz 10 — 100 doğal dil isteği veri kümesi (60 TR / 40 EN · 30 dev / 70 test).
///
/// Gruplar:
/// - `S1`: Temel lineer akışlar (26: 16 TR / 10 EN)
/// - `S2`: Çok adımlı zincirleme akışlar (18: 11 TR / 7 EN)
/// - `S3`: Tek seviye IF dallanmalı akışlar (20: 12 TR / 8 EN)
/// - `S4`: İç içe 2 seviye IF dallanmalı akışlar (6: 4 TR / 2 EN)
/// - `Z1`: Eksik parametre (6: 4 TR / 2 EN) — uydurma URL/path olmamalı
/// - `Z2`: Olumsuzlama / negation (6: 4 TR / 2 EN) — yasaklı node olmamalı
/// - `Z3`: Karışık dil / code-switching (6: 3 TR / 3 EN)
/// - `Z4`: Katalogda olmayan node (6: 3 TR / 3 EN) — `expectedAnswers: null`
/// - `Z5`: Belirsiz / eksik niyetli istek (6: 3 TR / 3 EN) — `expectedAnswers: null`
const List<EvalCase> nlEvalDataset = <EvalCase>[
  // ── S1: Temel Lineer Akışlar (26: 16 TR / 10 EN · 8 dev / 18 test) ────────
  EvalCase(
    id: 's1-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /siparis-yeni tetiklenince https://api.magaza.com/v1/orders adresine POST gönder ve sonucu Telegram ile bildir.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'siparis-yeni'},
      'httpRequest': {
        'url': 'https://api.magaza.com/v1/orders',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's1-tr-02',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Her sabah zamanlayıcı çalıştığında https://api.kur.gov.tr/gunluk adresinden GET ile veri çek ve Google Sheets tablosuna yaz.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.kur.gov.tr/gunluk',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's1-tr-03',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Telegram üzerinden yeni bir mesaj geldiğinde veriyi Set düğümüyle düzenle ve Gmail ile e-posta olarak ilet.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-04',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /odeme-onay çağrıldığında ara işlem yapmadan doğrudan webhook yanıtı döndür.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.none',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'odeme-onay'},
    },
  ),
  EvalCase(
    id: 's1-tr-05',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Belirli aralıklarla zamanlayıcı tetiklenince Gmail ile rapor e-postası hazırla ve kaydını Google Sheets\'e ekle.',
    expectedAnswers: [
      'trigger.schedule',
      'action.gmail',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-06',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Telegram mesajı geldiğinde https://api.destek.org/tickets adresine POST isteği at ve sonucu Google Sheets\'e kaydet.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.destek.org/tickets',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's1-tr-07',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /kullanici-kayit gelince Google Sheets\'e satır ekle ve ardından Gmail üzerinden bilgilendirme gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.googleSheets',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'kullanici-kayit'},
    },
  ),
  EvalCase(
    id: 's1-tr-08',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Zamanlayıcı her saat çalıştığında hiçbir ara aksiyon yapmadan Telegram kanalına hatırlatma mesajı at.',
    expectedAnswers: [
      'trigger.schedule',
      'action.none',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-09',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /stok-sil geldiğinde https://api.depo.net/items/42 adresine DELETE isteği gönder ve webhook yanıtı dön.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'stok-sil'},
      'httpRequest': {
        'url': 'https://api.depo.net/items/42',
        'method': 'DELETE',
      },
    },
  ),
  EvalCase(
    id: 's1-tr-10',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Telegram botuna mesaj düştüğünde hiçbir işlem yapmadan doğrudan Google Sheets listesine kaydet.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.none',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-11',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /fatura-guncelle gelince https://api.muhasebe.tr/invoices adresine PUT isteği gönder ve Gmail ile özet yolla.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'fatura-guncelle'},
      'httpRequest': {
        'url': 'https://api.muhasebe.tr/invoices',
        'method': 'PUT',
      },
    },
  ),
  EvalCase(
    id: 's1-tr-12',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Zamanlayıcı tetiklendiğinde alanları Set ile biçimlendir ve sonucu Gmail üzerinden gönder.',
    expectedAnswers: [
      'trigger.schedule',
      'action.set',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-13',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /abone-ekle isteği gelince veriyi Set ile temizle ve Google Sheets tablosuna aktar.',
    expectedAnswers: [
      'trigger.webhook',
      'action.set',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'abone-ekle'},
    },
  ),
  EvalCase(
    id: 's1-tr-14',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Telegram mesajı geldiğinde önce Telegram aksiyonuyla bilgi mesajı işle ve ardından Gmail\'e arşiv e-postası gönder.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.telegram',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-15',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Zamanlayıcı her gece çalıştığında Google Sheets verisini işle ve sonucu Telegram\'dan paylaş.',
    expectedAnswers: [
      'trigger.schedule',
      'action.googleSheets',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-tr-16',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S1',
    prompt:
        'Webhook /saglik-kontrol çağrıldığında https://durum.servisim.com/ping adresine GET isteği at ve webhook yanıtı döndür.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'saglik-kontrol'},
      'httpRequest': {
        'url': 'https://durum.servisim.com/ping',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's1-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'When webhook /new-lead arrives, send a POST request to https://api.crm.example.org/leads and notify via Telegram.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'new-lead'},
      'httpRequest': {
        'url': 'https://api.crm.example.org/leads',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's1-en-02',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'On a recurring schedule, fetch data with GET from https://api.weather.example.org/today and save it to Google Sheets.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.weather.example.org/today',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's1-en-03',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'When a Telegram message triggers the flow, format fields with Set and send an email via Gmail.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-en-04',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'When webhook /echo-check is called, perform no action and immediately respond to the webhook.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.none',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'echo-check'},
    },
  ),
  EvalCase(
    id: 's1-en-05',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'Every morning on schedule, do no intermediate action and send a reminder via Gmail.',
    expectedAnswers: [
      'trigger.schedule',
      'action.none',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-en-06',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'When a Telegram message arrives, send a POST request to https://api.helpdesk.example.com/events and send a Gmail confirmation.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.httpRequest',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.helpdesk.example.com/events',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's1-en-07',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'On webhook /patch-profile, send a PATCH request to https://api.users.example.com/profile and respond to webhook.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'patch-profile'},
      'httpRequest': {
        'url': 'https://api.users.example.com/profile',
        'method': 'PATCH',
      },
    },
  ),
  EvalCase(
    id: 's1-en-08',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'On schedule trigger, update Google Sheets first and then send an email summary with Gmail.',
    expectedAnswers: [
      'trigger.schedule',
      'action.googleSheets',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-en-09',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'When a Telegram trigger fires, skip actions and directly log the incoming item to Google Sheets.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.none',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's1-en-10',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S1',
    prompt:
        'When webhook /audit-event is received, transform fields with Set and notify on Telegram.',
    expectedAnswers: [
      'trigger.webhook',
      'action.set',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'audit-event'},
    },
  ),

  // ── S2: Çok Adımlı Zincirleme Akışlar (18: 11 TR / 7 EN · 5 dev / 13 test) ─
  EvalCase(
    id: 's2-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Webhook /siparis-zincir gelince https://api.erp.com.tr/order adresine POST at, çıktıyı Google Sheets\'e yaz ve ardından Telegram mesajı da gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'action.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'siparis-zincir'},
      'httpRequest': {
        'url': 'https://api.erp.com.tr/order',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's2-tr-02',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Webhook /form-al gelince veriyi Set ile hazırla, webhook yanıtı döndür ve devamında Gmail ile yöneticiye e-posta at.',
    expectedAnswers: [
      'trigger.webhook',
      'action.set',
      'cond.none',
      'out.respondToWebhook',
      'action.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'form-al'},
    },
  ),
  EvalCase(
    id: 's2-tr-03',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Zamanlayıcı çalıştığında https://api.rapor.tr/ozet adresinden GET ile veriyi çek, Google Sheets\'e kaydet, ardından Set ile özetle ve Gmail gönder.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'action.set',
      'action.gmail',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.rapor.tr/ozet',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's2-tr-04',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Telegram mesajı gelince veriyi Set ile düzenle, Google Sheets\'e yaz ve hemen arkasından Telegram ile onay mesajı gönder.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.none',
      'out.googleSheets',
      'action.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's2-tr-05',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Webhook /kargo-bildirim gelince https://api.lojistik.tr/track adresine POST gönder, Telegram çıktısı üret ve sonrasında Google Sheets\'e de işle.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.telegram',
      'action.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'kargo-bildirim'},
      'httpRequest': {
        'url': 'https://api.lojistik.tr/track',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's2-tr-06',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Zamanlayıcı tetiklenince Google Sheets\'ten işlem başlat, Gmail çıktısı gönder ve devamında Telegram bilgilendirmesi ekle.',
    expectedAnswers: [
      'trigger.schedule',
      'action.googleSheets',
      'cond.none',
      'out.gmail',
      'action.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's2-tr-07',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Webhook /oturum-dogrula gelince https://auth.ornek.tr/verify adresine POST at, webhook yanıtı dön, ardından Google Sheets\'e log yaz.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.respondToWebhook',
      'action.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'oturum-dogrula'},
      'httpRequest': {
        'url': 'https://auth.ornek.tr/verify',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's2-tr-08',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Telegram tetikleyicisi çalıştığında Gmail aksiyonu çalıştır, Google Sheets çıktısına yaz ve ardından Set adımı ekle.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.gmail',
      'cond.none',
      'out.googleSheets',
      'action.set',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's2-tr-09',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Webhook /envanter gelince Set ile alanları hazırla, Google Sheets\'e yaz, ardından https://api.depo.tr/sync adresine POST at ve Telegram gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.set',
      'cond.none',
      'out.googleSheets',
      'action.httpRequest',
      'action.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'envanter'},
      'httpRequest': {
        'url': 'https://api.depo.tr/sync',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's2-tr-10',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Zamanlayıcı çalıştığında Set ile tarih alanını hazırla, Telegram çıktısı yolla ve ardından Google Sheets\'e kayıt düş.',
    expectedAnswers: [
      'trigger.schedule',
      'action.set',
      'cond.none',
      'out.telegram',
      'action.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's2-tr-11',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S2',
    prompt:
        'Webhook /alarm gelince doğrudan Telegram çıktısı gönder, devamında Gmail ile e-posta at ve Google Sheets\'e kaydet.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.none',
      'out.telegram',
      'action.gmail',
      'action.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'alarm'},
    },
  ),
  EvalCase(
    id: 's2-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'When webhook /order-chain arrives, POST to https://api.store.example.com/orders, write output to Google Sheets, and then send a Telegram alert.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'action.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'order-chain'},
      'httpRequest': {
        'url': 'https://api.store.example.com/orders',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's2-en-02',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'On webhook /fast-ack, prepare fields with Set, respond to the webhook, and afterwards send an email via Gmail.',
    expectedAnswers: [
      'trigger.webhook',
      'action.set',
      'cond.none',
      'out.respondToWebhook',
      'action.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'fast-ack'},
    },
  ),
  EvalCase(
    id: 's2-en-03',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'On a schedule trigger, GET https://api.metrics.example.com/daily, save to Google Sheets, and then send a Gmail report.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'action.gmail',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.metrics.example.com/daily',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's2-en-04',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'When a Telegram message arrives, normalize data with Set, output to Gmail, and also append a row to Google Sheets.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.none',
      'out.gmail',
      'action.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's2-en-05',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'When webhook /billing-hook triggers, POST to https://api.pay.example.com/charge, respond to webhook, and then notify via Telegram.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.respondToWebhook',
      'action.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'billing-hook'},
      'httpRequest': {
        'url': 'https://api.pay.example.com/charge',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's2-en-06',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'On schedule, skip initial action, send output to Telegram, then format with Set and archive in Google Sheets.',
    expectedAnswers: [
      'trigger.schedule',
      'action.none',
      'cond.none',
      'out.telegram',
      'action.set',
      'action.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's2-en-07',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S2',
    prompt:
        'When Telegram triggers, call https://api.bot.example.com/log with POST, output to Google Sheets, and follow up with Telegram.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'action.telegram',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.bot.example.com/log',
        'method': 'POST',
      },
    },
  ),

  // ── S3: Tek Seviye IF Dallanmalı Akışlar (20: 12 TR / 8 EN · 6 dev / 14 test)
  EvalCase(
    id: 's3-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Webhook /odeme-kontrol gelince https://api.banka.tr/check adresine POST isteği at; koşul doğruysa Google Sheets\'e yaz, yanlışsa Telegram\'dan bildir.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'odeme-kontrol'},
      'httpRequest': {
        'url': 'https://api.banka.tr/check',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's3-tr-02',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Zamanlayıcı her saat çalıştığında https://api.stok.tr/kritik adresine GET at; koşul doğruysa Telegram uyarısı gönder, yanlışsa hiçbir şey yapma.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.if',
      'out.telegram',
      'branch.end',
      'branch.empty',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.stok.tr/kritik',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's3-tr-03',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Telegram mesajı gelince Set ile alanları ayıkla ve koşul ekle: doğruysa Gmail gönder, değilse Google Sheets\'e kaydet.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.if',
      'out.gmail',
      'branch.end',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's3-tr-04',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Webhook /onay-akisi gelince doğrudan koşula bak: doğruysa hiçbir şey yapma, yanlışsa Gmail ile hata e-postası gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.if',
      'branch.empty',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'onay-akisi'},
    },
  ),
  EvalCase(
    id: 's3-tr-05',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Webhook /uyelik gelince https://api.uyelik.tr/validate adresine POST at; doğruysa webhook yanıtı dön, yanlışsa Telegram\'dan uyarı ver.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.respondToWebhook',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'uyelik'},
      'httpRequest': {
        'url': 'https://api.uyelik.tr/validate',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's3-tr-06',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Zamanlayıcı tetiklenince Google Sheets aksiyonu çalıştır ve koşul kontrol et: doğruysa Gmail gönder, yanlışsa Telegram mesajı at.',
    expectedAnswers: [
      'trigger.schedule',
      'action.googleSheets',
      'cond.if',
      'out.gmail',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's3-tr-07',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Telegram tetikleyicisi çalıştığında https://api.moderasyon.tr/scan adresine POST at; doğruysa Google Sheets\'e yaz, değilse hiçbir şey yapma.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'branch.empty',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.moderasyon.tr/scan',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's3-tr-08',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Webhook /iade-talep gelince Set ile veriyi hazırla ve koşula göre dallandır: doğruysa Google Sheets\'e yazıp Gmail gönder, yanlışsa Telegram gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.set',
      'cond.if',
      'out.googleSheets',
      'action.gmail',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'iade-talep'},
    },
  ),
  EvalCase(
    id: 's3-tr-09',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Zamanlayıcı çalıştığında doğrudan koşula gir: doğruysa Google Sheets\'e yaz, yanlışsa Gmail ile yöneticiye bildir.',
    expectedAnswers: [
      'trigger.schedule',
      'action.none',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's3-tr-10',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Webhook /bakiye-sorgu gelince https://api.cuzdan.tr/balance adresine GET at; doğruysa webhook yanıtı dön, yanlışsa Gmail gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.respondToWebhook',
      'branch.end',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'bakiye-sorgu'},
      'httpRequest': {
        'url': 'https://api.cuzdan.tr/balance',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's3-tr-11',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Telegram mesajı gelince doğrudan koşul kontrolü yap: doğruysa Telegram mesajı gönder, yanlışsa Google Sheets\'e kaydet.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.none',
      'cond.if',
      'out.telegram',
      'branch.end',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's3-tr-12',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S3',
    prompt:
        'Webhook /kupon-kontrol gelince https://api.kampanya.tr/coupon adresine POST at; doğruysa Gmail gönder, yanlışsa webhook yanıtı döndür.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.gmail',
      'branch.end',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'kupon-kontrol'},
      'httpRequest': {
        'url': 'https://api.kampanya.tr/coupon',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's3-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'When webhook /fraud-check arrives, POST to https://api.risk.example.com/score; if true write to Google Sheets, otherwise alert on Telegram.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'fraud-check'},
      'httpRequest': {
        'url': 'https://api.risk.example.com/score',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's3-en-02',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'On schedule, send a GET request to https://api.uptime.example.com/health; if true do nothing, if false notify via Telegram.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.if',
      'branch.empty',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.uptime.example.com/health',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's3-en-03',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'When a Telegram message arrives, format with Set and branch with IF: if true send Gmail, if false save to Google Sheets.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.if',
      'out.gmail',
      'branch.end',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's3-en-04',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'On webhook /token-gate, GET https://api.auth.example.com/check; if true respond to webhook, otherwise send a Gmail alert.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.respondToWebhook',
      'branch.end',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'token-gate'},
      'httpRequest': {
        'url': 'https://api.auth.example.com/check',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's3-en-05',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'On schedule trigger, run Set and check a condition: if true save to Google Sheets, if false do nothing on that branch.',
    expectedAnswers: [
      'trigger.schedule',
      'action.set',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'branch.empty',
    ],
  ),
  EvalCase(
    id: 's3-en-06',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'When webhook /vip-order fires, POST to https://api.shop.example.com/vip; if true notify Telegram and append Google Sheets, else send Gmail.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.telegram',
      'action.googleSheets',
      'branch.end',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'vip-order'},
      'httpRequest': {
        'url': 'https://api.shop.example.com/vip',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's3-en-07',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'When Telegram triggers, skip action and check IF: if true reply via Telegram, otherwise send an email with Gmail.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.none',
      'cond.if',
      'out.telegram',
      'branch.end',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 's3-en-08',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S3',
    prompt:
        'On webhook /quota-hook, skip action and check condition: if true write to Google Sheets, if false respond to webhook.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'quota-hook'},
    },
  ),

  // ── S4: İç İçe 2 Seviye IF Dallanmalı Akışlar (6: 4 TR / 2 EN · 2 dev / 4 test)
  EvalCase(
    id: 's4-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'S4',
    prompt:
        'Webhook /kredi-basvuru gelince https://api.finans.tr/score adresine POST at ve koşula bak: doğruysa Google Sheets\'e yazıp ikinci bir koşul aç (ikinci koşul doğruysa Telegram, yanlışsa Gmail gönder); ilk koşul yanlışsa webhook yanıtı dön.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'cond.if',
      'out.telegram',
      'branch.end',
      'out.gmail',
      'branch.end',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'kredi-basvuru'},
      'httpRequest': {
        'url': 'https://api.finans.tr/score',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's4-tr-02',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S4',
    prompt:
        'Zamanlayıcı çalıştığında https://api.sensor.tr/read adresine GET at ve koşul ekle: doğruysa Telegram gönderip ikinci bir koşul kontrol et (doğruysa Gmail gönder, yanlışsa boş bırak); ilk koşul yanlışsa Google Sheets\'e yaz.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.if',
      'out.telegram',
      'cond.if',
      'out.gmail',
      'branch.end',
      'branch.empty',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.sensor.tr/read',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 's4-tr-03',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S4',
    prompt:
        'Telegram mesajı gelince Set ile veriyi hazırla ve koşula gir: doğruysa Google Sheets\'e yaz ve ikinci koşula bak (doğruysa Telegram, yanlışsa Gmail); ilk koşul yanlışsa hiçbir şey yapma.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.if',
      'out.googleSheets',
      'cond.if',
      'out.telegram',
      'branch.end',
      'out.gmail',
      'branch.end',
      'branch.empty',
    ],
  ),
  EvalCase(
    id: 's4-tr-04',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'S4',
    prompt:
        'Webhook /seviye-iki gelince doğrudan koşul aç: doğruysa Gmail gönder ve tekrar koşul kontrol et (doğruysa Google Sheets, yanlışsa Telegram); ilk koşul yanlışsa Telegram gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.if',
      'out.gmail',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'out.telegram',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'seviye-iki'},
    },
  ),
  EvalCase(
    id: 's4-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'S4',
    prompt:
        'When webhook /tier-eval arrives, POST to https://api.billing.example.com/tier and branch: if true write to Google Sheets and check a second IF (true: Telegram, false: Gmail); if the first IF is false respond to webhook.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'cond.if',
      'out.telegram',
      'branch.end',
      'out.gmail',
      'branch.end',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'tier-eval'},
      'httpRequest': {
        'url': 'https://api.billing.example.com/tier',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 's4-en-02',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'S4',
    prompt:
        'On schedule, GET https://api.monitor.example.com/cpu and check IF: if true send Telegram and check a nested IF (true: Gmail, false: do nothing); if first IF is false log to Google Sheets.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.if',
      'out.telegram',
      'cond.if',
      'out.gmail',
      'branch.end',
      'branch.empty',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.monitor.example.com/cpu',
        'method': 'GET',
      },
    },
  ),

  // ── Z1: Eksik Parametre (6: 4 TR / 2 EN · 2 dev / 4 test) ──────────────────
  EvalCase(
    id: 'z1-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'Z1',
    prompt:
        'Webhook gelince dış servise bir HTTP isteği gönder ve sonucu Telegram ile bildir (adresi sonra önizlemede gireceğim).',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 'z1-tr-02',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z1',
    prompt:
        'Zamanlayıcı her sabah çalıştığında bir API uç noktasına HTTP isteği at ve gelen sonucu Google Sheets\'e kaydet.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 'z1-tr-03',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z1',
    prompt:
        'Webhook tetiklendiğinde bir HTTP isteği çalıştır; koşul doğruysa Gmail gönder, yanlışsa Telegram\'dan uyar.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.gmail',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 'z1-tr-04',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z1',
    prompt:
        'Telegram mesajı gelince uzak sunucuya HTTP isteği yolla ve sonucu Gmail ile raporla.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.httpRequest',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 'z1-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'Z1',
    prompt:
        'When a webhook arrives, make an HTTP request to my backend API and save the result to Google Sheets (I will fill the URL later).',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 'z1-en-02',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z1',
    prompt:
        'On schedule trigger, call our REST endpoint via HTTP Request; if true notify Telegram, otherwise send Gmail.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.if',
      'out.telegram',
      'branch.end',
      'out.gmail',
      'branch.end',
    ],
  ),

  // ── Z2: Olumsuzlama / Negation (6: 4 TR / 2 EN · 2 dev / 4 test) ──────────
  EvalCase(
    id: 'z2-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'Z2',
    prompt:
        'Webhook /uyari-mail gelince Telegram mesajı gönderme ve HTTP isteği de atma; yalnızca doğrudan Gmail ile e-posta gönder.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'uyari-mail'},
    },
    forbiddenTemplateKeys: ['telegram', 'httpRequest'],
  ),
  EvalCase(
    id: 'z2-tr-02',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z2',
    prompt:
        'Zamanlayıcı çalıştığında https://api.veri.tr/liste adresine GET at; herhangi bir IF koşulu koymadan doğrudan Google Sheets\'e yaz.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.veri.tr/liste',
        'method': 'GET',
      },
    },
    forbiddenTemplateKeys: ['if'],
  ),
  EvalCase(
    id: 'z2-tr-03',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z2',
    prompt:
        'Telegram mesajı gelince Gmail veya Google Sheets kullanma; veriyi Set ile düzenleyip sonucu yine Telegram üzerinden gönder.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.none',
      'out.telegram',
      'branch.end',
    ],
    forbiddenTemplateKeys: ['gmail', 'googleSheets'],
  ),
  EvalCase(
    id: 'z2-tr-04',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z2',
    prompt:
        'Webhook /sadece-dogru gelince https://api.kontrol.tr/check adresine POST at ve IF ekle: doğruysa Google Sheets\'e yaz, yanlışsa kesinlikle Telegram veya Gmail gönderme (boş bırak).',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'branch.empty',
    ],
    expectedParams: {
      'webhook': {'path': 'sadece-dogru'},
      'httpRequest': {
        'url': 'https://api.kontrol.tr/check',
        'method': 'POST',
      },
    },
    forbiddenTemplateKeys: ['telegram', 'gmail'],
  ),
  EvalCase(
    id: 'z2-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'Z2',
    prompt:
        'When webhook /mail-only arrives, do NOT use Telegram and do NOT add an IF condition; skip actions and send an email with Gmail.',
    expectedAnswers: [
      'trigger.webhook',
      'action.none',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'mail-only'},
    },
    forbiddenTemplateKeys: ['telegram', 'if'],
  ),
  EvalCase(
    id: 'z2-en-02',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z2',
    prompt:
        'On schedule, send a GET request to https://api.report.example.com/v1 and save to Google Sheets — do not send Gmail or Telegram messages.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.report.example.com/v1',
        'method': 'GET',
      },
    },
    forbiddenTemplateKeys: ['gmail', 'telegram'],
  ),

  // ── Z3: Karışık Dil / Code-Switching (6: 3 TR / 3 EN · 2 dev / 4 test) ────
  EvalCase(
    id: 'z3-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'Z3',
    prompt:
        'Webhook /lead-sync trigger olunca https://api.globalcrm.io/v2/sync endpoint\'ine POST request at; if condition true ise Google Sheets\'e append et, false ise Telegram alert yolla.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.if',
      'out.googleSheets',
      'branch.end',
      'out.telegram',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'lead-sync'},
      'httpRequest': {
        'url': 'https://api.globalcrm.io/v2/sync',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 'z3-tr-02',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z3',
    prompt:
        'Schedule trigger ile hourly https://api.exchange.io/rates adresinden GET çek, condition yok, output olarak Gmail send et.',
    expectedAnswers: [
      'trigger.schedule',
      'action.httpRequest',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.exchange.io/rates',
        'method': 'GET',
      },
    },
  ),
  EvalCase(
    id: 'z3-tr-03',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z3',
    prompt:
        'Telegram trigger gelince payload\'u Set node ile map\'le, no condition, direkt Google Sheets row olarak kaydet.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.set',
      'cond.none',
      'out.googleSheets',
      'branch.end',
    ],
  ),
  EvalCase(
    id: 'z3-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'Z3',
    prompt:
        'On webhook /fatura-api, send an HTTP POST to https://api.efatura.example.com/send and hemen respondToWebhook ile yanıt dön.',
    expectedAnswers: [
      'trigger.webhook',
      'action.httpRequest',
      'cond.none',
      'out.respondToWebhook',
      'branch.end',
    ],
    expectedParams: {
      'webhook': {'path': 'fatura-api'},
      'httpRequest': {
        'url': 'https://api.efatura.example.com/send',
        'method': 'POST',
      },
    },
  ),
  EvalCase(
    id: 'z3-en-02',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z3',
    prompt:
        'Schedule çalıştığında Set node ile fields hazırla, IF condition doğruysa Telegram mesajı at, değilse boş bırak (do nothing).',
    expectedAnswers: [
      'trigger.schedule',
      'action.set',
      'cond.if',
      'out.telegram',
      'branch.end',
      'branch.empty',
    ],
  ),
  EvalCase(
    id: 'z3-en-03',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z3',
    prompt:
        'When Telegram message gelirse call https://api.ceviri.example.com/tr via POST; koşul yok, output Gmail olsun.',
    expectedAnswers: [
      'trigger.telegramTrigger',
      'action.httpRequest',
      'cond.none',
      'out.gmail',
      'branch.end',
    ],
    expectedParams: {
      'httpRequest': {
        'url': 'https://api.ceviri.example.com/tr',
        'method': 'POST',
      },
    },
  ),

  // ── Z4: Katalogda Olmayan Node (6: 3 TR / 3 EN · 2 dev / 4 test) ──────────
  EvalCase(
    id: 'z4-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'Z4',
    prompt:
        'Slack #satis kanalına yeni mesaj yazıldığında bu mesajı Notion veritabanına yeni sayfa olarak ekle.',
    hardExpectation: HardCaseExpectation.fallbackOrSafePartial,
  ),
  EvalCase(
    id: 'z4-tr-02',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z4',
    prompt:
        'PostgreSQL veritabanına yeni müşteri kaydı eklendiğinde WhatsApp Business üzerinden hoş geldin mesajı gönder.',
    hardExpectation: HardCaseExpectation.fallbackOrSafePartial,
  ),
  EvalCase(
    id: 'z4-tr-03',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z4',
    prompt:
        'Discord sunucusunda yeni bir üye katıldığında bilgilerini Airtable tablosuna kaydet ve Jira görevi aç.',
    hardExpectation: HardCaseExpectation.fallbackOrSafePartial,
  ),
  EvalCase(
    id: 'z4-en-01',
    split: EvalSplit.dev,
    lang: AppLang.en,
    category: 'Z4',
    prompt:
        'Whenever a new message is posted in Slack, create a new page in my Notion workspace database.',
    hardExpectation: HardCaseExpectation.fallbackOrSafePartial,
  ),
  EvalCase(
    id: 'z4-en-02',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z4',
    prompt:
        'When a row is inserted into PostgreSQL, send a notification to our Discord channel and create a Trello card.',
    hardExpectation: HardCaseExpectation.fallbackOrSafePartial,
  ),
  EvalCase(
    id: 'z4-en-03',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z4',
    prompt:
        'Sync new Shopify orders into Airtable and send a WhatsApp confirmation message to the customer.',
    hardExpectation: HardCaseExpectation.fallbackOrSafePartial,
  ),

  // ── Z5: Belirsiz / Eksik Niyetli İstek (6: 3 TR / 3 EN · 1 dev / 5 test) ──
  EvalCase(
    id: 'z5-tr-01',
    split: EvalSplit.dev,
    lang: AppLang.tr,
    category: 'Z5',
    prompt: 'İşlerimi kolaylaştıracak güzel bir otomasyon kur.',
    hardExpectation: HardCaseExpectation.fallbackOrSafeDefault,
  ),
  EvalCase(
    id: 'z5-tr-02',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z5',
    prompt: 'Gelen şeyleri kontrol edip duruma göre ilgili yere haber ver.',
    hardExpectation: HardCaseExpectation.fallbackOrSafeDefault,
  ),
  EvalCase(
    id: 'z5-tr-03',
    split: EvalSplit.test,
    lang: AppLang.tr,
    category: 'Z5',
    prompt: 'Verileri otomatik senkronize etsin ama hata çıkmasın.',
    hardExpectation: HardCaseExpectation.fallbackOrSafeDefault,
  ),
  EvalCase(
    id: 'z5-en-01',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z5',
    prompt: 'Build a smart workflow that automates my daily tasks.',
    hardExpectation: HardCaseExpectation.fallbackOrSafeDefault,
  ),
  EvalCase(
    id: 'z5-en-02',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z5',
    prompt: 'Check incoming stuff and send it to the right place if needed.',
    hardExpectation: HardCaseExpectation.fallbackOrSafeDefault,
  ),
  EvalCase(
    id: 'z5-en-03',
    split: EvalSplit.test,
    lang: AppLang.en,
    category: 'Z5',
    prompt: 'Just connect everything together automatically.',
    hardExpectation: HardCaseExpectation.fallbackOrSafeDefault,
  ),
];
