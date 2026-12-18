import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/topic_map.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/state/app_state.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:toldya/state/feed_state.dart';
import 'package:toldya/state/search_state.dart';
import 'package:toldya/widgets/newWidget/custom_shimmer.dart';
import 'package:toldya/widgets/newWidget/empty_state_screen.dart';
import 'package:toldya/model/feed_model.dart';
import 'package:toldya/widgets/toldya/prediction_card_mockup.dart';
import 'package:toldya/widgets/toldya/prediction_deck.dart';
import 'package:toldya/widgets/ui/ui.dart';
import 'package:provider/provider.dart';

class FeedPage extends StatefulWidget {
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final GlobalKey<RefreshIndicatorState>? refreshIndicatorKey;

  const FeedPage({super.key, this.scaffoldKey, this.refreshIndicatorKey});

  @override
  State<StatefulWidget> createState() => _FeedPage();
}

class _FeedPage extends State<FeedPage> {
  late TextEditingController textController;
  int statu = Statu.statusLive;
  late final ScrollController _scrollController;
  Timer? _idleShowBarTimer;
  static const Duration _idleShowBarDelay = Duration(seconds: 2);

  /// Hızlı akış varsayılanı: kart destesi. Liste görünümü isteğe bağlı.
  bool _deckMode = true;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    textController = TextEditingController();
    _scrollController = ScrollController()..addListener(_onListScroll);
  }

  void _onListScroll() {
    final c = _scrollController;
    if (!c.hasClients) return;
    final feedState = Provider.of<FeedState>(context, listen: false);
    if (feedState.hasMoreFeed &&
        !feedState.isLoadingMore &&
        c.position.pixels >= c.position.maxScrollExtent - 200) {
      feedState.loadMoreFeed();
    }
    _resetIdleShowBarTimer();
  }

  void _resetIdleShowBarTimer() {
    _idleShowBarTimer?.cancel();
    _idleShowBarTimer = Timer(_idleShowBarDelay, () {
      if (mounted) {
        Provider.of<AppState>(context, listen: false).setFeedBottomBarVisible =
            true;
      }
      _idleShowBarTimer = null;
    });
  }

  void _setDeckMode(bool value) {
    setState(() => _deckMode = value);
    Provider.of<AppState>(context, listen: false).setFeedBottomBarVisible =
        true;
  }

  void _toggleHistory() {
    setState(() {
      statu = statu == Statu.statusLive ? Statu.statusOk : Statu.statusLive;
    });
  }

  @override
  void dispose() {
    _idleShowBarTimer?.cancel();
    _idleShowBarTimer = null;
    _scrollController.dispose();
    textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var authstate = Provider.of<AuthState>(context, listen: false);
    var searchState = Provider.of<SearchState>(context, listen: false);
    return Consumer<FeedState>(builder: (context, feedState, _) {
      final tabList = feedState.getToldyaListByTopic(
        authstate.userModel,
        searchState.getUserInBlackList(authstate.userModel),
        textController.text,
        statu,
        topicVal: Topic.gundem,
      );
      // Boş ekranı sadece veri yüklendikten sonra ve gerçekten tahmin yoksa göster
      final showEmptyState = !feedState.isBusy &&
          feedState.feedlist != null &&
          tabList.isEmpty &&
          textController.text.isEmpty &&
          statu == Statu.statusLive;
      if (showEmptyState) {
        return EmptyStateScreen(
          onMenuPressed: () => widget.scaffoldKey?.currentState?.openDrawer(),
          onHistoryPressed: _toggleHistory,
          onFabPressed: () =>
              Navigator.of(context).pushNamed('/CreateFeedPage/toldya'),
          onHomePressed: () {},
          onSearchPressed: () {
            Provider.of<AppState>(context, listen: false).setpageIndex = 1;
          },
          onNotificationsPressed: () {
            Provider.of<AppState>(context, listen: false).setpageIndex = 2;
          },
          onProfilePressed: () {
            Provider.of<AppState>(context, listen: false).setpageIndex = 3;
          },
        );
      }

      // Deste yalnızca canlı tahminlerde; geçmiş ve yönetici filtrelerinde liste.
      final useDeck = _deckMode && statu == Statu.statusLive;

      return Scaffold(
        backgroundColor: AppColors.paper,
        body: Column(
          children: [
            _FeedHeader(
              deckMode: useDeck,
              deckAvailable: statu == Statu.statusLive,
              searchOpen: _searchOpen,
              historyActive: statu != Statu.statusLive,
              onMenu: () => widget.scaffoldKey?.currentState?.openDrawer(),
              onToggleSearch: () => setState(() {
                _searchOpen = !_searchOpen;
                if (!_searchOpen && textController.text.isNotEmpty) {
                  textController.clear();
                }
              }),
              onToggleView: () => _setDeckMode(!_deckMode),
              onToggleHistory: _toggleHistory,
              onAdminFilter: (value) => setState(() => statu = value),
            ),
            if (_searchOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: textController,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: AppType.body(color: AppColors.ink),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context)!.searchHint,
                    prefixIcon:
                        Icon(Icons.search_rounded, color: AppColors.muted),
                    isDense: true,
                  ),
                ),
              ),
            Expanded(
              child: _buildBody(context, feedState, tabList, useDeck),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildBody(
    BuildContext context,
    FeedState state,
    List<FeedModel> tabList,
    bool useDeck,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final scaffoldKey = widget.scaffoldKey ?? GlobalKey<ScaffoldState>();

    if (state.feedError != null && tabList.isEmpty) {
      return AppErrorState(
        message: l10n.errorTryAgain,
        retryLabel: l10n.retry,
        onRetry: () {
          state.clearFeedError();
          state.getDataFromDatabase();
        },
      );
    }
    if (state.feedlist == null) {
      return const FeedShimmer();
    }
    if (tabList.isEmpty) {
      return EmptyStateContent(
        ctaLabel: l10n.addNow,
        onCtaPressed: () => Navigator.pushNamed(context, '/CreateFeedPage'),
      );
    }
    if (useDeck) {
      return PredictionDeck(
        items: tabList,
        scaffoldKey: scaffoldKey,
        onNearEnd: () {
          if (state.hasMoreFeed && !state.isLoadingMore) state.loadMoreFeed();
        },
        onShowList: () => _setDeckMode(false),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification n) {
        final appState = Provider.of<AppState>(context, listen: false);
        if (n.metrics.axis == Axis.vertical &&
            (n is UserScrollNotification || n is ScrollUpdateNotification)) {
          if (appState.feedBottomBarVisible) {
            appState.setFeedBottomBarVisible = false;
          }
          _resetIdleShowBarTimer();
        }
        return false;
      },
      child: RefreshIndicator(
        key: widget.refreshIndicatorKey,
        color: AppColors.ink,
        onRefresh: () async {
          HapticFeedback.lightImpact();
          state.clearFeedError();
          state.getDataFromDatabase();
        },
        child: ListView.builder(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: tabList.length + 1,
          itemBuilder: (context, index) {
            if (index == tabList.length) {
              if (state.isLoadingMore) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: AppLoading(),
                );
              }
              if (!state.hasMoreFeed) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      l10n.endOfResults,
                      style: AppType.body(fontSize: 13, color: AppColors.muted),
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: PredictionCardMockup(
                  model: tabList[index],
                  scaffoldKey: scaffoldKey,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Hızlı başlık: wordmark, seri ve puan çipleri, arama, görünüm ve filtre.
class _FeedHeader extends StatelessWidget {
  const _FeedHeader({
    required this.deckMode,
    required this.deckAvailable,
    required this.searchOpen,
    required this.historyActive,
    required this.onMenu,
    required this.onToggleSearch,
    required this.onToggleView,
    required this.onToggleHistory,
    required this.onAdminFilter,
  });

  final bool deckMode;
  final bool deckAvailable;
  final bool searchOpen;
  final bool historyActive;
  final VoidCallback onMenu;
  final VoidCallback onToggleSearch;
  final VoidCallback onToggleView;
  final VoidCallback onToggleHistory;
  final ValueChanged<int> onAdminFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu_rounded),
            color: AppColors.ink,
            onPressed: onMenu,
          ),
          Text(
            'toldya',
            style: AppType.headline(
                fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Consumer<AuthState>(
              builder: (context, auth, _) {
                final user = auth.userModel;
                if (user == null) return const SizedBox.shrink();
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      HeaderChip(
                        icon: Icons.local_fire_department_rounded,
                        color: AppColors.streak,
                        label: l10n.headerStreak(user.currentStreak ?? 0),
                        onTap: () =>
                            Provider.of<AppState>(context, listen: false)
                                .setpageIndex = 3,
                      ),
                      const SizedBox(width: 6),
                      HeaderChip(
                        icon: Icons.toll_rounded,
                        color: AppColors.ink,
                        label: l10n
                            .headerPoints(formatThousands(user.pegCount ?? 0)),
                        onTap: () =>
                            Navigator.of(context).pushNamed('/TokenEarnPage'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          IconButton(
            tooltip: l10n.searchHint,
            icon: Icon(searchOpen ? Icons.close_rounded : Icons.search_rounded),
            color: AppColors.ink,
            onPressed: onToggleSearch,
          ),
          if (deckAvailable)
            IconButton(
              tooltip: deckMode ? l10n.deckViewList : l10n.deckViewDeck,
              icon: Icon(
                  deckMode ? Icons.view_agenda_outlined : Icons.style_outlined),
              color: AppColors.ink,
              onPressed: onToggleView,
            ),
          Consumer<AuthState>(
            builder: (context, authForAdmin, _) {
              if (authForAdmin.userModel == null) {
                return const SizedBox.shrink();
              }
              return FutureBuilder<bool>(
                key: ValueKey<Object?>(authForAdmin.userId),
                future: authForAdmin.isAdminUser(),
                builder: (context, snap) {
                  final isAdmin =
                      snap.connectionState == ConnectionState.done &&
                          snap.hasData &&
                          snap.data == true;
                  if (isAdmin) {
                    return PopupMenuButton<Choice>(
                      onSelected: (d) => onAdminFilter(d.statu),
                      icon: Icon(Icons.more_vert, color: AppColors.ink),
                      itemBuilder: (BuildContext context) {
                        return choices.map((Choice choice) {
                          return PopupMenuItem<Choice>(
                            value: choice,
                            child: Text(choice.label(context)),
                          );
                        }).toList();
                      },
                    );
                  }
                  return IconButton(
                    onPressed: onToggleHistory,
                    icon: Icon(
                      Icons.history,
                      color:
                          historyActive ? AppColors.yesText : AppColors.muted,
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Başlıktaki küçük durum çipi (seri, puan).
class HeaderChip extends StatelessWidget {
  const HeaderChip({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppType.body(
                    fontSize: 12, fontWeight: FontWeight.w700, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Choice {
  const Choice({required this.id, required this.icon});

  final String id;
  final IconData icon;

  int get statu {
    switch (id) {
      case 'pending':
        return Statu.statusPending;
      case 'approved':
        return Statu.statusOk;
      case 'rejected':
        return Statu.statusDenied;
      case 'completed':
        return Statu.statusComplete;
      case 'pendingAdmin':
        return Statu.statusPendingAdminReview;
      case 'rejectedAdmin':
        return Statu.statusRejectedByAdmin;
      case 'live':
      default:
        return Statu.statusLive;
    }
  }

  String label(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    switch (id) {
      case 'live':
        return l10n.adminFilterLive;
      case 'pending':
        return l10n.adminFilterPending;
      case 'approved':
        return l10n.adminFilterApproved;
      case 'rejected':
        return l10n.adminFilterRejected;
      case 'completed':
        return l10n.adminFilterCompleted;
      case 'pendingAdmin':
        return l10n.adminFilterPendingAdminReview;
      case 'rejectedAdmin':
        return l10n.adminFilterRejectedByAdmin;
      default:
        return id;
    }
  }
}

const List<Choice> choices = <Choice>[
  Choice(id: 'live', icon: Icons.directions_bike),
  Choice(id: 'pending', icon: Icons.directions_bike),
  Choice(id: 'approved', icon: Icons.directions_boat),
  Choice(id: 'rejected', icon: Icons.directions_bus),
  Choice(id: 'completed', icon: Icons.directions_railway),
  Choice(id: 'pendingAdmin', icon: Icons.pending_actions),
  Choice(id: 'rejectedAdmin', icon: Icons.block),
];
