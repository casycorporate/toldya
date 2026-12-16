# AI ile tahmin sonuçlandırma

Kilitlenen (bitiş tarihi geçmiş) ve sonucu girilmemiş tahminleri bir AI ajanı web araması yaparak araştırır
ve Evet / Hayır / Belirsiz kararı, güven puanı, gerekçe ve kaynak linki üretir.

## Nasıl çalışır

1. `scheduledAiResolution` 30 dakikada bir çalışır. Bitişinden en az 30 dk geçmiş, kilitli (`statu` 5) ve
   `feedResult` boş tahminleri, bitişi en eski olandan başlayarak alır (çalışma başına en fazla `maxPerRun`).
2. Her tahmin için Claude (`claude-opus-5-5`) web arama ve web fetch araçlarıyla çağrılır. Soru, bitiş anı,
   tahmini açanın yazdığı sonuç kriteri ve kaynak linki girdi olarak verilir.
3. Karar her zaman `toldya/{id}/aiResolution` altına yazılır ve admin panelinin "Sonuçlandır" sekmesinde görünür.
   Admin "Öneriyi forma aktar" ile seçimi, gerekçeyi ve linki forma doldurup kendisi onaylar.
4. `mode: "auto"` iken karar ancak şu üç koşul birlikte sağlanırsa admin yerine ajan adına girilir:
   - karar Evet ya da Hayır,
   - güven `minConfidence` değerinin (varsayılan 0.85) üstünde,
   - kaynak linki ajanın aramalarda gerçekten gördüğü bir sayfa (uydurma linkler elenir).
   Sonuç `resolutionSource: "ai_agent"` ile yazılır, 24 saatlik itiraz penceresi aynen işler; kullanıcılar
   tahmin detayında "Bu sonucu AI ajanı girdi" notunu görür.
5. "Belirsiz" ya da hata alan tahminler 6 saat sonra tekrar denenir (en fazla `maxAttempts`). Sonra admine kalır.

Admin ayrıca bir tahminin kartındaki "AI'a sor" düğmesiyle (`adminRunAiResolution`) ajanı hemen çalıştırabilir.

## Kurulum

1. Anthropic API anahtarını Secret Manager'a ekleyin:

   ```sh
   firebase functions:secrets:set ANTHROPIC_API_KEY
   ```

2. Fonksiyonları dağıtın: `cd functions && npm ci && firebase deploy --only functions`.
3. (İsteğe bağlı) Ayarları RTDB'de `settings/aiResolver` düğümüne yazın. Düğüm yoksa varsayılanlar geçerlidir:

   ```json
   {
     "mode": "suggest",
     "minConfidence": 0.85,
     "maxPerRun": 3,
     "maxAttempts": 3,
     "retryAfterMs": 21600000,
     "minDelayAfterEndMs": 1800000
   }
   ```

   `mode`: `off` (zamanlanmış iş çalışmaz), `suggest` (yalnızca öneri, varsayılan), `auto` (koşullar sağlanırsa
   sonucu girer).

4. RTDB kurallarında `settings` düğümünü ve `toldya/$id/aiResolution` alanını istemci yazmasına kapatın
   (yalnızca Cloud Functions yazar). Admin panelinin `aiResolution` okuyabilmesi için admin okuma izni yeterlidir.

## Önerilen geçiş

Önce `suggest` modunda çalıştırıp admin kararlarıyla karşılaştırın. `aiResolution.verdict` ile sonradan girilen
`feedResult` uyuşma oranı yüksekse `auto` moda geçin.

## Maliyet

Tahmin başına 1-3 arama turu; kabaca birkaç on bin girdi tokenı ve birkaç bin çıktı tokenı. Kullanım her kayıtta
`inputTokens`, `outputTokens`, `webSearches` alanlarında tutulur.

## Sonuçsuz kalan tahminler: otomatik iptal ve iade

Ne admin ne de ajan sonuç girerse, tahmin bitiş tarihinden `afterDays` gün sonra (varsayılan 7) otomatik iptal
edilir ve her katılımcının ayırdığı puan bakiyesine geri yüklenir (`functions/auto_cancel.js`). İş, 30 dakikada bir
çalışan `scheduledToldyaBatchJobs` içinde kilitleme adımından hemen sonra çalışır.

- Tahmin `statu: 8` olur; `cancelledAt`, `cancelReason: "unresolved_timeout"`, `refundDone`, `refundedAt`,
  `refundTotal`, `refundUserCount` yazılır. Komisyon kesilmez, XP ve seri (streak) değişmez.
- Katılımcılara iade edilen tutarla, katılmamış tahmin sahibine kısa bir bildirim gider (`onPredictionCancelled`).
- Ajan o an tahmin üzerinde çalışıyorsa iptal bir sonraki tura kalır. İptal, ajanın ve adminin sonuç yazımı aynı
  tahmin düğümünde transaction ile yapılır; hangisi önce yazarsa o geçerli olur, iptal edilmiş tahmine sonuç girilemez.
- Ayar (RTDB `settings/autoCancel`, düğüm yoksa varsayılanlar):

  ```json
  { "enabled": true, "afterDays": 7 }
  ```

  `afterDays` 1 ile 60 arasında sınırlanır. `enabled: false` yeni iptalleri durdurur; yarıda kalmış bir iade yine
  tamamlanır.
