import 'package:toldya/helper/utility.dart';

/// Single entry in a league group: user and their XP snapshot for that week.
class LeagueEntry {
  LeagueEntry({required this.userId, required this.xpSnapshot});

  final String userId;
  final int xpSnapshot;

  static LeagueEntry? fromMap(String userId, dynamic xp) {
    if (userId.isEmpty) return null;
    final value = xp is int ? xp : (int.tryParse(xp?.toString() ?? '0') ?? 0);
    return LeagueEntry(userId: userId, xpSnapshot: value);
  }
}

/// League config from RTDB leagues/config.
/// [weekEndsAt] = haftanın bittiği Pazar 23:59 UTC (ISO string), geri sayım için.
class LeagueConfig {
  LeagueConfig({
    this.currentWeekId,
    this.groupSize = 30,
    this.tierNames = const ['Bronze', 'Silver', 'Gold', 'Diamond'],
    this.weekEndsAt,
  });

  final String? currentWeekId;
  final int groupSize;
  final List<String> tierNames;
  final String? weekEndsAt;

  static LeagueConfig fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return LeagueConfig();
    List<String> names = ['Bronze', 'Silver', 'Gold', 'Diamond'];
    if (map['tierNames'] is List) {
      names = (map['tierNames'] as List)
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (names.isEmpty) names = ['Bronze', 'Silver', 'Gold', 'Diamond'];
    }
    return LeagueConfig(
      currentWeekId: map['currentWeekId']?.toString(),
      groupSize: (map['groupSize'] is int)
          ? map['groupSize'] as int
          : (int.tryParse(map['groupSize']?.toString() ?? '30') ?? 30),
      tierNames: names,
      weekEndsAt: map['weekEndsAt']?.toString(),
    );
  }
}

/// Fetches leagues/config (currentWeekId, weekEndsAt, tierNames, groupSize).
Future<LeagueConfig> fetchLeagueConfig() async {
  final snap = await kDatabase.child('leagues/config').get();
  final map = snap.exists && snap.value != null
      ? Map<dynamic, dynamic>.from(snap.value! as Map)
      : null;
  return LeagueConfig.fromMap(map);
}

/// Fetches the current week's league group for [userId]: list of entries (userId, xp) sorted by XP descending.
/// Returns empty list if config missing, week has no data, or user not in any group.
Future<List<LeagueEntry>> fetchLeagueGroupForUser(String userId) async {
  if (userId.isEmpty) return [];
  final configSnap = await kDatabase.child('leagues/config').get();
  final config = LeagueConfig.fromMap(
    configSnap.exists ? Map<dynamic, dynamic>.from(configSnap.value as Map) : null,
  );
  final weekId = config.currentWeekId;
  if (weekId == null || weekId.isEmpty) return [];

  final groupsSnap = await kDatabase.child('leagues/weeks/$weekId/groups').get();
  if (!groupsSnap.exists || groupsSnap.value == null) return [];

  final groups = groupsSnap.value as Map<dynamic, dynamic>;
  for (final groupEntry in groups.entries) {
    final groupMap = groupEntry.value;
    if (groupMap is! Map) continue;
    final map = Map<String, dynamic>.from(groupMap as Map);
    if (!map.containsKey(userId)) continue;
    final entries = <LeagueEntry>[];
    for (final e in map.entries) {
      final entry = LeagueEntry.fromMap(e.key, e.value);
      if (entry != null) entries.add(entry);
    }
    entries.sort((a, b) => b.xpSnapshot.compareTo(a.xpSnapshot));
    return entries;
  }
  return [];
}

/// Grup içi konum: terfi (ilk [promotionCount]) ve düşme ([demotionFromRank] ve sonrası) bölgeleri
/// backend'deki computeNextTiers ile aynı kuralları kullanır.
enum LeagueZone { promotion, safe, demotion }

class LeagueStanding {
  LeagueStanding({
    required this.rank,
    required this.groupCount,
    required this.weeklyXp,
    required this.zone,
    required this.xpToPromotion,
  });

  static const int promotionCount = 5;
  static const int demotionFromRank = 26;

  /// 1'den başlar.
  final int rank;
  final int groupCount;
  final int weeklyXp;
  final LeagueZone zone;

  /// Terfi bölgesine girmek için gereken XP; zaten içerideyse 0.
  final int xpToPromotion;

  /// [entries] XP'ye göre azalan sıralı olmalı ([fetchLeagueGroupForUser] böyle döner).
  static LeagueStanding? of(List<LeagueEntry> entries, String userId) {
    final idx = entries.indexWhere((e) => e.userId == userId);
    if (idx < 0) return null;
    final rank = idx + 1;
    final xp = entries[idx].xpSnapshot;
    final zone = rank <= promotionCount
        ? LeagueZone.promotion
        : (rank >= demotionFromRank ? LeagueZone.demotion : LeagueZone.safe);
    var toPromotion = 0;
    if (zone != LeagueZone.promotion && entries.length >= promotionCount) {
      toPromotion = entries[promotionCount - 1].xpSnapshot - xp + 1;
      if (toPromotion < 1) toPromotion = 1;
    }
    return LeagueStanding(
      rank: rank,
      groupCount: entries.length,
      weeklyXp: xp,
      zone: zone,
      xpToPromotion: toPromotion,
    );
  }
}

/// Tek bir lig grubunu okur (profildeki leagueGroupId biliniyorsa tüm haftayı indirmez).
Future<List<LeagueEntry>> fetchLeagueGroup(String weekId, String groupId) async {
  if (weekId.isEmpty || groupId.isEmpty) return [];
  final snap = await kDatabase.child('leagues/weeks/$weekId/groups/$groupId').get();
  if (!snap.exists || snap.value is! Map) return [];
  final entries = <LeagueEntry>[];
  (snap.value as Map).forEach((k, v) {
    final e = LeagueEntry.fromMap(k.toString(), v);
    if (e != null) entries.add(e);
  });
  entries.sort((a, b) => b.xpSnapshot.compareTo(a.xpSnapshot));
  return entries;
}
