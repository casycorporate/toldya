import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/state/authState.dart';
import 'package:provider/provider.dart';

/// Mockup’a uygun Puan Kazanma: Reklam izle, Günlük bonus, Puan paketleri.
/// Profil > Bakiye sekmesi ile tam sayfa [TokenEarnPage] için ortak içerik.
class TokenEarnPageContent extends StatelessWidget {
  const TokenEarnPageContent({
    Key? key,
    this.onAfterBonusClaim,
    this.embedInProfile = false,
  }) : super(key: key);

  /// Günlük bonus başarıyla işlendikten sonra (profilde bakiyeyi yenilemek için).
  final VoidCallback? onAfterBonusClaim;

  /// Profil Bakiye sekmesinde dış [SingleChildScrollView] ile birleşik kaydırma için.
  final bool embedInProfile;

  @override
  Widget build(BuildContext context) {
    final authState = Provider.of<AuthState>(context);
    final canClaimDaily = authState.canClaimDailyBonus;

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          _EarnCard(
            icon: Icons.play_circle_filled,
            iconColor: AppNeon.orange,
            title: AppLocalizations.of(context)!.watchAdTitle,
            subtitle: AppLocalizations.of(context)!.tokenEarnFreeSubtitle('50'),
            buttonLabel: AppLocalizations.of(context)!.watch,
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(AppLocalizations.of(context)!.adsComingSoon)),
              );
            },
          ),
          SizedBox(height: 12),
          _EarnCard(
            icon: Icons.card_giftcard,
            iconColor: AppNeon.green,
            title: AppLocalizations.of(context)!.dailyBonusTitle,
            subtitle: '+${AppIcon.dailyBonusAmount} ${AppLocalizations.of(context)!.tokenLabel}',
            buttonLabel: canClaimDaily
                ? AppLocalizations.of(context)!.claim
                : AppLocalizations.of(context)!.tryAgainTomorrow,
            onPressed: canClaimDaily
                ? () async {
                    final msg = await authState.claimDailyBonus(context);
                    if (context.mounted) {
                      if (msg != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(AppLocalizations.of(context)!.tokensAdded('${AppIcon.dailyBonusAmount}'))),
                        );
                        onAfterBonusClaim?.call();
                      }
                    }
                  }
                : null,
          ),
          SizedBox(height: 20),
          Text(
            AppLocalizations.of(context)!.tokenPacksTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(height: 12),
          _TokenPackCard(
            amount: 100,
            price: '0,99 ₺',
            onPressed: () => _showComingSoon(context),
          ),
          SizedBox(height: 8),
          _TokenPackCard(
            amount: 500,
            price: '3,99 ₺',
            badge: AppLocalizations.of(context)!.mostPopular,
            onPressed: () => _showComingSoon(context),
          ),
          SizedBox(height: 8),
          _TokenPackCard(
            amount: 2000,
            price: '12,99 ₺',
            badge: AppLocalizations.of(context)!.bestValue,
            onPressed: () => _showComingSoon(context),
          ),
        ],
    );
    if (embedInProfile) {
      return column;
    }
    return SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: column,
    );
  }

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.purchaseComingSoon)),
    );
  }
}

class TokenEarnPage extends StatelessWidget {
  const TokenEarnPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () { if (Navigator.canPop(context)) Navigator.of(context).pop(); },
        ),
        title: Text(
          AppLocalizations.of(context)!.tokenEarnTitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        iconTheme: IconThemeData(color: Theme.of(context).primaryColor),
      ),
      body: TokenEarnPageContent(),
    );
  }
}

class _EarnCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback? onPressed;

  const _EarnCard({
    Key? key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    this.onPressed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark ? AppColor.cardDarkBorder : Colors.black.withOpacity(0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 32, color: iconColor),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}

class _TokenPackCard extends StatelessWidget {
  final int amount;
  final String price;
  final String? badge;
  final VoidCallback onPressed;

  const _TokenPackCard({
    Key? key,
    required this.amount,
    required this.price,
    this.badge,
    required this.onPressed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark ? AppColor.cardDarkBorder : Colors.black.withOpacity(0.06),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.monetization_on, color: Theme.of(context).primaryColor, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '$amount ${AppLocalizations.of(context)!.tokenLabel}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        if (badge != null) ...[
                          SizedBox(width: 8),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: 2),
                    Text(
                      price,
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Satın Al',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
