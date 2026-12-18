import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/widgets/manset/manset.dart';

/// Ortak boş durum içeriği; görünüm [MansetEmptyState] ile ortak.
class EmptyStateContent extends StatelessWidget {
  const EmptyStateContent({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.ctaLabel,
    this.onCtaPressed,
  });

  final String? title;
  final String? subtitle;
  final IconData? icon;
  final String? ctaLabel;
  final VoidCallback? onCtaPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      color: Manset.paper,
      child: MansetEmptyState(
        title: title ?? l10n.emptyPredictionsDefaultTitle,
        subtitle: subtitle ?? l10n.emptyPredictionsDefaultSubtitle,
        icon: icon ?? Icons.inbox_outlined,
        actionLabel: ctaLabel,
        onAction: onCtaPressed,
      ),
    );
  }
}

/// Modern, minimalist empty state for the Toldya prediction app.
/// Dark mode, readable, with FAB and BottomAppBar.
class EmptyStateScreen extends StatelessWidget {
  const EmptyStateScreen({
    super.key,
    this.onMenuPressed,
    this.onHistoryPressed,
    this.onFabPressed,
    this.onHomePressed,
    this.onSearchPressed,
    this.onNotificationsPressed,
    this.onProfilePressed,
  });

  final VoidCallback? onMenuPressed;
  final VoidCallback? onHistoryPressed;
  final VoidCallback? onFabPressed;
  final VoidCallback? onHomePressed;
  final VoidCallback? onSearchPressed;
  final VoidCallback? onNotificationsPressed;
  final VoidCallback? onProfilePressed;

  static const Color _background = Manset.paper;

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
          style: MansetType.headline(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.history, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: onHistoryPressed ?? () {},
          ),
        ],
      ),
      body: EmptyStateContent(),
    );
  }
}
