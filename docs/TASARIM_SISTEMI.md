# Toldya tasarım sistemi: Manşet

Uygulamanın tüm ekranları (admin paneli dahil) tek bir görsel dil kullanır: açık kâğıt
zemin, mürekkep metin, ince çizgiler ve serif başlıklar. Kaynak dosyalar:

- `lib/helper/theme.dart`: renk (`AppColors`), tipografi (`AppType`), köşe (`AppRadius`),
  boşluk (`spacing*`) ve Material teması.
- `lib/widgets/ui/ui.dart`: ortak bileşenler.

## Renk

| Token | Kullanım |
| --- | --- |
| `AppColors.paper` | Sayfa zemini, kartlar |
| `AppColors.surface` | Giriş alanları, öne çıkan paneller, sheet ve diyaloglar |
| `AppColors.tint` | Pasif chip, avatar zemini, görsel yer tutucu |
| `AppColors.ink` | Ana metin, ana buton, seçili durum |
| `AppColors.inkSoft` / `AppColors.muted` | Gövde metni / ikincil metin |
| `AppColors.rule` / `AppColors.ruleStrong` | Ayırıcı çizgi / kenarlık |
| `AppColors.yes` | Evet, bağlantılar |
| `AppColors.no` (dolgu), `AppColors.noText` (metin) | Hayır, uyarı |
| `AppColors.success` / `AppColors.danger` | Başarı / hata |

Kural: renk yalnızca anlam taşırken kullanılır. Vurgu, seçim ve ana eylem mürekkeptir.
Koyu tema yoktur; `Colors.white` yalnızca renkli bir dolgunun üstündeki metinde kullanılır.

## Tipografi

Serif (Fraunces) yalnızca başlıklarda ve büyük rakamlarda; geri kalan her şey Inter.

| Rol | Stil |
| --- | --- |
| `AppType.display()` | Serif 28, giriş/hero başlığı |
| `AppType.title()` | Serif 20, sayfa ve kart başlığı (üst çubuk: serif 22) |
| `AppType.subtitle()` | Inter 15 kalın, satır başlığı |
| `AppType.body()` | Inter 15, gövde |
| `AppType.button()` | Inter 15 kalın |
| `AppType.label()` | Inter 13, meta ve chip |
| `AppType.caption()` | Inter 12, yardım metni |
| `AppType.kicker()` | Inter 11 büyük harf, bölüm etiketi |
| `AppType.numeral()` | Serif rakam (puan, oran) |

`TitleText` 18pt ve üstünde serif, altında Inter çizer. Doğrudan `GoogleFonts.*` veya
`fontFamily` kullanmayın.

## Ölçüler

- Köşe: `AppRadius.control` 6 (buton, alan), `tag` 8 (rozet), `card` 16 (kart, sheet,
  diyalog), `pill` (hap, avatar).
- Boşluk: 4'ün katları (`spacing4` … `spacing32`).
- Gölge yok; ayrım ince çizgiyle yapılır.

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
