# Toldya tasarım sistemi: Manşet

Uygulamanın tüm ekranları (admin paneli dahil) tek bir görsel dil kullanır: açık kâğıt
zemin, mürekkep metin, ince çizgiler ve serif başlıklar. Kaynak dosyalar:

- `lib/helper/theme.dart`: renk (`Manset`), tipografi (`MansetType`), köşe (`MansetRadius`),
  boşluk (`spacing*`) ve Material teması.
- `lib/widgets/manset/manset.dart`: ortak bileşenler.

## Renk

| Token | Kullanım |
| --- | --- |
| `Manset.paper` | Sayfa zemini, kartlar |
| `Manset.surface` | Giriş alanları, öne çıkan paneller, sheet ve diyaloglar |
| `Manset.tint` | Pasif chip, avatar zemini, görsel yer tutucu |
| `Manset.ink` | Ana metin, ana buton, seçili durum |
| `Manset.inkSoft` / `Manset.muted` | Gövde metni / ikincil metin |
| `Manset.rule` / `Manset.ruleStrong` | Ayırıcı çizgi / kenarlık |
| `Manset.yes` | Evet, bağlantılar |
| `Manset.no` (dolgu), `Manset.noText` (metin) | Hayır, uyarı |
| `Manset.success` / `Manset.danger` | Başarı / hata |

Kural: renk yalnızca anlam taşırken kullanılır. Vurgu, seçim ve ana eylem mürekkeptir.
Koyu tema yoktur; `Colors.white` yalnızca renkli bir dolgunun üstündeki metinde kullanılır.

## Tipografi

Serif (Fraunces) yalnızca başlıklarda ve büyük rakamlarda; geri kalan her şey Inter.

| Rol | Stil |
| --- | --- |
| `MansetType.display()` | Serif 28, giriş/hero başlığı |
| `MansetType.title()` | Serif 20, sayfa ve kart başlığı (üst çubuk: serif 22) |
| `MansetType.subtitle()` | Inter 15 kalın, satır başlığı |
| `MansetType.body()` | Inter 15, gövde |
| `MansetType.button()` | Inter 15 kalın |
| `MansetType.label()` | Inter 13, meta ve chip |
| `MansetType.caption()` | Inter 12, yardım metni |
| `MansetType.kicker()` | Inter 11 büyük harf, bölüm etiketi |
| `MansetType.numeral()` | Serif rakam (puan, oran) |

`TitleText` 18pt ve üstünde serif, altında Inter çizer. Doğrudan `GoogleFonts.*` veya
`fontFamily` kullanmayın.

## Ölçüler

- Köşe: `MansetRadius.control` 6 (buton, alan), `tag` 8 (rozet), `card` 16 (kart, sheet,
  diyalog), `pill` (hap, avatar).
- Boşluk: 4'ün katları (`spacing4` … `spacing32`).
- Gölge yok; ayrım ince çizgiyle yapılır.

## Bileşenler

| Bileşen | Ne zaman |
| --- | --- |
| `MansetCard` | Her kart/panel |
| `MansetSectionHeader` | Liste içindeki bölüm başlığı |
| `MansetTag` | Durum etiketi (`MansetTone`: neutral, yes, no, success, danger, warn) |
| `MansetLoading` | Tek yükleme göstergesi (`inline: true` buton içi) |
| `MansetEmptyState` | Boş liste/ekran (`EmptyList`, `EmptyStateContent` bunu kullanır) |
| `MansetErrorState` | Hata + "Tekrar dene" |
| `showMansetSnack` | Bildirim; hata için `error: true` |
