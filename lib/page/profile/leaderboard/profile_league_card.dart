import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/model/league.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/page/profile/leaderboard/leaderboardPage.dart';
import 'package:toldya/helper/analytics_events.dart';

/// Profilde haftalık lig özeti: lig, grup içi sıra, haftalık XP ve terfi/düşme durumu.
/// Dokununca liderlik tablosunun "Haftalık lig" sekmesi açılır.
class ProfileLeagueCard extends StatefulWidget {
  const ProfileLeagueCard({Key? key, required this.user}) : super(key: key);

  final UserModel user;

  @override
  State<ProfileLeagueCard> createState() => _ProfileLeagueCardState();
}

class _ProfileLeagueCardState extends State<ProfileLeagueCard> {
  late Future<LeagueStanding?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant ProfileLeagueCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.userId != widget.user.userId ||
        oldWidget.user.weeklyXp != widget.user.weeklyXp) {
      _future = _load();
    }
  }

  Future<LeagueStanding?> _load() async {
    final userId = widget.user.userId ?? '';
    if (userId.isEmpty) return null;
    try {
      final config = await fetchLeagueConfig();
      final weekId = config.currentWeekId ?? '';
      final groupId = widget.user.leagueGroupId ?? '';
      List<LeagueEntry> entries;
      if (weekId.isNotEmpty &&
          groupId.isNotEmpty &&
          widget.user.leagueWeekId == weekId) {
        entries = await fetchLeagueGroup(weekId, groupId);
      } else {
        entries = await fetchLeagueGroupForUser(userId);
      }
      return LeagueStanding.of(entries, userId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FutureBuilder<LeagueStanding?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 72);
        }
        final standing = snapshot.data;
        final tier = widget.user.tier ?? 'Bronze';
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(MockupDesign.cardRadius),
            onTap: () {
              AnalyticsEvents.leagueCardOpened();
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const LeaderboardPage(initialTab: 2),
              ));
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: MockupDesign.card.withOpacity(0.6),
                borderRadius: BorderRadius.circular(MockupDesign.cardRadius),
                border: Border.all(color: MockupDesign.cardBorder.withOpacity(0.5)),
              ),
              child: Row(
                children: [
                  Icon(Icons.groups, color: AppNeon.green, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.profileLeagueTitle(tier),
                          style: TextStyle(
                            color: MockupDesign.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (standing == null)
                          Text(
                            l10n.profileLeagueNotAssigned,
                            style: TextStyle(color: MockupDesign.textPrimary, fontSize: 14),
                          )
                        else ...[
                          Text(
                            '${l10n.profileLeagueRank(standing.rank, standing.groupCount)}  ·  ${l10n.profileLeagueWeeklyXp(standing.weeklyXp)}',
                            style: TextStyle(
                              color: MockupDesign.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          _zoneText(l10n, standing),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: MockupDesign.textSecondary),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _zoneText(AppLocalizations l10n, LeagueStanding s) {
    late final String text;
    late final Color color;
    late final IconData icon;
    switch (s.zone) {
      case LeagueZone.promotion:
        text = l10n.profileLeaguePromotion;
        color = AppNeon.green;
        icon = Icons.arrow_upward;
        break;
      case LeagueZone.demotion:
        text = l10n.profileLeagueDemotion;
        color = AppNeon.red;
        icon = Icons.arrow_downward;
        break;
      case LeagueZone.safe:
        text = l10n.profileLeagueToPromotion(s.xpToPromotion);
        color = MockupDesign.textSecondary;
        icon = Icons.trending_up;
        break;
    }
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
