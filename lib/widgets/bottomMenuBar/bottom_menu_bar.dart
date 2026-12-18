import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/state/app_state.dart';
import 'package:toldya/state/notification_state.dart';
import 'package:provider/provider.dart';

class BottomMenubar extends StatefulWidget{
  final IconData? iconData;
  final PageController? pageController;
  const BottomMenubar({super.key, this.pageController, this.iconData});
  @override
  State<BottomMenubar> createState() => _BottomMenubarState();
}
class _BottomMenubarState extends State<BottomMenubar>  with TickerProviderStateMixin{

  @override
  void initState() {
    // _controller = AnimationController(
    //   vsync:this ,
    //   duration: Duration(milliseconds: 1000),
    // );
    // animation = CurvedAnimation(
    //   parent: _controller,
    //   curve: Curves.easeIn,
    // );
    // _controller.forward();
    super.initState();
    
  }
  // @override
  // void didUpdateWidget(BottomMenubar oldWidget) {
  //   super.didUpdateWidget(oldWidget);
  //   if (oldWidget.iconData != widget.iconData) {
  //     _startAnimation();
  //   }
  // }
  // _startAnimation() {
  //   _controller = AnimationController(
  //     vsync:this ,
  //     duration: Duration(milliseconds: 1000),
  //   );
  //   animation = CurvedAnimation(
  //     parent: _controller,
  //     curve: Curves.easeIn,
  //   );
  //   _controller.forward();
  // }
  @override
  void dispose() {
    // _controller.dispose();
    super.dispose();
  }
  /// Sekme sırası HomePage._getPage ile aynı: 0 Deste, 1 Lig, 2 Bildirim, 3 Ben.
  final iconList = <IconData>[
    Icons.style_outlined,
    Icons.emoji_events_outlined,
    Icons.notifications_none_rounded,
    Icons.person_outline,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = <String>[
      l10n.bottomNavHome,
      l10n.bottomNavLeaderboard,
      l10n.bottomNavNotifications,
      l10n.bottomNavProfile,
    ];
    final state = Provider.of<AppState>(context);
    final unread = Provider.of<NotificationState>(context).unreadCount;
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: AppColors.paper,
        border: Border(top: BorderSide(color: AppColors.rule, width: 1)),
      ),
      child: Row(
        children: [
          _navIcon(context, state, 0, labels),
          _navIcon(context, state, 1, labels),
          _createButton(context),
          _navIcon(context, state, 2, labels, badge: unread),
          _navIcon(context, state, 3, labels),
        ],
      ),
    );
  }

  /// Ortadaki "+ Soru" hap butonu: yeni tahmin oluşturur.
  Widget _createButton(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Expanded(
      child: Center(
        child: Semantics(
          button: true,
          label: l10n.bottomNavCreate,
          child: Material(
            color: AppColors.ink,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => Navigator.of(context).pushNamed('/CreateFeedPage/toldya'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_rounded, size: 18, color: AppColors.paper),
                    const SizedBox(width: 4),
                    Text(l10n.bottomNavCreate,
                        style: AppType.body(
                            fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.paper)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navIcon(BuildContext context, AppState state, int index, List<String> labels,
      {int badge = 0}) {
    final isActive = state.pageIndex == index;
    final color = isActive ? AppColors.ink : AppColors.muted;
    Widget icon = Icon(iconList[index], size: 24, color: color);
    if (badge > 0) {
      icon = Badge(
        label: Text(badge > 9 ? '9+' : '$badge'),
        backgroundColor: AppColors.no,
        textColor: Colors.white,
        child: icon,
      );
    }
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        icon,
        const SizedBox(height: 2),
        Text(
          labels[index],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppType.body(
            fontSize: 11,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: color,
            height: 1.2,
          ),
        ),
      ],
    );
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => state.setpageIndex = index),
          child: SizedBox(
            height: 64,
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: content),
            ),
          ),
        ),
      ),
    );
  }
}
