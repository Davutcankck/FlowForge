import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/fake_llm_client.dart';
import 'package:flowforge/core/ai/flow_planner.dart';
import 'package:flowforge/core/ai/param_extractor.dart';
import 'package:flowforge/core/catalog/node_catalog.dart';
import 'package:flowforge/core/export/validator.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'package:flowforge/services/model_descriptor.dart';

void main() {
  group('NodeTemplate.paramKeys & Resmi SHA-256 Kaynak Eşleşmesi (Faz 9 d & Not 1)',
      () {
    test(
        'izinli parametre anahtarları NodeTemplate.paramKeys verisinden okunur ve resmi lfs.oid eşleşir',
        () {
      const extractor = ParamExtractor();

      expect(
        NodeCatalog.byKey('httpRequest')!.paramKeys,
        ['url', 'method'],
      );
      expect(
        NodeCatalog.byKey('webhook')!.paramKeys,
        ['path'],
      );
      expect(NodeCatalog.byKey('telegram')!.paramKeys, isEmpty);

      expect(extractor.allowedKeysForTemplate('httpRequest'), ['url', 'method']);
      expect(extractor.allowedKeysForTemplate('webhook'), ['path']);
      expect(extractor.allowedKeysForTemplate('telegram'), isEmpty);
      expect(extractor.allowedKeysForTemplate('unknown_node'), isEmpty);

      // Not 1: defaultLocalModelDescriptor.sha256 resmi Hugging Face Git LFS lfs.oid ile birebir aynıdır
      const officialHuggingFaceLfsOid =
          'e608953f169aeb1bd7b9155fec2559825e08453fc209b84eda3a781ed0452fd2';
      expect(defaultLocalModelDescriptor.sha256, officialHuggingFaceLfsOid);
    });
  });

  group('ParamExtractor — Grounding, İzinli Anahtar ve URL Güvenliği (Faz 9 b, c, d, g)',
      () {
    const extractor = ParamExtractor();

    test(
        'metinde geçen http/https url, path ve method değerlerini çıkarır; izinsiz anahtarları eler',
        () {
      const request =
          'Webhook /siparis-al yoluna gelince HTTPS://API.ORNEK.COM/v1/siparis adresine veri gönder.';

      final httpParams = extractor.extractFromRaw(
        rawResponse: '''
```json
{
  "url": "https://api.ornek.com/v1/siparis",
  "method": "post",
  "headers": {"Authorization": "Bearer secret"},
  "body": "evil",
  "apiKey": "12345",
  "path": "siparis-al"
}
```
''',
        templateKey: 'httpRequest',
        userRequest: request,
      );

      expect(httpParams, {
        'url': 'https://api.ornek.com/v1/siparis',
        'method': 'POST',
      });
      expect(httpParams.containsKey('headers'), isFalse);
      expect(httpParams.containsKey('body'), isFalse);
      expect(httpParams.containsKey('apiKey'), isFalse);
      expect(httpParams.containsKey('path'), isFalse);

      final webhookParams = extractor.extractFromRaw(
        rawResponse:
            'Sonuç: {"path": "/siparis-al", "url": "https://api.ornek.com/v1/siparis", "responseMode": "lastNode"}',
        templateKey: 'webhook',
        userRequest: request,
      );

      expect(webhookParams, {'path': 'siparis-al'});
      expect(webhookParams.containsKey('url'), isFalse);
      expect(webhookParams.containsKey('responseMode'), isFalse);
    });

    test(
        'grounding: kullanıcı isteğinde birebir geçmeyen uydurma url ve path atılır, method korunur',
        () {
      const request = 'Webhook gelince bir HTTP isteği ile veri gönder ve Telegram ile bildir.';

      final hallucinatedHttp = extractor.extractFromRaw(
        rawResponse:
            '{"url": "https://api.uydurma-adres.com/orders", "method": "POST"}',
        templateKey: 'httpRequest',
        userRequest: request,
      );

      // Uydurma URL atılmalı, method grounding'den muaf olduğu için kalmalı
      expect(hallucinatedHttp, {'method': 'POST'});
      expect(hallucinatedHttp.containsKey('url'), isFalse);

      final hallucinatedWebhook = extractor.extractFromRaw(
        rawResponse: '{"path": "uydurma-gizli-hook"}',
        templateKey: 'webhook',
        userRequest: request,
      );
      expect(hallucinatedWebhook, isEmpty);
    });

    test(
        'güvensiz şemaları (javascript, file, ftp), user:pass@ bilgili ve 2048+ uzunluktaki URL adreslerini reddeder',
        () {
      // Kullanıcı metninde birebir geçse bile güvenlik kuralı reddetmeli!
      const jsReq = 'İstek: javascript:alert(1)';
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "javascript:alert(1)"}',
          templateKey: 'httpRequest',
          userRequest: jsReq,
        ),
        isEmpty,
      );

      const fileReq = 'İstek: file:///etc/passwd ve ftp://files.example.com/a.txt';
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "file:///etc/passwd"}',
          templateKey: 'httpRequest',
          userRequest: fileReq,
        ),
        isEmpty,
      );
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "ftp://files.example.com/a.txt"}',
          templateKey: 'httpRequest',
          userRequest: fileReq,
        ),
        isEmpty,
      );

      // user:pass@ (userinfo) reddi
      const credUrl = 'https://admin:sifre123@api.ornek.com/v1/hook';
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "$credUrl"}',
          templateKey: 'httpRequest',
          userRequest: 'Şu adrese gönder: $credUrl',
        ),
        isEmpty,
      );

      const userOnlyUrl = 'http://kullanici@api.ornek.com/v1';
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "$userOnlyUrl"}',
          templateKey: 'httpRequest',
          userRequest: 'Şu adrese gönder: $userOnlyUrl',
        ),
        isEmpty,
      );

      // 2048 karakter sınırı: 2049 karakter reddedilir, <=2048 kabul edilir
      final prefix = 'https://api.ornek.com/';
      final overLimitUrl = prefix + ('a' * (2049 - prefix.length));
      expect(overLimitUrl.length, 2049);
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "$overLimitUrl"}',
          templateKey: 'httpRequest',
          userRequest: 'Uzun adres: $overLimitUrl',
        ),
        isEmpty,
      );

      final exactLimitUrl = prefix + ('b' * (2048 - prefix.length));
      expect(exactLimitUrl.length, 2048);
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": "$exactLimitUrl"}',
          templateKey: 'httpRequest',
          userRequest: 'Sınırda adres: $exactLimitUrl',
        ),
        {'url': exactLimitUrl},
      );
    });

    test(
        'bozuk JSON, yanlış veri tipleri ve LlmClient istisnalarında çökmez, boş sözlük döner',
        () async {
      const request = 'https://api.ornek.com adresine istek at';

      expect(
        extractor.extractFromRaw(
          rawResponse: 'Hiç JSON yok burada!',
          templateKey: 'httpRequest',
          userRequest: request,
        ),
        isEmpty,
      );
      expect(
        extractor.extractFromRaw(
          rawResponse: '["dizi", "nesne değil"]',
          templateKey: 'httpRequest',
          userRequest: request,
        ),
        isEmpty,
      );
      expect(
        extractor.extractFromRaw(
          rawResponse: '{"url": 12345, "method": true}',
          templateKey: 'httpRequest',
          userRequest: request,
        ),
        isEmpty,
      );

      final throwingClient = FakeLlmClient(
        onComplete: (_, _) async => throw Exception('Çıkarım hatası'),
      );
      final res = await extractor.extractForTemplate(
        client: throwingClient,
        templateKey: 'httpRequest',
        userRequest: request,
      );
      expect(res.calledLlm, isTrue);
      expect(res.params, isEmpty);

      // paramKeys boş olan şablonda LLM hiç çağrılmaz
      final recordingClient = FakeLlmClient(responses: const []);
      final noCall = await extractor.extractForTemplate(
        client: recordingClient,
        templateKey: 'telegram',
        userRequest: request,
      );
      expect(noCall.calledLlm, isFalse);
      expect(noCall.params, isEmpty);
      expect(recordingClient.recordedPrompts, isEmpty);
    });

    test(
        'FlowPlanner extractParameters: true ile düğüm parametrelerini FlowEngine.updateParams üzerinden yazar ve V-04 uyarısını kaldırır',
        () async {
      const request =
          'Webhook /gelen-siparis tetiklenince https://api.magaza.com/orders adresine POST gönder ve Telegram ile bildir.';

      // 5 seçim adımı + 1 webhook param + 1 httpRequest param = 7 çağrı
      final client = FakeLlmClient(
        responses: const [
          '0', // trigger.webhook
          '0', // action.httpRequest
          '0', // cond.none
          '1', // out.telegram
          '0', // branch.end
          '{"path": "/gelen-siparis"}',
          '{"url": "https://api.magaza.com/orders", "method": "POST"}',
        ],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(
        engine: engine,
        client: client,
        extractParameters: true,
      );

      final result = await planner.planStepByStep(request);
      expect(result.status, PlannerStatus.completed);
      expect(result.repairCount, 0);

      final model = result.state.effectiveModel;
      final webhookNode =
          model.nodes.firstWhere((n) => n.templateKey == 'webhook');
      final httpNode =
          model.nodes.firstWhere((n) => n.templateKey == 'httpRequest');

      expect(webhookNode.parameters['path'], 'gelen-siparis');
      expect(httpNode.parameters['url'], 'https://api.magaza.com/orders');
      expect(httpNode.parameters['method'], 'POST');

      final issues = const Validator().validate(model);
      expect(issues.where((i) => i.code == 'V-04'), isEmpty);
    });
  });
}
