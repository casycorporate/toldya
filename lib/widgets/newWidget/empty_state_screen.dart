import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';

/// Ortak boş durum içeriği: minimalist dark arka plan, ikon, başlık, alt yazı.
class EmptyStateContent extends StatelessWidget {
  const EmptyStateContent({
    Key? key,
    this.title,
    this.subtitle,
    this.icon,
    this.ctaLabel,
    this.onCtaPressed,
  }) : super(key: key);

  final String? title;
  final String? subtitle;
  final IconData? icon;
  final String? ctaLabel;
  final VoidCallback? onCtaPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final displayTitle = title ?? l10n.emptyPredictionsDefaultTitle;
    final displaySubtitle = subtitle ?? l10n.emptyPredictionsDefaultSubtitle;
    final displayIcon = icon ?? Icons.inbox_outlined;
    return Container(
      color: MockupDesign.background,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: MockupDesign.screenPadding * 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                displayIcon,
                size: 100,
                color: Colors.white.withOpacity(0.2),
              ),
              SizedBox(height: 32),
              Text(
                displayTitle,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16),
              Text(
                displaySubtitle,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 16,
                  fontWeight: FontWeight.normal,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              if (ctaLabel != null && onCtaPressed != null) ...[
                SizedBox(height: 22),
                TextButton(
                  onPressed: onCtaPressed,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF6B6B),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    ctaLabel!,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Modern, minimalist empty state for the Toldya prediction app.
/// Dark mode, readable, with FAB and BottomAppBar.
class EmptyStateScreen extends StatelessWidget {
  const EmptyStateScreen({
    Key? key,
    this.onMenuPressed,
    this.onHistoryPressed,
    this.onFabPressed,
    this.onHomePressed,
    this.onSearchPressed,
    this.onNotificationsPressed,
    this.onProfilePressed,
  }) : super(key: key);

  final VoidCallback? onMenuPressed;
  final VoidCallback? onHistoryPressed;
  final VoidCallback? onFabPressed;
  final VoidCallback? onHomePressed;
  final VoidCallback? onSearchPressed;
  final VoidCallback? onNotificationsPressed;
  final VoidCallback? onProfilePressed;

  static const Color _background = Color(0xFF1C1C1E);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.menu, color: Theme.of(context).colorScheme.onSurface),
          onPressed: onMenuPressed ?? () {},
        ),
        centerTitle: true,
        title: Text(
          AppLocalizations.of(context)!.appTitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.history, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
            onPressed: onHistoryPressed ?? () {},
          ),
        ],
      ),
      body: EmptyStateContent(),
    );
  }
}
