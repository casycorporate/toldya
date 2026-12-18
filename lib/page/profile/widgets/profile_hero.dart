import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:toldya/widgets/rank/rank_badge_widget.dart';
import 'package:toldya/widgets/rank/xp_progress_bar_widget.dart';

/// Hızlı profil başlığı: halkalı avatar, ad, seviye çubuğu, istatistik
/// kutuları (puan, seri, skorlar), günlük bonus ve lig kartı.
class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.user,
    required this.isMyProfile,
    required this.canClaimDailyBonus,
    required this.onClaimDailyBonus,
    required this.onEditProfile,
    required this.isBlackList,
    required this.onAvatarTap,
    required this.onTokenManagement,
    this.league,
  });

  final UserModel user;
  final bool isMyProfile;
  final bool canClaimDailyBonus;
  final VoidCallback onClaimDailyBonus;
  final VoidCallback onEditProfile;
  final bool isBlackList;
  final VoidCallback onAvatarTap;
  final VoidCallback onTokenManagement;

  /// Lig kartı (profil sayfası verir; önizlemede boş kalabilir).
  final Widget? league;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        final handle = user.userName ?? user.displayName ?? '';
        final displayHandle = handle.startsWith('@') ? handle : '@$handle';
        final xp = user.xp ?? 0;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: onAvatarTap,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.yes,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.paper,
                        ),
                        child: ClipOval(
                          child: customProfileImage(
                            context,
                            user.profilePic,
                            userId: user.userId,
                            height: 66,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.headline(
                              fontSize: 24, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          handle.isEmpty
                              ? l10n.defaultUserHandle
                              : displayHandle,
                          style: AppType.body(
                              fontSize: 14, color: AppColors.muted),
                        ),
                        if (isMyProfile || isBlackList) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 34,
                            child: OutlinedButton(
                              onPressed: isBlackList ? null : onEditProfile,
                              style: OutlinedButton.styleFrom(
                                shape: const StadiumBorder(),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                side: const BorderSide(
                                    color: AppColors.ruleStrong),
                              ),
                              child: Text(
                                isMyProfile
                                    ? l10n.editProfile
                                    : l10n.youAreBlocked,
                                style: AppType.body(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (user.xp != null) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      l10n.levelLabel(user.getLevel().trim()),
                      style: AppType.headline(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 8),
                    RankBadgeWidget(xp: xp, compact: true),
                  ],
                ),
                const SizedBox(height: 8),
                XpProgressBarWidget(xp: xp),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _statTile(
                      value: formatThousands(user.pegCount ?? 0),
                      label: l10n.profileStatPoints,
                      color: AppColors.ink,
                      onTap: isMyProfile ? onTokenManagement : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statTile(
                      value: '${user.currentStreak ?? 0}',
                      label: l10n.profileStatStreak,
                      color: AppColors.streak,
                      icon: Icons.local_fire_department_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statTile(
                      value: formatThousands(user.rank ?? 0),
                      label: l10n.profileStatParticipation,
                      color: AppColors.yesText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statTile(
                      value: formatThousands(user.predictorScore ?? 0),
                      label: l10n.profileStatPredictor,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              if (isMyProfile && canClaimDailyBonus) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onClaimDailyBonus,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: AppColors.paper,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.card_giftcard_rounded, size: 20),
                  label: Text(
                    l10n.dailyBonusClaim(AppIcon.dailyBonusAmount),
                    style: AppType.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.paper),
                  ),
                ),
              ],
              if (league != null) ...[
                const SizedBox(height: 12),
                league!,
              ],
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }

  Widget _statTile({
    required String value,
    required String label,
    required Color color,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 2),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        style: AppType.headline(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: color),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
