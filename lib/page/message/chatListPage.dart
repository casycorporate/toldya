import 'package:material_ui/material_ui.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/model/chatModel.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/state/authState.dart';
import 'package:toldya/state/chats/chatState.dart';
import 'package:toldya/state/searchState.dart';
import 'package:toldya/widgets/customAppBar.dart';
import 'package:toldya/widgets/customWidgets.dart';
import 'package:toldya/widgets/newWidget/customLoader.dart';
import 'package:toldya/widgets/newWidget/emptyList.dart';
import 'package:toldya/widgets/newWidget/rippleButton.dart';
import 'package:toldya/widgets/newWidget/title_text.dart';
import 'package:provider/provider.dart';

class ChatListPage extends StatefulWidget {
  final GlobalKey<ScaffoldState>? scaffoldKey;

  const ChatListPage({Key? key, this.scaffoldKey}) : super(key: key);
  _ChatListPageState createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  @override
  void initState() {
    final chatState = Provider.of<ChatState>(context, listen: false);
    final state = Provider.of<AuthState>(context, listen: false);
    chatState.setIsChatScreenOpen = true;

    // chatState.databaseInit(state.profileUserModel.userId,state.userId);
    chatState.getUserchatList(state.user?.uid ?? '');
    super.initState();
  }

  Widget _body() {
    final state = Provider.of<ChatState>(context);
    final searchState = Provider.of<SearchState>(context, listen: false);
    if (state.chatUserList == null) {
      return Center(
        child: CustomScreenLoader(
          height: 80,
          width: 80,
          backgroundColor: Colors.transparent,
        ),
      );
    }
    final chatList = state.chatUserList ?? [];
    if (chatList.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: MockupDesign.screenPadding * 2),
        child: EmptyList(
          'No message available ',
          subTitle:
              'When someone sends you message,UserModel list\'ll show up here \n  To send message tap message button.',
        ),
      );
    }
    final userlist = searchState.userlist;
    if (userlist == null || userlist.isEmpty) {
      searchState.resetFilterList();
    }
    return ListView.separated(
        physics: BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(vertical: spacing8),
        itemCount: chatList.length,
        itemBuilder: (context, index) {
          final ul = searchState.userlist;
          final u = ul?.firstWhere(
            (x) => x.userId == chatList[index].key,
            orElse: () => UserModel(userName: "Unknown"),
          ) ?? UserModel(userName: "Unknown");
          return _userCard(u, chatList[index]);
        },
        separatorBuilder: (context, index) {
          return Divider(
            height: 0,
          );
        },
      );
  }

  Widget _userCard(UserModel model, ChatMessage lastMessage) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor,
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: MockupDesign.screenPadding, vertical: 4),
        onTap: () {
          final chatState = Provider.of<ChatState>(context, listen: false);
          final searchState = Provider.of<SearchState>(context, listen: false);
          chatState.setChatUser = model;
          final ul = searchState.userlist;
          if (ul != null && ul.any((x) => x.userId == model.userId)) {
            chatState.setChatUser = ul
                .where((x) => x.userId == model.userId)
                .first;
          }
          Navigator.pushNamed(context, '/ChatScreenPage');
        },
        leading: RippleButton(
          onPressed: () {
            Navigator.of(context).pushNamed('/ProfilePage/${model.userId}');
          },
          borderRadius: BorderRadius.circular(28),
          child: customProfileImage(context, model.profilePic, userId: model.userId, height: 56),
        ),
        title: TitleText(
          model.displayName ?? "NA",
          fontSize: 16,
          fontWeight: FontWeight.w800,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: customText(
          getLastMessage(lastMessage.message) ?? '@${model.displayName}',
          context: context,
          style: onPrimarySubTitleText.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
        ),
        trailing: lastMessage == null
            ? SizedBox.shrink()
            : Text(
                getChatTime(lastMessage.createdAt).toString(),
              ),
      ),
    );
  }

  FloatingActionButton _newMessageButton() {
    return FloatingActionButton(
      heroTag: "message",
      onPressed: () {
        Navigator.of(context).pushNamed('/NewMessagePage');
      },
      child: customIcon(
        context,
        icon: AppIcon.newMessage,
        istwitterIcon: true,
        iconColor: Theme.of(context).colorScheme.onPrimary,
        size: 25,
      ),
    );
  }

  void onSettingIconPressed() {
    Navigator.pushNamed(context, '/DirectMessagesPage');
  }

  String getLastMessage(String message) {
    if (message.isNotEmpty) {
      if (message.length > 100) {
        return message.substring(0, 80) + '...';
      }
      return message;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        scaffoldKey: widget.scaffoldKey ?? GlobalKey<ScaffoldState>(),
        title: customTitleText(
          'Messages',
        ),
        icon: AppIcon.settings,
        onActionPressed: onSettingIconPressed,
      ),
      floatingActionButton: _newMessageButton(),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _body(),
    );
  }
}
