import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/model/chatModel.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/state/authState.dart';
import 'package:toldya/state/chats/chatState.dart';
import 'package:toldya/widgets/customWidgets.dart';
import 'package:toldya/widgets/keyboard_aware_bar.dart';
import 'package:toldya/widgets/newWidget/customUrlText.dart';
import 'package:provider/provider.dart';

class ChatScreenPage extends StatefulWidget {
  ChatScreenPage({Key? key, this.userProfileId}) : super(key: key);

  final String? userProfileId;

  _ChatScreenPageState createState() => _ChatScreenPageState();
}

class _ChatScreenPageState extends State<ChatScreenPage> {
  final messageController = TextEditingController();
  late String senderId;
  late String userImage;
  late ChatState state;
  late ScrollController _controller;
  late GlobalKey<ScaffoldState> _scaffoldKey;
  bool _isSendingMessage = false;

  @override
  void dispose() {
    messageController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _scaffoldKey = GlobalKey<ScaffoldState>();
    _controller = ScrollController();
    final chatState = Provider.of<ChatState>(context, listen: false);
    final authState = Provider.of<AuthState>(context, listen: false);
    state = chatState;
    chatState.setIsChatScreenOpen = true;
    senderId = authState.userId ?? '';
    userImage = authState.userModel?.profilePic ?? '';
    chatState.databaseInit(chatState.chatUser?.userId ?? '', authState.userId ?? '');
    chatState.getchatDetailAsync();
  }

  Widget _chatScreenBody() {
    final state = Provider.of<ChatState>(context);
    if ((state.messageList?.length ?? 0) == 0) {
      return Center(
        child: Text(
          'No message found',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _controller,
      shrinkWrap: true,
      reverse: true,
      physics: BouncingScrollPhysics(),
      itemCount: (state.messageList ?? []).length,
      itemBuilder: (context, index) => chatMessage((state.messageList ?? [])[index]),
    );
  }

  Widget chatMessage(ChatMessage message) {
    if (senderId == null) {
      return Container();
    }
    if (message.senderId == senderId)
      return _message(message, true);
    else
      return _message(message, false);
  }

  Widget _message(ChatMessage chat, bool myMessage) {
    return Column(
      crossAxisAlignment:
          myMessage ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisAlignment:
          myMessage ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            SizedBox(
              width: 15,
            ),
            myMessage
                ? SizedBox()
                : SizedBox(
                    width: 36,
                    height: 36,
                    child: customProfileImage(
                      context,
                      userImage.isEmpty ? null : userImage,
                      userId: state.chatUser?.userId,
                      height: 36,
                    ),
                  ),
            Expanded(
              child: Container(
                alignment:
                    myMessage ? Alignment.centerRight : Alignment.centerLeft,
                margin: EdgeInsets.only(
                  right: myMessage ? 10 : (fullWidth(context) / 4),
                  top: 20,
                  left: myMessage ? (fullWidth(context) / 4) : 10,
                ),
                child: Stack(
                  children: <Widget>[
                    Container(
                      padding: EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: getBorder(myMessage),
                        color: myMessage
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.surface,
                      ),
                      child: UrlText(
                        text: chat.message,
                        style: TextStyle(
                          fontSize: 16,
                          color: myMessage
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                        urlStyle: TextStyle(
                          fontSize: 16,
                          color: myMessage
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      left: 0,
                      child: InkWell(
                        borderRadius: getBorder(myMessage),
                        onLongPress: () {
                          var text = ClipboardData(text: chat.message);
                          Clipboard.setData(text);
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: Theme.of(context).colorScheme.surface,
                              content: Text(
                                'Message copied',
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.onSurface),
                              ),
                            ),
                          );
                        },
                        child: SizedBox(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.only(right: 10, left: 10),
          child: Text(
            getChatTime(chat.createdAt),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12) ?? TextStyle(fontSize: 12),
          ),
        )
      ],
    );
  }

  BorderRadius getBorder(bool myMessage) {
    return BorderRadius.only(
      topLeft: Radius.circular(20),
      topRight: Radius.circular(20),
      bottomRight: myMessage ? Radius.circular(0) : Radius.circular(20),
      bottomLeft: myMessage ? Radius.circular(20) : Radius.circular(0),
    );
  }

  Widget _bottomEntryField() {
    return KeyboardAwareBar(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
          Divider(
            thickness: 0,
            height: 1,
          ),
          TextField(
            onSubmitted: (val) async {
              submitMessage();
            },
            controller: messageController,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 16,
            ),
            decoration: InputDecoration(
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 10, vertical: 13),
              alignLabelWithHint: true,
              hintText: AppLocalizations.of(context)!.writeMessageHint,
              hintStyle: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                fontSize: 16,
              ),
              suffixIcon: IconButton(
                icon: _isSendingMessage
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    : Icon(Icons.send, color: Theme.of(context).colorScheme.primary),
                onPressed: _isSendingMessage ? null : submitMessage,
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  /// Cleanup when leaving chat: state-holding screen. Run on both AppBar back and system back (PopScope), then pop.
  void _onPopInvoked(bool didPop, dynamic result) {
    if (didPop) return;
    state.setIsChatScreenOpen = false;
    state.onChatScreenClosed();
    if (Navigator.canPop(context)) Navigator.of(context).pop();
  }

  void _onBackPressed() {
    state.setIsChatScreenOpen = false;
    state.onChatScreenClosed();
    if (Navigator.canPop(context)) Navigator.of(context).pop();
  }

  void submitMessage() async {
    var authstate = Provider.of<AuthState>(context, listen: false);
    if (messageController.text.isEmpty) return;

    ChatMessage message = ChatMessage(
        message: messageController.text,
        createdAt: DateTime.now().toUtc().toString(),
        senderId: authstate.userModel?.userId ?? '',
        receiverId: state.chatUser?.userId ?? '',
        seen: false,
        timeStamp: DateTime.now().toUtc().millisecondsSinceEpoch.toString(),
        senderName: authstate.user?.displayName ?? '');
    UserModel myUser = UserModel(
        displayName: authstate.userModel?.displayName,
        userId: authstate.userModel?.userId,
        userName: authstate.userModel?.userName,
        profilePic: authstate.userModel?.profilePic);
    UserModel secondUser = UserModel(
      displayName: state.chatUser?.displayName,
      userId: state.chatUser?.userId,
      userName: state.chatUser?.userName,
      profilePic: state.chatUser?.profilePic,
    );

    setState(() => _isSendingMessage = true);
    try {
      await state.onMessageSubmitted(message, myUser: myUser, secondUser: secondUser);
      messageController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.messageSent)),
        );
      }
      if (mounted && (state.messageList?.length ?? 0) > 1 && _controller.offset > 0) {
        _controller.animateTo(0.0, curve: Curves.easeOut, duration: const Duration(milliseconds: 300));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.messageSendFailed),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingMessage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    state = Provider.of<ChatState>(context, listen: false);
    userImage = state.chatUser?.profilePic ?? '';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: Scaffold(
        key: _scaffoldKey,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(Icons.arrow_back),
            onPressed: _onBackPressed,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              UrlText(
                text: state.chatUser.displayName,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
              Text(
                state.chatUser?.userName ?? '',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                    fontSize: 15),
              )
            ],
          ),
          iconTheme: IconThemeData(color: Theme.of(context).colorScheme.primary),
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          actions: <Widget>[
            IconButton(
                icon: Icon(Icons.info, color: AppColor.primary),
                onPressed: () {
                  Navigator.pushNamed(context, '/ConversationInformation');
                })
          ],
        ),
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 50),
                  child: _chatScreenBody(),
                ),
              ),
              _bottomEntryField()
            ],
          ),
        ),
      ),
    );
  }
}
