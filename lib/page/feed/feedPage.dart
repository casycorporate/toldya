import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/enum.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/helper/topicMap.dart';
import 'package:toldya/model/feedModel.dart';
import 'package:toldya/state/appState.dart';
import 'package:toldya/state/authState.dart';
import 'package:toldya/state/feedState.dart';
import 'package:toldya/state/notificationState.dart';
import 'package:toldya/state/searchState.dart';
import 'package:toldya/widgets/customWidgets.dart';
import 'package:toldya/widgets/newWidget/customLoader.dart';
import 'package:toldya/widgets/newWidget/custom_shimmer.dart';
import 'package:toldya/widgets/newWidget/emptyList.dart';
import 'package:toldya/widgets/newWidget/empty_state_screen.dart';
import 'package:toldya/widgets/toldya/prediction_card_mockup.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class FeedPage extends StatefulWidget {
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final GlobalKey<RefreshIndicatorState>? refreshIndicatorKey;

  const FeedPage({Key? key, this.scaffoldKey, this.refreshIndicatorKey})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _FeedPage();
}

class _FeedPage extends State<FeedPage> {
  late TextEditingController textController;
  int statu = Statu.statusLive;
  static const int _kMaxTabs = 20;
  late List<ScrollController> _scrollControllers;
  late List<bool> _scrollListenerAttached;
  Timer? _idleShowBarTimer;
  static const Duration _idleShowBarDelay = Duration(seconds: 2);
  double? _lastScrollPixels;

  @override
  void initState() {
    super.initState();
    textController = TextEditingController();
    _scrollControllers = List.generate(_kMaxTabs, (_) => ScrollController());
    _scrollListenerAttached = List.filled(_kMaxTabs, false);
  }

  void _resetIdleShowBarTimer() {
    _idleShowBarTimer?.cancel();
    _idleShowBarTimer = Timer(_idleShowBarDelay, () {
      if (mounted) {
        Provider.of<AppState>(context, listen: false).setFeedBottomBarVisible = true;
      }
      _idleShowBarTimer = null;
    });
  }

  @override
  void dispose() {
    _idleShowBarTimer?.cancel();
    _idleShowBarTimer = null;
    for (final c in _scrollControllers) {
      c.dispose();
    }
    textController.dispose();
    super.dispose();
  }

  Widget _floatingActionButton(BuildContext context) {
    return FloatingActionButton(
      onPressed: () {
        Navigator.of(context).pushNamed('/CreateFeedPage/toldya');
      },
      child: customIcon(
        context,
        icon: AppIcon.fabToldya,
        istwitterIcon: true,
        iconColor: Theme.of(context).colorScheme.onPrimary,
        size: 25,
      ),
    );
  }

  // Widget _getUserAvatar(BuildContext context) {
  //   var authState = Provider.of<AuthState>(context);
  //   return Padding(
  //     padding: EdgeInsets.all(10),
  //     child: customInkWell(
  //       context: context,
  //       onPressed: () {
  //         /// Open up sidebaar drawer on user avatar tap
  //         widget.scaffoldKey.currentState.openDrawer();
  //       },
  //       child:
  //           customImage(context, authState.userModel?.profilePic, height: 30),
  //     ),
  //   );
  // }

  // @override
  // Widget build(BuildContext context) {
  //   return Scaffold(
  //     floatingActionButton: _floatingActionButton(context),
  //     backgroundColor: ToldyaColor.mystic,
  //     body: SafeArea(
  //       child: Container(
  //         height: fullHeight(context),
  //         width: fullWidth(context),
  //         child: _FeedPageBody(
  //           refreshIndicatorKey: refreshIndicatorKey,
  //           scaffoldKey: scaffoldKey,
  //         ),
  //       ),
  //     ),
  //   );
  // }
  @override
  Widget build(BuildContext context) {
    var authstate = Provider.of<AuthState>(context, listen: false);
    var searchState = Provider.of<SearchState>(context, listen: false);
    return Consumer<FeedState>(builder: (context, feedState, _) {
      final mainList = feedState.getToldyaListByTopic(
        authstate.userModel,
        searchState.getUserInBlackList(authstate.userModel),
        textController.text,
        statu,
        topic_val: topic.gundem,
      );
      // Boş ekranı sadece veri yüklendikten sonra ve gerçekten tahmin yoksa göster
      final showEmptyState = !feedState.isBusy &&
          feedState.feedlist != null &&
          mainList.isEmpty;
      if (showEmptyState) {
        return EmptyStateScreen(
          onMenuPressed: () => widget.scaffoldKey?.currentState?.openDrawer(),
          onHistoryPressed: () {
            setState(() {
              statu = statu == Statu.statusLive ? Statu.statusOk : Statu.statusLive;
            });
          },
          onFabPressed: () => Navigator.of(context).pushNamed('/CreateFeedPage/toldya'),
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
      // Feature flag: kategori tabları şimdilik kapalı (sadece akış).
      final List<String> _tabValues = [topic.gundem];
      final l10n = AppLocalizations.of(context)!;
      final _tabLabels = _tabValues.map((String val) {
        if (val == topic.gundem) return l10n.categoryFlow;
        return val;
      }).toList();
      final feedStateForScroll = Provider.of<FeedState>(context, listen: false);
      for (var i = 0; i < _tabValues.length && i < _scrollControllers.length; i++) {
        if (!_scrollListenerAttached[i]) {
          _scrollListenerAttached[i] = true;
          final c = _scrollControllers[i];
          c.addListener(() {
            if (c.hasClients &&
                feedStateForScroll.hasMoreFeed &&
                !feedStateForScroll.isLoadingMore &&
                c.position.pixels >= c.position.maxScrollExtent - 200) {
              feedStateForScroll.loadMoreFeed();
            }
            if (c.hasClients) {
              // Sadece idle timer'ı resetle; görünürlük, yukarıdaki NotificationListener tarafından yönetiliyor.
              _resetIdleShowBarTimer();
            }
          });
        }
      }
      return DefaultTabController(
      length: _tabValues.length,
      child: Scaffold(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? MockupDesign.background
            : Theme.of(context).scaffoldBackgroundColor,
        body: NotificationListener<ScrollNotification>(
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
          child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                sliver: SliverAppBar(
                  floating: true,
                  snap: true,
                centerTitle: false,
                elevation: 0,
                scrolledUnderElevation: 0,
                leading: IconButton(
                  icon: Icon(Icons.menu_rounded),
                  color: Manset.ink,
                  onPressed: () {
                    widget.scaffoldKey?.currentState?.openDrawer();
                  },
                ),
                title: Container(
                  height: 38,
                  margin: EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: Manset.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Manset.ruleStrong),
                  ),
                  child: TextField(
                    controller: textController,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(color: Manset.ink, fontSize: 15),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: AppLocalizations.of(context)!.searchHint,
                      hintStyle: TextStyle(color: Manset.muted),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 22,
                        color: Manset.muted,
                      ),
                      // Tema genelindeki dolgulu/kenarlıklı input stilini burada kapat.
                      filled: false,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      isDense: true,
                    ),
                  ),
                ),
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? MockupDesign.background
                    : Theme.of(context).scaffoldBackgroundColor,
                surfaceTintColor: Colors.transparent,
                actions: [
                  if (authstate.isbusy || authstate.userModel == null)
                    SizedBox.shrink()
                  else ...[
                    Consumer<NotificationState>(
                      builder: (context, notifState, _) {
                        final unreadCount = notifState.unreadCount;
                        final child = IconButton(
                          icon: Icon(Icons.notifications_none, color: Manset.ink, size: 24),
                          onPressed: () => Navigator.pushNamed(context, '/NotificationFeedPage'),
                          tooltip: AppLocalizations.of(context)!.notificationsTitle,
                        );
                        if (unreadCount <= 0) return child;
                        return Badge(
                          isLabelVisible: true,
                          label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                          smallSize: 8,
                          backgroundColor: Manset.no,
                          child: child,
                        );
                      },
                    ),
                    Consumer<AuthState>(
                      builder: (context, authForAdmin, _) {
                        return FutureBuilder<bool>(
                          key: ValueKey<Object?>(authForAdmin.userId),
                          future: authForAdmin.isAdminUser(),
                          builder: (context, snap) {
                            final isAdmin = snap.connectionState == ConnectionState.done &&
                                snap.hasData &&
                                snap.data == true;
                            if (isAdmin) {
                              return PopupMenuButton<Choice>(
                                onSelected: (d) {
                                  switch (d.id) {
                                    case 'pending':
                                      statu = Statu.statusPending;
                                      break;
                                    case 'approved':
                                      statu = Statu.statusOk;
                                      break;
                                    case 'rejected':
                                      statu = Statu.statusDenied;
                                      break;
                                    case 'completed':
                                      statu = Statu.statusComplete;
                                      break;
                                    case 'pendingAdmin':
                                      statu = Statu.statusPendingAdminReview;
                                      break;
                                    case 'rejectedAdmin':
                                      statu = Statu.statusRejectedByAdmin;
                                      break;
                                    case 'live':
                                    default:
                                      statu = Statu.statusLive;
                                      break;
                                  }
                                  setState(() {});
                                },
                                icon: Icon(Icons.more_vert, color: Manset.ink),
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
                              onPressed: () {
                                setState(() {
                                  statu == Statu.statusLive
                                      ? statu = Statu.statusOk
                                      : statu = Statu.statusLive;
                                });
                              },
                              icon: Icon(
                                Icons.history,
                                color: statu == Statu.statusLive
                                    ? Manset.muted
                                    : Manset.yes,
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ],
                ],
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverTabBarDelegate(
                  TabBar(
                    indicatorColor: Manset.ink,
                    indicatorWeight: 2,
                    indicatorSize: TabBarIndicatorSize.label,
                    dividerColor: Manset.rule,
                    unselectedLabelColor: Manset.muted,
                    labelColor: Manset.ink,
                    tabAlignment: TabAlignment.start,
                    unselectedLabelStyle: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    labelStyle: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    isScrollable: true,
                    labelPadding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
                    tabs: _tabLabels.map((String label) => Tab(text: label)).toList(),
                  ),
                ),
              ),
            ];
          },
          body: TabBarView(
          children: _tabValues.asMap().entries.map((entry) {
            final tabIndex = entry.key;
            final name = entry.value;
            return Consumer<FeedState>(builder: (context, state, child) {
              final topicVal = (name == topic.gundem || name == topic.favList || name == topic.followList)
                  ? name
                  : topic.getKeyFromVal(name);
              final tabList = state.getToldyaListByTopic(
                authstate.userModel,
                searchState.getUserInBlackList(authstate.userModel),
                textController.text,
                statu,
                topic_val: topicVal,
              );
              final hasData = state.feedlist != null;
              final waitingForDb = state.feedlist == null;
              final refreshing = hasData && state.isBusy;
              final hasError = state.feedError != null;
              final l10n = AppLocalizations.of(context)!;
              final scrollController = tabIndex < _scrollControllers.length
                  ? _scrollControllers[tabIndex]
                  : null;

              return RefreshIndicator(
                  color: Theme.of(context).primaryColor,
                  child: CustomScrollView(
                    key: PageStorageKey<String>(name),
                    controller: scrollController,
                    physics: BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    slivers: <Widget>[
                      SliverOverlapInjector(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                      ),
                      SliverToBoxAdapter(child: SizedBox(height: 8)),
                      if (refreshing)
                        SliverToBoxAdapter(
                          child: LinearProgressIndicator(
                            backgroundColor: MockupDesign.background,
                            valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                          ),
                        ),
                      if (hasError && tabList.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 32, horizontal: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l10n.errorTryAgain,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                                ),
                                SizedBox(height: 16),
                                TextButton.icon(
                                  onPressed: () {
                                    state.clearFeedError();
                                    state.getDataFromDatabase();
                                  },
                                  icon: Icon(Icons.refresh),
                                  label: Text(l10n.retry),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (waitingForDb)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: fullHeight(context) - 135,
                            child: FeedShimmer(),
                          ),
                        )
                      else if (tabList.isEmpty)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: fullHeight(context) - 135,
                            child: EmptyStateContent(
                              ctaLabel: l10n.addNow,
                              onCtaPressed: () => Navigator.pushNamed(context, '/CreateFeedPage'),
                            ),
                          ),
                        )
                      else
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final model = tabList[index];
                              // Manşet: kart kutusu yok; gazete sütunu gibi
                              // ince çizgiyle ayrılan haber blokları.
                              return Padding(
                                padding: EdgeInsets.symmetric(horizontal: 20),
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(color: Manset.rule, width: 1),
                                    ),
                                  ),
                                  padding: EdgeInsets.symmetric(vertical: 18),
                                  child: PredictionCardMockup(
                                    model: model,
                                    scaffoldKey: widget.scaffoldKey ?? GlobalKey<ScaffoldState>(),
                                  ),
                                ),
                              );
                            },
                            childCount: tabList.length,
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: state.isLoadingMore
                            ? Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Theme.of(context).primaryColor,
                                      ),
                                    ),
                                    SizedBox(width: 12),
                                    Text(
                                      l10n.loading,
                                      style: TextStyle(
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : (!state.hasMoreFeed && tabList.isNotEmpty)
                                ? Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Center(
                                      child: Text(
                                        l10n.endOfResults,
                                        style: TextStyle(
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  )
                                : SizedBox.shrink(),
                      ),
                    ],
                  ),
                  onRefresh: () async {
                    HapticFeedback.lightImpact();
                    var feedState = Provider.of<FeedState>(context, listen: false);
                    feedState.clearFeedError();
                    feedState.getDataFromDatabase();
                    return Future.value(true);
                  });
            });
          }).toList(),
        ), // TabBarView
      ), // NestedScrollView
    ), // NotificationListener
  ), // Scaffold
); // DefaultTabController
    });
  }
}

/// Delegate for [SliverPersistentHeader] that builds a [TabBar] (for [NestedScrollView]).
class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _SliverTabBarDelegate(this.tabBar);

  final TabBar tabBar;

  @override
  double get minExtent => 48;

  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: BoxDecoration(
        color: Manset.paper,
        border: Border(
          top: BorderSide(color: Manset.ink, width: 2),
          bottom: BorderSide(color: Manset.rule, width: 1),
        ),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _SliverTabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar;
}

class Choice {
  const Choice({required this.id, required this.icon});

  final String id;
  final IconData icon;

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

