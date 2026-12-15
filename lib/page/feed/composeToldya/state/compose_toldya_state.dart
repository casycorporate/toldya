import 'package:material_ui/material_ui.dart';
import 'package:toldya/state/searchState.dart';

class ComposeToldyaState extends ChangeNotifier {
  static const int kToldyaMaxLength = 120;
  static const int kToldyaWarnLength = 110;

  bool showUserList = false;
  bool enableSubmitButton = false;
  bool hideUserList = false;
  String description = "";
  final usernameRegex = r'(@\w*[a-zA-Z1-9]$)';

  bool _isOverLimit = false;
  bool _isNearLimit = false;
  bool get isOverLimit => _isOverLimit;
  bool get isNearLimit => _isNearLimit;
  int get characterCount => description.length;

  bool _isScrollingDown = false;
  bool get isScrollingDown => _isScrollingDown;
  set setIsScrolllingDown(bool value) {
    _isScrollingDown = value;
    notifyListeners();
  }

  /// Display/Hide userlist on the basis of username availability in description
  /// To display userlist in compose screen two condion is required
  /// First is value of `status` should be true
  /// Second value of  `hideUserList` should be false
  bool get displayUserList {
    RegExp regExp = new RegExp(usernameRegex);
    var status = regExp.hasMatch(description);
    if (status && !hideUserList) {
      return true;
    } else {
      return false;
    }
  }

  /// Hide userlist when a  user select a username from userlist
  void onUserSelected() {
    hideUserList = true;
    notifyListeners();
  }

  /// This method will trigger every time when user writes toldya description.
  /// `hideUserList` is set to false to reset user list show flag.
  /// If description is not empty and its lenth is lesser then 280 characters
  /// then value of `enableSubmitButton` is set to true.
  ///
  /// `enableSubmitButton` is responsible to enable/disable toldya submit button
  void onDescriptionChanged(String text, SearchState searchState,
      {bool enableMentionSearch = true}) {
    description = text;
    hideUserList = false;
    _isNearLimit = text.length >= kToldyaWarnLength && text.length < kToldyaMaxLength;
    _isOverLimit = text.length > kToldyaMaxLength;

    if (text.isEmpty || text.length > kToldyaMaxLength) {
      enableSubmitButton = false;
      notifyListeners();
      return;
    }

    enableSubmitButton = true;

    if (!enableMentionSearch) {
      hideUserList = true;
      notifyListeners();
      return;
    }

    var last = text.length > 0 ? text.substring(text.length - 1, text.length) : '';

    RegExp regExp = new RegExp(usernameRegex);
    var status = regExp.hasMatch(text);
    if (status) {
      Iterable<Match> _matches = regExp.allMatches(text);
      var name = text.substring(_matches.last.start, _matches.last.end);

      if (last == "@") {
        searchState.filterByUsername("");
      } else {
        searchState.filterByUsername(name);
      }
    } else {
      hideUserList = false;
    }
    notifyListeners();
  }

  /// Sync state when initial text is set (e.g. edit mode). Updates description, limit flags, and submit button.
  void setInitialDescription(String text) {
    description = text;
    _isNearLimit = text.length >= kToldyaWarnLength && text.length < kToldyaMaxLength;
    _isOverLimit = text.length > kToldyaMaxLength;
    enableSubmitButton = text.isNotEmpty && text.length <= kToldyaMaxLength;
    notifyListeners();
  }

  /// When user select user from userlist it will add username in description
  String getDescription(String username) {
    RegExp regExp = new RegExp(usernameRegex);
    Iterable<Match> _matches = regExp.allMatches(description);
    var name = description.substring(0, _matches.last.start);
    description = '$name $username';
    return description;
  }

  // Push bildirimleri artık sunucuda (functions/notifications.js) Admin SDK ile gönderiliyor.
  // İstemciden kapatılmış legacy FCM API'sine (fcm/send + server key) istek atılmıyor.
}
