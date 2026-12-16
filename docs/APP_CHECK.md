# App Check zorunluluğu (K5): geçiş planı

Amaç: Realtime Database, Storage ve Cloud Functions callable'larına yalnızca mağazadan
indirilmiş gerçek Toldya uygulamasının erişmesi. Bot/script ile puan kasma, sahte stake ve
veri kazıma bu sayede zorlaşır.

## Mevcut durum (bu PR sonrası)

| Parça | Durum |
|---|---|
| İstemci etkinleştirme | `lib/services/app_check_service.dart`. Release: Android **Play Integrity**, iOS **App Attest**. Debug/profile: debug provider. |
| `httpsCallable`, RTDB, Storage | SDK token'ı kendisi ekler (App Check etkinse). Ek kod gerekmez. |
| `submitStake` (ham HTTP) | 1.1.0'da `X-Firebase-AppCheck` başlığını `AppCheckService.token()` ile ekler. **Mağazadaki 1.0.0+8 eklemez.** |
| iOS release entitlement | `appattest-environment` artık `production` (önceden `development` idi). |
| Callable zorunluluğu | `functions/.env` → `APP_CHECK_ENFORCE` (ayrıntı aşağıda). Varsayılan kapalı. |
| Eski sürümü kapatma | Mevcut Remote Config `appVersion` (minimum sürüm) kapısı. 1.0.0+8'de de var. |
| Güncelleme ekranı | 1.1.0'da iOS'ta App Store'a gider (Remote Config `iosStoreUrl`). 1.0.0'da her platformda Play Store'a gidiyordu. |

### Mağazadaki 1.0.0+8 neyi yapabiliyor?

`git show 73e7e11` ile kontrol edildi:

- App Check'i Play Integrity / App Attest ile **etkinleştiriyor**. Yani RTDB, Storage ve
  `httpsCallable` ile çağrılan callable'lar (claimDailyBonus, deleteAccount, admin
  callable'ları) zaten token taşıyor.
- `submitStake`'i ham HTTP ile **token'sız** çağırıyor. Tek engel bu.
- Remote Config `appVersion` minimum sürüm kapısı var; güncelleme ekranının butonu iOS'ta da
  Play Store'a gidiyor (iOS kullanıcıları App Store'dan elle güncellemeli).

## `APP_CHECK_ENFORCE` değerleri

`functions/.env` içinde, deploy sırasında okunur (değiştirince fonksiyonları yeniden deploy edin):

| Değer | Etki |
|---|---|
| (yok / boş) | Hiçbir callable zorunlu değil |
| `true,-submitStake` | `submitStake` hariç hepsi zorunlu (**Aşama 1**) |
| `true` | Hepsi zorunlu (**Aşama 4**) |
| `claimDailyBonus,disputeToldya` | Yalnızca listedekiler zorunlu |

Her callable çağrısı `appcheck { fn: ..., verified: ..., enforced: ... }` satırını loglar.

## Aşamalar

### Aşama 0: Console hazırlığı (Sinan)

1. **Firebase Console → App Check → Apps**
   - Android `com.casycorporate.toldya` → **Play Integrity** → kaydet. Gerekli SHA-256:
     Play Console → Uygulama bütünlüğü → *Uygulama imzalama anahtarı sertifikası* SHA-256
     (upload key değil, Google'ın imza anahtarı). Aynı SHA-256 Project settings → Android
     app'te de olmalı. Play Console'da Play Integrity API'nin Cloud projesine bağlı olduğunu
     kontrol edin (Play Console → Uygulama bütünlüğü → Play Integrity API → *Bağla*).
   - iOS `com.casycorporate.toldya` → **App Attest** → kaydet (Team ID `492M88NAB3`).
     Apple Developer'da App ID için *App Attest* capability açık olmalı; provisioning profile'ı
     ("Toldya App Store") yeniden oluşturup Xcode'da seçin.
2. **Debug token'lar**: geliştirici cihazlarında debug derleme loglarındaki
   `Enter this debug secret into the allow list...` değerini *Manage debug tokens*'a ekleyin.
   Yoksa zorunluluk açıldığında debug derlemeler de reddedilir.
3. **Remote Config**: string parametre `iosStoreUrl` ekleyin
   (örn. `https://apps.apple.com/app/id<APP_STORE_ID>`). Boşsa App Store araması açılır.
4. **Metrikleri okuyun**: App Check → APIs → Realtime Database ve Cloud Storage. Burada
   *Verified / Unverified (outdated client / unknown origin / invalid)* oranları görünür.
   **Enforce'a basmayın**, sadece izleyin.
5. Cloud Logging'de callable sonuçları:
   ```
   resource.type="cloud_function"
   textPayload:"appcheck"
   ```
   Doğrulanmamışlar: `textPayload:"verified: false"`. `fn:` değerine göre gruplayın.

### Aşama 1: submitStake hariç callable'ları zorunlu yap

Koşul: Aşama 0'daki loglarda `submitStake` dışındaki callable'larda `verified: false` yok
denecek kadar az (ör. < %2) ve bunlar debug derlemelerden geliyor.

```bash
cd functions
echo 'APP_CHECK_ENFORCE=true,-submitStake' >> .env   # varsa satırı düzenleyin
firebase deploy --only functions
```

Aynı aşamada RTDB/Storage metrikleri iyi görünüyorsa (eski sürüm de token taşıdığı için büyük
ihtimalle öyle) Aşama 4'teki RTDB/Storage adımları da yapılabilir. Emin değilseniz bekleyin.

### Aşama 2: 1.1.0 (+9) yayını

- `pubspec.yaml` artık `1.1.0+9`. Play'e yüklemeden önce Play Console'da kullanılan en büyük
  versionCode'u kontrol edin; 9 kullanıldıysa yükseltin.
- Yayın sonrası `appcheck` loglarında `fn: 'submitStake', verified: true` oranı yükselmeli.
- Cihaz testi: release derlemede bir tahmine katılın, logda `verified: true` görün.

### Aşama 3: Eski sürümü kapat

Koşul: Aktif kullanıcıların büyük kısmı 1.1.0'da (Firebase Analytics → *App version* veya
`submitStake` loglarında `verified: false` oranı düşük).

- Remote Config `appVersion` = `1.1.0` → Publish.
- 1.0.0 kullanıcıları açılışta güncelleme ekranını görür. iOS'ta bu eski ekranın butonu
  Play Store'a gider; iOS kullanıcılarına push/duyuru ile "App Store'dan güncelleyin" demek iyi
  olur.
- Not: Remote Config istemcide 12 saat önbelleklenir; etkisi en geç ~12 saatte görülür.

### Aşama 4: Tam zorunluluk

```bash
cd functions
# .env: APP_CHECK_ENFORCE=true
firebase deploy --only functions
```

Firebase Console → App Check → APIs:
- **Realtime Database** → Enforce
- **Cloud Storage** → Enforce

Enforce etkisi ~15 dakika içinde yayılır.

## Geri alma

- Callable: `.env`'de `APP_CHECK_ENFORCE`'u boşaltıp `firebase deploy --only functions`.
- RTDB/Storage: Console → App Check → APIs → ilgili servis → **Unenforce** (anında).

## Kapsam dışı / notlar

- Zamanlanmış iş uç noktaları (`runLeagueAssignment` vb.) App Check değil, gizli başlık ile
  korunuyor (`functions/jobs.js`).
- Web sayfaları (`web/auth/action`, `web/open`) RTDB/Storage kullanmıyor, sadece Auth;
  etkilenmez. Firebase Auth için App Check zorunluluğu (Identity Platform) şimdilik yok.
- Admin SDK (Cloud Functions içinden) App Check'ten etkilenmez.
- App Attest simülatörde çalışmaz; simülatör/debug için debug provider kullanılır.
- Play Integrity, Play dışından kurulan (sideload) APK'larda doğrulanamaz; bu kullanıcılar
  zorunluluk sonrası reddedilir (beklenen davranış).
