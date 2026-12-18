# Toldya tasarım sistemi: Hızlı

Uygulamanın tüm ekranları (admin paneli dahil) tek bir görsel dil kullanır: koyu lacivert
zemin, açık metin, yuvarlak kartlar, Space Grotesk başlıklar. Akış bir kart destesidir:
her seferde tek soru, sağa kaydır Evet, sola kaydır Hayır. Kaynak dosyalar:

- `lib/helper/theme.dart`: renk (`AppColors`), tipografi (`AppType`), köşe (`AppRadius`),
  boşluk (`spacing*`) ve Material teması.
- `lib/widgets/ui/ui.dart`: ortak bileşenler.
- `lib/widgets/toldya/prediction_deck.dart`: kart destesi (`PredictionDeck`, `DeckCard`).
- `lib/widgets/toldya/widgets/toldya_bottom_sheet.dart`: puan ekranı (`StakeSheet`).
- `lib/page/profile/widgets/profile_hero.dart`: profil başlığı (`ProfileHero`).

## Renk

| Token | Kullanım |
| --- | --- |
| `AppColors.paper` | Sayfa zemini; açık dolgulu butonun yazısı |
| `AppColors.surface` | Kartlar, sheet, diyalog, çipler |
| `AppColors.tint` | Pasif chip, avatar zemini, görsel yer tutucu |
| `AppColors.ink` | Ana metin, ana buton dolgusu, seçili durum |
| `AppColors.inkSoft` / `AppColors.muted` | Gövde metni / ikincil metin |
| `AppColors.rule` / `AppColors.ruleStrong` | Ayırıcı çizgi / kenarlık |
| `AppColors.yes` (dolgu), `AppColors.yesText` (metin) | Evet, bağlantılar |
| `AppColors.no` (dolgu), `AppColors.noText` (metin) | Hayır, uyarı |
| `AppColors.yesDeep` / `AppColors.noDeep` | Puan ekranının taraf zemini |
| `AppColors.streak` | Seri (alev) |
| `AppColors.success` / `AppColors.danger` | Başarı, kazanç önizlemesi / hata |

Kurallar:

- Renk yalnızca anlam taşırken kullanılır. Ana eylem `ink` dolgu + `paper` yazıdır.
- Koyu zeminde metin için `yesText` / `noText` kullanılır; `yes` / `no` yalnızca dolgudur.
- `Colors.white` yalnızca renkli (mavi, turuncu, kırmızı) bir dolgunun üstündeki metinde.
  `ink` dolgunun üstüne beyaz yazma; `paper` kullan.

## Tipografi

Space Grotesk yalnızca başlıklarda, soru metninde ve büyük rakamlarda; geri kalan her şey
Inter. Doğrudan `GoogleFonts.*` veya `fontFamily` kullanmayın, `AppType` rollerini seçin.

| Rol | Stil |
| --- | --- |
| `AppType.display()` | Başlık 28, giriş/hero |
| `AppType.title()` | Başlık 20, sayfa ve kart başlığı |
| `AppType.subtitle()` | Inter 15 kalın, satır başlığı |
| `AppType.body()` | Inter 15, gövde |
| `AppType.button()` | Inter 15 kalın |
| `AppType.label()` | Inter 13, meta ve chip |
| `AppType.caption()` | Inter 12, yardım metni |
| `AppType.kicker()` | Inter 11 büyük harf, bölüm etiketi |
| `AppType.numeral()` | Başlık fontuyla rakam (puan, oran) |

Türkçe metni `toUpperCase()` ile büyütmeyin (i → I hatası); büyük harf gerekiyorsa
çeviri dosyasına büyük harfle yazın.

## Ölçüler

- Köşe: `AppRadius.control` 14 (buton, alan), `tag` 10 (rozet), `card` 20 (kart, sheet,
  diyalog); deste kartı 24; çip ve ana eylemler hap (stadium).
- Boşluk: 4'ün katları (`spacing4` … `spacing32`).
- Gölge yok; ayrım zemin tonu ve ince kenarlıkla yapılır.

## Gezinme

Alt menü: Deste, Lig, ortada "+ Soru", Bildirim, Ben. Sekmeler ilk açıldıklarında kurulur
(bildirimler ancak sekme açılınca okundu sayılır).

## Bileşenler

| Bileşen | Ne zaman |
| --- | --- |
| `AppCard` | Her kart/panel |
| `AppSectionHeader` | Liste içindeki bölüm başlığı |
| `AppTag` | Durum etiketi (`AppTone`: neutral, yes, no, success, danger, warn) |
| `AppLoading` | Tek yükleme göstergesi (`inline: true` buton içi) |
| `AppEmptyState` | Boş liste/ekran (`EmptyList`, `EmptyStateContent` bunu kullanır) |
| `AppErrorState` | Hata + "Tekrar dene" |
| `showAppSnack` | Bildirim; hata için `error: true` |
| `HeaderChip` | Akış başlığındaki seri ve puan çipi |
