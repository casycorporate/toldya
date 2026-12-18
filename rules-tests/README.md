# RTDB güvenlik kuralları

Kurallar `scripts/build-rules.js` içinde okunabilir biçimde yazılır ve repo kökündeki
`database.rules.json` dosyasına üretilir. `database.rules.json` elle düzenlenmez; CI
dosyanın betikle aynı olduğunu kontrol eder.

```bash
cd rules-tests
npm ci
npm run build:rules   # database.rules.json'ı yeniden üret
npm test              # emulator'ü başlatır ve test/*.test.mjs'i çalıştırır (Java gerekir)
```

## Özet

| Yol | Okuma | Yazma (istemci) |
| --- | --- | --- |
| `toldya` | giriş yapmış herkes | oluşturma: yalnızca kendi adına, `statu` 6 (bitiş tarihsiz paylaşım için 0), sunucu alanları olmadan. Sahibi: metin, görsel, etiket, gömülü kullanıcı. Herkes: şikâyet, favori, yorum/paylaşım sayaçları. Silme: sahibi, katılım yoksa. Yönetici (`profile/{uid}/isAdmin`): her şey |
| `profile` | giriş yapmış herkes | yalnızca kendi profili, izinli alanlar. Kişisel alanlar (e-posta, telefon, doğum tarihi, FCM) `profilePrivate`'ta; eski sürüm için buraya yazma 2. aşamaya kadar açık. Bakiye, XP, rol, `isVerified` yalnızca ilk kayıtta varsayılan değerle; `isAdmin` ve lig alanları hiç |
| `notification/{uid}` | sahibi | yalnızca silme (kayıtları sunucu yazar) |
| `chats/{a-b}` | iki katılımcı | yeni mesaj, `sender_id` kendisi; mesajlar değiştirilemez |
| `chatUsers/{uid}` | sahibi | sahibi veya karşı taraf, `sender_id` kendisi |
| `leagues` | giriş yapmış herkes | yok |
| `profilePrivate/{uid}` | sahibi | sahibi: `email`, `contact`, `dob`, `fcmFid`, `fcmToken` |
| `userFavorites/{uid}` | sahibi | sahibi, değer `true` |
| `toldyaReports/{toldyaId}/{uid}` | yönetici (tamamı), şikâyet eden (kendi kaydı) | şikâyet eden, var olan tahmine `{reason, createdAt}`; silebilir |
| `settings`, `moderationLogs`, `followers`, diğer her şey | yok | yok |

Cloud Functions Admin SDK kullandığı için kurallardan etkilenmez.

`build-rules.js` içindeki `LEGACY_CLIENTS` eski sürüm (1.0.0) uyumluluğunu açar: `true` iken
eski sürümün kişisel alanları `profile`'a ve favori/şikâyetleri tahminin içindeki dizilere
yazmasına izin verilir. Ayrıntı ve 2. aşama: `docs/PROFIL_GIZLILIGI.md`.

## Yayına almadan önce

1. Firebase Console > Realtime Database > Kurallar'daki mevcut kuralları dışa aktarıp bu
   dosyayla karşılaştırın (özellikle `.indexOn` ve burada olmayan yollar).
2. Console'daki **Kurallar Oyun Alanı** ile birkaç gerçek kullanıcı uid'iyle okuma/yazma deneyin.
3. Yayın: `firebase deploy --only database`. Not: `firebase.json` artık `database` içerdiği
   için `--only` vermeden yapılan `firebase deploy` kuralları da yayına alır.
4. Geri dönüş: Console'daki kural geçmişinden önceki sürüme tek tıkla dönülebilir.
