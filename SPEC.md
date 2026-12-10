# SPEC.md – Final Projesi Spesifikasyonu

**BLP211 Mobil Programlama · Final Projesi**

| Alan | Bilgi |
| :--- | :--- |
| **Ad Soyad** | Davut Can Koçak |
| **Öğrenci No** | — |
| **Uygulamanın adı** | FlowForge |
| **Sürüm** | 1.0 |
| **Tarih** | 10.12.2026 |

---

## 1. Uygulamanın özeti

FlowForge, telefonda birkaç basit soruyu cevaplayarak n8n otomasyon akışları ve akış şemaları tasarlamayı sağlayan çevrimdışı bir mobil uygulamadır. Otomasyon kurmak isteyen geliştiriciler, öğrenciler ve teknik işlerle uğraşan kullanıcılar için tasarlanmıştır. Küçük telefon ekranında kutuları sürükleyip bağlamakla uğraşmadan, akıldaki bir otomasyon fikrini hızlıca çalışan bir taslağa dönüştürmeyi sağlar. Hazırlanan akışı hem doğrudan n8n programına yüklenebilen JSON dosyası hem de sunum ve belgelendirmede kullanılabilen draw.io diyagramı olarak dışa aktarır.

## 2. Kapsam

### 2.1 Zorunlu özellikler

1. Kullanıcı adım adım sorulan sorulara yanıt vererek (tetikleyici, işlem, koşul dallanması ve çıktı seçimleriyle) otomasyon akışı oluşturur ve istediği adımda son seçimini geri alabilir.
2. Oluşturulan akış önizleme ekranında kutular ve yön oklarıyla otomatik dizilmiş bir şema olarak gösterilir; kullanıcı herhangi bir kutuya dokunup o adımın ayarlarını düzenleyebilir.
3. Uygulama dışa aktarmadan önce akışı denetler, ardından n8n JSON ve draw.io dosyalarını üretip paylaşır veya JSON çıktısını panoya kopyalar.
4. Tasarlanan akışlar cihaza kaydedilir, ana ekranda listelenir, yeniden açılabilir, yeniden adlandırılabilir veya silinebilir ve uygulama kapatılıp açıldığında kaybolmaz.
5. Kullanıcı ayarlar ekranından uygulama dilini (Türkçe / İngilizce) ve görünüm temasını (Sistem / Açık / Koyu) değiştirebilir.

### 2.2 Vakit kalırsa

- Seçeneklere tek tek dokunmak yerine isteği düz cümleyle yazıp cihaz üzerinde çalışan küçük bir dil modeliyle otomatik akış taslağı oluşturma
- Hazırlanan akışı dosya taşımaya gerek kalmadan kullanıcının kendi n8n sunucusuna adres ve anahtar girerek doğrudan gönderme

### 2.3 Kapsam dışı

- Kullanıcı girişi, üyelik hesabı ve bulut senkronizasyonu yok.
- Kutuları parmakla sürükleyip bırakarak serbest çizim yapma editörü yok; yerleşim otomatik hesaplanır.
- Hazır şablon mağazası veya diğer kullanıcıların akışlarını indirme alanı yok.
- Akışı telefon içinde gerçekten çalıştırma veya Gmail, Telegram gibi dış servislere bağlanıp hesap doğrulama yok.

## 3. Ekranlar ve akış

| Ekran | Üzerinde ne var? | Buradan nereye gidilir? |
| :--- | :--- | :--- |
| Kayıtlı akışlar (Ana ekran) | Kayıtlı akış satırları (ad, düğüm sayısı, yeniden adlandır ve sil menüsü), "Yeni Workflow Başlat" düğmesi, sağ üstte ayarlar simgesi | Soru ekranı, seçilen kayıtla Canlı önizleme, Ayarlar |
| Soru ekranı | Adım numarası, soru metni, seçenek kartları, "Geri al" düğmesi, eklenen adım sayısını gösteren "Önizleme" düğmesi | Kurulan akış verisiyle Canlı önizleme veya Dışa aktarma ve kayıt; geri okuyla Ana ekran |
| Canlı önizleme | Akış şeması (kutular ve bağlantı okları), yakınlaştırma/uzaklaştırma ve "Ekrana sığdır" düğmeleri, başlık düzenleme, kutuya dokununca açılan ayar penceresi, "Özet" düğmesi | Güncel akış verisiyle Dışa aktarma ve kayıt; geri okuyla önceki ekran |
| Dışa aktarma ve kayıt | Doğrulama durumu bilgisi, varsa uyarı ve hata listesi, "Kaydet", "n8n JSON Paylaş", "draw.io Paylaş" ve "Panoya Kopyala" düğmeleri | Kaydedip geri dönünce Ana ekran veya Canlı önizleme |
| Ayarlar | Dil seçimi (Türkçe, İngilizce) ve tema seçimi (Sistem, Açık, Koyu) | Geri okuyla Ana ekran |

Akış: Ana ekran → Soru ekranı → Canlı önizleme → Dışa aktarma ve kayıt → Ana ekran; Ana ekran → Canlı önizleme (kayıtlı akış); Ana ekran → Ayarlar → Ana ekran

## 4. Kullanıcı senaryoları

1. Kullanıcı uygulamayı ilk kez açar; sonuçta kayıt listesi boş gelir ve ekranda "Henüz kayıtlı akış yok" yazısı ile "Yeni Workflow Başlat" düğmesi görünür.
2. Kullanıcı "Yeni Workflow Başlat"a dokunup sırasıyla tetikleyici, işlem, koşul (DOĞRU ve YANLIŞ dalları) ve sonuç adımlarını seçer; sonuçta seçilen adımlardan oluşan dallanmalı akış hazırlanır.
3. Kullanıcı soru ekranında yanlış bir seçeneğe dokunduktan sonra "Geri al" düğmesine basar; sonuçta son eklenen adım kaldırılır ve bir önceki soruya dönülür.
4. Kullanıcı önizleme ekranında "Webhook" kutusuna dokunup açılan pencerede yol bilgisini yazar ve "Değişiklikleri Kaydet"e basar; sonuçta girilen değer o adıma kaydedilir.
5. Kullanıcı zorunlu adres bilgisini boş bırakıp dışa aktarma ekranında "Panoya Kopyala"ya dokunur; sonuçta eksik bilgi uyarısı gösterilir ve "Yine de aktar" onaylandığında n8n JSON metni panoya kopyalanır.
6. Kullanıcı dışa aktarma ekranında "Kaydet" düğmesine dokunup uygulamayı tamamen kapatır ve yeniden açar; sonuçta kaydettiği akış ana ekrandaki listede adım sayısıyla birlikte aynen durur.
7. Kullanıcı ayarlar ekranından dili İngilizce ve temayı Koyu yapar; sonuçta tüm arayüz metinleri İngilizceye döner, koyu tema uygulanır ve uygulama yeniden açıldığında bu tercihler korunur.

## 5. Veri

| Bilgi | Alanları |
| :--- | :--- |
| Otomasyon akışı | kimlik numarası, akış adı, adımlar listesi, bağlantılar listesi, son güncellenme tarihi |
| Akış adımı | kimlik numarası, adım türü, görünen ad, adım ayarları (bağlantı adresi, istek yöntemi, yol vb.) |
| Bağlantı | başlangıç adımı, hedef adımı, çıkış dalı sırası (normal çıkış veya koşulun doğru/yanlış dalı) |
| Uygulama ayarları | seçili dil (Türkçe / İngilizce), seçili tema (Sistem / Açık / Koyu) |

Veri nerede durur? Cihazda kalıcı; çünkü kullanıcının hazırladığı otomasyon taslaklarına ve dil/tema tercihlerine daha sonra internet olmadan da ulaşıp yeniden düzenleyebilmesi gerekir.

## 6. Kısıtlar ve kurallar

- Flutter ile yazılacak; Android emülatör ve gerçek telefonda çalışacak.
- Kullanılacak ek paketler: flutter_riverpod (ekranlar arası durum yönetimi için), hive ve hive_flutter (akışları ve ayarları cihazda kalıcı tutmak için), path_provider (paylaşılacak geçici dosyaların klasör yolunu bulmak için), share_plus (üretilen JSON ve draw.io dosyalarını paylaşmak için), uuid (her akışa ve adıma tekil kimlik üretmek için), xml (standartlara uygun draw.io dosyası oluşturmak için).
- Bu belgede yazmayan özellik eklenmeyecek.
- Değişken ve sınıf adları İngilizce olacak.
- Çekirdek özelliklerin tamamı internet bağlantısı gerektirmeden ve hiçbir ücretli servis kullanılmadan çalışacak.
- Aynı türden birden fazla adım eklendiğinde dışa aktarma sırasında kutu adları çakışmasın diye otomatik numaralandırılacak (örneğin ikinci adımın "HTTP Request1" adını alması).

## 7. Kabul ölçütleri

| No | Özellik | Adım | Beklenen sonuç |
| :--- | :--- | :--- | :--- |
| K1 | Akış kurma ve geri alma | Ana ekranda "Yeni Workflow Başlat"a dokun; sırayla "Webhook (HTTP İsteği)", "HTTP İsteği Gönder", "Koşul ekle (IF / Else)" seçeneklerine dokun; ardından üstteki "Geri al"a bas | Önizleme düğmesindeki sayı önce 3 olur, "Geri al" sonrası 2'ye düşer ve ekranda yeniden "Bir koşul kontrolü eklensin mi?" sorusu görünür |
| K2 | Önizleme ve adım ayarı düzenleme | Soruları tamamlayıp "Canlı Önizlemeyi Aç"a dokun; şemadaki "Webhook" kutusuna dokun; "path" alanına "siparis-geldi" yazıp "Değişiklikleri Kaydet"e dokun | Şemada kutular ve oklar ekrana sığmış şekilde görünür; pencere kapandıktan sonra "Webhook" kutusuna tekrar dokunulduğunda "siparis-geldi" değeri yazılı durur |
| K3 | Doğrulama ve panoya kopyalama | Önizlemenin sağ üstündeki "Özet" düğmesine dokun; "Panoya Kopyala"ya bas; uyarı penceresi açılırsa "Yine de aktar"a dokun ve panodaki metni bir metin alanına yapıştır | Altta "n8n JSON panoya kopyalandı." bildirimi görünür; yapıştırılan metin "nodes" ve "connections" alanlarına sahip geçerli JSON biçimindedir ve içinde "siparis-geldi" yer alır |
| K4 | Kaydetme ve kalıcılık | Dışa aktarma ekranında "Kaydet"e dokun; uygulamayı tamamen kapatıp yeniden aç | Ana ekranda kaydedilen akışın adı ve düğüm sayısı görünür; satıra dokunulduğunda aynı şema önizleme ekranında açılır |
| K5 | Kayıt silme | Ana ekrandaki kayıt satırının sağındaki menü simgesine dokun, "Sil"i seç ve onay penceresinde tekrar "Sil"e dokun | Kayıt listeden silinir; listede başka kayıt kalmadıysa "Henüz kayıtlı akış yok" mesajı görünür |
| K6 | Dil ve tema seçimi | Ana ekranın sağ üstündeki ayarlar simgesine dokun; dili "İngilizce", temayı "Koyu" olarak seçip geri dön | Uygulama koyu renklere geçer ve ana ekrandaki alt düğmede "Start New Workflow" yazar |

## 8. Açık sorular ve varsayımlar

- Kayıtlı bir akış ana ekrandan açıldığında soru adımlarına kaldığı yerden devam etmek yerine doğrudan önizleme ekranının açılacağını, değişikliklerin kutulara dokunarak yapılacağını varsaydım.
- Koşul (IF) dallarının ileride tekrar tek bir kutuda birleşmediğini ve her dalın kendi çıktısında sonlandığını varsaydım; şemanın okunabilir kalması için iç içe koşul derinliğini en fazla 3 seviyeyle sınırlandırdım.
- Bağlantı adresi gibi zorunlu alanlar boş bırakıldığında dışa aktarmayı tamamen engellemek yerine uyarı gösterip onay istemenin daha doğru olacağını varsaydım; çünkü kullanıcı bu bilgileri n8n içine aktardıktan sonra bilgisayarda doldurmak isteyebilir.

## 9. Değişiklik günlüğü

| Sürüm | Tarih | Ne değişti? | Neden? |
| :--- | :--- | :--- | :--- |
| 1.0 | 10.12.2026 | İlk sürüm | - |
