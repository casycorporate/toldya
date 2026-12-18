# Profil verisi gizliliği

Amaç: başka kullanıcıların göremeyeceği kişisel verilerin (e-posta, telefon, doğum tarihi,
bildirim cihaz kaydı) ve kimin neyi şikâyet ettiği / favorilediği bilgisinin herkese açık
düğümlerden çıkarılması.

## Sorun (önceki durum)

| Veri | Nerede | Kim okuyabiliyordu |
|---|---|---|
| E-posta, telefon (`contact`), doğum tarihi (`dob`) | `profile/{uid}` | Giriş yapmış herkes. Uygulama arama ve kullanıcı adı kontrolü için `profile` düğümünün **tamamını** indiriyor; yani her kullanıcı tüm kullanıcıların e-postasını alıyordu. |
| FCM kaydı (`fcmToken`, `fcmFid`) | `profile/{uid}` | Giriş yapmış herkes (başkası adına bildirim hedeflemek için kullanılabilir). |
| Şikâyet edenler (`reportList`, `reportReasons`) | `toldya/{id}` | Herkes okuyabiliyor; herkes dizinin tamamını yazıp başkalarının şikâyetini silebiliyordu. |
| Favorileyenler (`favList`) | `toldya/{id}` | Herkes okuyabiliyor; herkes başkalarının favorisini silebiliyordu. |
| Analytics olayları | `email_verification_*` | E-posta adresi olay parametresi olarak Firebase Analytics'e gidiyordu. |

## Yeni yapı

| Düğüm | Okuma | Yazma |
|---|---|---|
| `profilePrivate/{uid}` → `email`, `contact`, `dob`, `fcmFid`, `fcmToken` | yalnızca sahibi | yalnızca sahibi (tanımsız alan yok) |
| `userFavorites/{uid}/{toldyaId}: true` | yalnızca sahibi | yalnızca sahibi |
| `toldyaReports/{toldyaId}/{uid}` → `{reason, createdAt}` | tamamı: yönetici; kendi kaydı: şikâyet eden | yalnızca kendi adına, var olan tahmine; geri alabilir |

Cloud Functions Admin SDK kullandığı için bildirimler `profilePrivate`'tan okunur
(taşınmamış kayıtlar için `profile`'a geri düşer). `deleteAccount` yeni düğümleri de siler.

Bilinçli olarak herkese açık kalanlar: ad, kullanıcı adı, fotoğraf, biyografi, konum, web
sitesi, puan/XP/lig, engel listesi (`blackList`, profil sayfası "bu kullanıcı seni engelledi"
kontrolü için okuyor) ve `mutedPostIds`. `profile` düğümünün tamamının indirilmesi (arama,
kullanıcı adı kontrolü) ayrı bir iş: sunucu tarafı arama gerektirir.

## Eski sürüm (mağazadaki 1.0.0) uyumluluğu

1.0.0 kişisel alanları hâlâ `profile/{uid}`'e, şikâyetleri ve favorileri tahminin içindeki
dizilere yazar. Bu yazmalar kurallarla reddedilirse eski uygulamada profil kaydı ve favoriler
bozulur. Bu yüzden iki aşama var:

**1. aşama (bu PR, `LEGACY_CLIENTS = true`)**: kurallar eski yazmalara izin verir, ama
sunucu tetikleyicileri bunları anında taşır:

| Tetikleyici | Ne yapar |
|---|---|
| `onLegacyProfileEmail`, `...Contact`, `...Dob`, `...FcmFid`, `...FcmToken` | `profile/{uid}/<alan>` yazılınca değeri `profilePrivate`'a taşır, herkese açık kopyayı siler |
| `onLegacyReportReason`, `onLegacyReportList` | Eski şikâyeti `toldyaReports`'a taşır, diziyi siler. Yalnızca yazan kullanıcının kendi kaydı alınır (başkası adına eklenenler yok sayılır). |

Eski sürümde bilinen etkiler: veri herkese açık düğümde birkaç saniye görünür (tetikleyici
çalışana kadar). Profil düzenleme ekranında doğum tarihi boş görünür. Bildirimler çalışmaya
devam eder (token `profilePrivate`'a taşınır, sunucu oradan okur). Favori dizisi eski
sürümün "Favoriler" sekmesi için yerinde bırakılır, yani 1. aşamada favorileyenler hâlâ
görünür ve dizi hâlâ herkesçe yazılabilir.

**2. aşama (eski sürüm zorunlu güncellemeye alındıktan sonra)**: `LEGACY_CLIENTS = false`.
`profile` altındaki kişisel alanlar yalnızca silinebilir; `favList`, `reportList`,
`reportReasons` yalnızca yöneticiye açık. Kuralların iki hâli de `rules-tests`'te test
ediliyor (`privacy.rules.test.mjs`).

## Yayın sırası (Sinan)

Sıra önemli: yeni uygulama `profilePrivate`, `userFavorites`, `toldyaReports`'a yazar; bu
düğümlerin kuralları yayında değilse yazmalar reddedilir (varsayılan kural `false`). Eski
sürüm ise fonksiyonlar yayında olmadan bildirim almaya devam eder, ama veriler taşınmaz.

### 1. aşama

1. **Fonksiyonlar**: `firebase deploy --only functions`. Yeni fonksiyonlar:
   `onLegacyProfileEmail`, `onLegacyProfileContact`, `onLegacyProfileDob`,
   `onLegacyProfileFcmFid`, `onLegacyProfileFcmToken`, `onLegacyReportReason`,
   `onLegacyReportList`. Değişenler: bildirim tetikleyicileri (FCM hedefi), `deleteAccount`.
2. **Migrasyon** (mevcut veriler):
   ```bash
   cd functions
   gcloud auth application-default login   # veya GOOGLE_APPLICATION_CREDENTIALS
   node migrate_privacy.js                 # kuru çalıştırma: sayıları gösterir
   node migrate_privacy.js --apply
   ```
   Tekrar çalıştırmak güvenli. Önce Console'dan RTDB yedeği (JSON dışa aktarma) alın.
3. **Kurallar**: `firebase deploy --only database`, 1.1.0 mağazaya çıkarken (K8 kuralları da
   bu dosyada ve onlar da yeni sürümle birlikte yayınlanmalı). Önce Console'daki mevcut
   kurallarla karşılaştırın (`rules-tests/README.md` → *Yayına almadan önce*). Bu dosyadaki
   gizlilik kuralları 1.0.0'ı bozmaz.
4. **Uygulama**: 1.1.0'ı mağazalara gönderin. Kurallar yayında olmadan 1.1.0 favori,
   şikâyet ve kişisel alan yazamaz; bu yüzden 3. adım uygulama yayınından önce bitmeli.

Kontrol: Console'da rastgele bir `profile/{uid}` altında `email`/`fcmToken` kalmamalı;
`profilePrivate/{uid}` dolu olmalı. Bir test hesabıyla tahmine katılım bildirimi gelmeli.

### 2. aşama (1.1.0 yaygınlaştıktan sonra)

1. Remote Config `appVersion` (minimum sürüm) değerini 1.1.0'a çekin (App Check planındaki
   adımla birleştirilebilir, `docs/APP_CHECK.md`).
2. `rules-tests/scripts/build-rules.js` → `LEGACY_CLIENTS = false`;
   `rules-tests/test/privacy.rules.test.mjs`'deki ilk testi buna göre güncelleyin;
   `npm run build:rules && npm test`; PR.
3. `node migrate_privacy.js --apply --favorites` (favori dizilerini `userFavorites`'e taşır
   ve diziyi siler; 1. aşamadan sonra eski sürümün yazdığı her şeyi de toplar).
4. `firebase deploy --only database`.
5. İsteğe bağlı: `onLegacy*` fonksiyonlarını kaldırın (`index.js`'den çıkarıp deploy;
   firebase silmeyi onaylatır).

### Geri dönüş

- Kurallar: Console → Realtime Database → Kurallar geçmişinden önceki sürüm.
- Fonksiyonlar: önceki commit'ten yeniden deploy. Taşınan veriler `profilePrivate` /
  `toldyaReports` / `userFavorites`'te kalır; eski uygulama bunları okumaz ama veri kaybı
  olmaz.
