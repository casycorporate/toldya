import 'package:material_ui/material_ui.dart';
import 'package:toldya/helper/theme.dart';

/// Manşet ortak bileşenleri. Ekranlar kart, bölüm başlığı, etiket, boş/yükleme/
/// hata durumlarını kendileri çizmez; bunları kullanır. Böylece tüm uygulama
/// (admin paneli dahil) aynı görünür.

/// Kâğıt üstünde ince çizgili kart. Gölge yok.
class MansetCard extends StatelessWidget {
  const MansetCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(spacing16),
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  /// Varsayılan kâğıt; öne çıkan yüzeyler için [Manset.surface].
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(MansetRadius.card);
    final content = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? Manset.paper,
        borderRadius: radius,
        border: Border.all(color: borderColor ?? Manset.rule),
      ),
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              child: InkWell(borderRadius: radius, onTap: onTap, child: content),
            ),
    );
  }
}

/// Gazete üst başlığı gibi bölüm etiketi: BÜYÜK HARF, altında ince çizgi.
class MansetSectionHeader extends StatelessWidget {
  const MansetSectionHeader(
    this.text, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(spacing16, spacing24, spacing16, spacing8),
  });

  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(text.toUpperCase(), style: MansetType.kicker()),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: spacing8),
          const Divider(height: 1, thickness: 1, color: Manset.rule),
        ],
      ),
    );
  }
}

/// Etiket tonları: anlam taşımayan her şey [neutral].
enum MansetTone { neutral, yes, no, success, danger, warn }

Color mansetToneColor(MansetTone tone) {
  switch (tone) {
    case MansetTone.yes:
      return Manset.yes;
    case MansetTone.no:
      return Manset.noText;
    case MansetTone.success:
      return Manset.success;
    case MansetTone.danger:
      return Manset.danger;
    case MansetTone.warn:
      return Manset.noText;
    case MansetTone.neutral:
      return Manset.muted;
  }
}

/// Küçük durum etiketi / rozet.
class MansetTag extends StatelessWidget {
  const MansetTag(this.text, {super.key, this.tone = MansetTone.neutral, this.icon});

  final String text;
  final MansetTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = mansetToneColor(tone);
    final bg = tone == MansetTone.warn
        ? Manset.warnBg
        : (tone == MansetTone.neutral ? Manset.tint : fg.withValues(alpha: 0.10));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: spacing8, vertical: spacing4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(MansetRadius.tag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: spacing4),
          ],
          Flexible(
            child: Text(
              text,
              style: MansetType.label(color: fg, fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tek yükleme göstergesi. [inline] buton içi / satır içi küçük sürüm.
class MansetLoading extends StatelessWidget {
  const MansetLoading({super.key, this.inline = false, this.color});

  final bool inline;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final size = inline ? 16.0 : 28.0;
    final indicator = SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: inline ? 2 : 2.5,
        color: color ?? Manset.ink,
      ),
    );
    if (inline) return indicator;
    return Center(
      child: Padding(padding: const EdgeInsets.all(spacing24), child: indicator),
    );
  }
}

/// Boş durum: ince çizgili ikon, serif başlık, Inter açıklama, isteğe bağlı eylem.
class MansetEmptyState extends StatelessWidget {
  const MansetEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: spacing32, vertical: spacing24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Manset.ruleStrong),
            const SizedBox(height: spacing16),
            Text(title, style: MansetType.title(), textAlign: TextAlign.center),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: spacing8),
              Text(
                subtitle!,
                style: MansetType.body(color: Manset.muted, height: 1.45),
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: spacing24),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Hata durumu: boş durumla aynı düzen, kırmızı ikon, "Tekrar dene" eylemi.
class MansetErrorState extends StatelessWidget {
  const MansetErrorState({
    super.key,
    required this.message,
    this.retryLabel,
    this.onRetry,
  });

  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: spacing32, vertical: spacing24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 40, color: Manset.danger),
            const SizedBox(height: spacing12),
            Text(
              message,
              style: MansetType.body(color: Manset.inkSoft, height: 1.45),
              textAlign: TextAlign.center,
            ),
            if (retryLabel != null && onRetry != null) ...[
              const SizedBox(height: spacing16),
              OutlinedButton(onPressed: onRetry, child: Text(retryLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Snackbar: varsayılan mürekkep zemin; hata için kırmızı.
void showMansetSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: MansetType.body(color: Colors.white)),
        backgroundColor: error ? Manset.danger : Manset.ink,
      ),
    );
}
