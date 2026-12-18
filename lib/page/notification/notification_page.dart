import 'package:toldya/model/user_peg_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/model/feed_model.dart';
import 'package:toldya/model/notification_model.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:toldya/state/feed_state.dart';
import 'package:toldya/state/notification_state.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:toldya/widgets/newWidget/custom_loader.dart';
import 'package:toldya/widgets/newWidget/empty_list.dart';
import 'package:provider/provider.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key, this.scaffoldKey, this.isTabContent = false});

  /// scaffoldKey used to open sidebaar drawer
  final GlobalKey<ScaffoldState>? scaffoldKey;
  /// Alt menüde sekme olarak gösteriliyorsa sol üstte buton yok.
  final bool isTabContent;

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      var state = Provider.of<NotificationState>(context, listen: false);
      var authstate = Provider.of<AuthState>(context, listen: false);
      final userId = authstate.userId;
      if (userId.isNotEmpty) state.markAllAsSeen(userId);
      state.getDataFromDatabase(userId);
    });
  }

  void onSettingIconPressed() {
    Navigator.pushNamed(context, '/SettingsAndPrivacyPage');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        automaticallyImplyLeading: false,
        titleSpacing: widget.isTabContent ? 16 : 0,
        leading: widget.isTabContent
            ? null
            : widget.scaffoldKey != null
            ? Padding(
                padding: EdgeInsets.all(10),
                child: GestureDetector(
                  onTap: () => widget.scaffoldKey!.currentState?.openDrawer(),
                  child: customProfileImage(
                    context,
                    Provider.of<AuthState>(context).userModel?.profilePic,
                    userId: Provider.of<AuthState>(context).userModel?.userId,
                    height: 30,
                  ),
                ),
              )
            : BackButton(color: AppColors.ink),
        title: Text(
          AppLocalizations.of(context)!.notificationsTitle,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 21,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: NotificationPageBody(),
    );
  }
}

class NotificationPageBody extends StatelessWidget {
  const NotificationPageBody({super.key});

  Widget _notificationRow(BuildContext context, NotificationModel model) {
    var state = Provider.of<NotificationState>(context);
    final type = model.type ?? '';
    final isLegacyFollow = type == 'Follow' || type == 'NotificationType.Follow';
    if (isLegacyFollow) {
      return SizedBox.shrink();
    }
    // Standard payload: model.data => { type, id }. Backward compatible: toldyaKey is still present.
    final targetId = model.navId;
    return FutureBuilder<FeedModel?>(
      future: state.getToldyaDetail(targetId),
      builder: (BuildContext context, AsyncSnapshot<FeedModel?> snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          return NotificationTile(
            model: snapshot.data!,
            postId: targetId,
            notificationType: model.type,
          );
        } else if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.active) {
          return Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: CustomScreenLoader(
                height: 36,
                width: 36,
                backgroundColor: Colors.transparent,
              ),
            ),
          );
        } else {
          var authstate = Provider.of<AuthState>(context);
          state.removeNotification(authstate.userId, model.toldyaKey ?? targetId);
          return SizedBox();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    var state = Provider.of<NotificationState>(context);
    var list = state.notificationList;
    final hasError = state.notificationError != null;
    final l10n = AppLocalizations.of(context)!;
    if (hasError && list.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.errorTryAgain, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
              SizedBox(height: 16),
              TextButton.icon(
                onPressed: () {
                  state.clearNotificationError();
                  final authstate = Provider.of<AuthState>(context, listen: false);
                  state.getDataFromDatabase(authstate.userId);
                },
                icon: Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }
    if (!state.hasCompletedInitialLoad) {
      return Center(
        child: CustomScreenLoader(
          height: 80,
          width: 80,
          backgroundColor: Colors.transparent,
        ),
      );
    }
    if (list.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: MockupDesign.screenPadding * 2),
        child: EmptyList(
          l10n.notificationsEmptyTitle,
          subTitle: l10n.notificationsEmptySubtitle,
        ),
      );
    }
    return ListView.builder(
      addAutomaticKeepAlives: true,
      padding: EdgeInsets.symmetric(vertical: spacing8),
      itemBuilder: (context, index) => Padding(
        padding: EdgeInsets.symmetric(horizontal: MockupDesign.screenPadding, vertical: spacing4),
        child: _notificationRow(context, list[index]),
      ),
      itemCount: list.length,
    );
  }
}

class NotificationTile extends StatelessWidget {
  final FeedModel model;
  /// Tek kaynak: bildirim satırında tıklanınca kullanılacak id (NotificationModel.toldyaKey).
  final String postId;
  /// İsteğe bağlı: Message → ChatScreenPage; Reply → yorum metni; Mention/Like/UnLike → FeedPostDetail.
  final String? notificationType;

  const NotificationTile({
    super.key,
    required this.model,
    required this.postId,
    this.notificationType,
  });

  static const double _avatarSize = 32.0;
  static const double _overlap = 10.0; // ~30% overlap
  static const double _avatarBorderWidth = 1.0;
  static const double _heartBadgeSize = 18.0;

  Widget _buildOverlappingAvatars(
    BuildContext context,
    List<UserPegModel> list,
  ) {
    final state = Provider.of<NotificationState>(context);
    if (list.isEmpty) {
      return const SizedBox.shrink();
    }

    // Maksimum gösterilecek avatar sayısı (geri kalanı +N şeklinde)
    const maxVisible = 4;
    final totalUserCount = list.length;
    final visibleUsers = List<UserPegModel>.from(list.take(maxVisible));
    final extraCount = totalUserCount - visibleUsers.length;

    // Stack genişliği: avatarlar + opsiyonel "+N" balonu için alan
    final avatarTrackWidth =
        _avatarSize + (visibleUsers.length - 1) * (_avatarSize - _overlap);
    final extraBubbleWidth = extraCount > 0 ? 26.0 : 0.0;
    final totalWidth = avatarTrackWidth + extraBubbleWidth;

    return SizedBox(
      width: totalWidth,
      height: _avatarSize + 10,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < visibleUsers.length; i++)
            Positioned(
              left: i * (_avatarSize - _overlap),
              top: 0,
              child: _userAvatar(
                context,
                visibleUsers[i].userId,
                state,
                (name) {},
                borderColor: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
          if (extraCount > 0)
            Positioned(
              left: avatarTrackWidth - _overlap + 4,
              top: (_avatarSize - 22) / 2,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                alignment: Alignment.center,
                child: Text(
                  '+$extraCount',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          // Kalp rozeti: son avatarın sağ alt köşesine binen mini rozet
          Positioned(
            left: (visibleUsers.length - 1) * (_avatarSize - _overlap) +
                _avatarSize -
                (_heartBadgeSize * 0.65),
            bottom: -2,
            child: Container(
              width: _heartBadgeSize,
              height: _heartBadgeSize,
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.tint,
                  width: 0.5,
                ),
              ),
              child: Icon(
                Icons.favorite,
                size: 11,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _userAvatar(
    BuildContext context,
    String userId,
    NotificationState state,
    ValueChanged<String> name, {
    Color? borderColor,
  }) {
    return FutureBuilder<UserModel?>(
      future: state.getuserDetail(userId),
      builder: (BuildContext context, AsyncSnapshot<UserModel?> snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          final data = snapshot.data!;
          name(data.displayName ?? '');
          return GestureDetector(
            onTap: () {
              Navigator.of(context).pushNamed('/ProfilePage/${data.userId ?? ''}');
            },
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: borderColor ?? AppColors.rule,
                  width: _avatarBorderWidth,
                ),
              ),
              child: customProfileImage(
                context,
                data.profilePic,
                userId: data.userId,
                height: _avatarSize,
              ),
            ),
          );
        }
        return SizedBox(width: _avatarSize, height: _avatarSize);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawList = (model.likeList ?? []) + (model.unlikeList ?? []);
    final seen = <String>{};
    final list = rawList.where((x) => seen.add(x.userId)).toList();
    final length = list.length;
    final description = model.description ?? '';
    final l10n = AppLocalizations.of(context)!;

    final isMessage = notificationType == 'Message' ||
        notificationType == 'NotificationType.Message';
    final isReply = notificationType == 'Reply' || notificationType == 'NotificationType.Reply';

    final titleText = isReply
        ? '${model.user?.displayName ?? model.user?.userName ?? l10n.someone} ${l10n.notificationCommentedOnPost}'
        : l10n.votedOnYourPost(length);

    final avatarWidget = isReply && model.userId != null
        ? _buildSingleAvatar(context, model.userId!)
        : _buildOverlappingAvatars(context, list);

    return InkWell(
      onTap: () {
        if (isMessage) {
          Navigator.of(context).pushNamed('/ChatScreenPage');
          return;
        }
        if (postId.isEmpty) return;
        if (!kEnablePostDetail) {
          return;
        }
        final state = Provider.of<FeedState>(context, listen: false);
        state.getpostDetailFromDatabase(postId, model: model);
        Navigator.of(context).pushNamed('/toldya/$postId');
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: AppColors.tint,
            width: 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            avatarWidget,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titleText,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSingleAvatar(BuildContext context, String userId) {
    final state = Provider.of<NotificationState>(context);
    return SizedBox(
      width: 40,
      height: 40,
      child: FutureBuilder<UserModel?>(
        future: state.getuserDetail(userId),
        builder: (BuildContext context, AsyncSnapshot<UserModel?> snapshot) {
          if (snapshot.hasData && snapshot.data != null) {
            final data = snapshot.data!;
            return GestureDetector(
              onTap: () => Navigator.of(context).pushNamed('/ProfilePage/${data.userId ?? ""}'),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.rule, width: 1),
                ),
                child: customProfileImage(context, data.profilePic, userId: data.userId, height: 40),
              ),
            );
          }
          return SizedBox(width: 40, height: 40);
        },
      ),
    );
  }
}
