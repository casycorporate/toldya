import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/enum.dart';
import 'package:toldya/helper/network_utils.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/services/notification_service.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path/path.dart' as path;
import 'app_state.dart';
import 'package:firebase_database/firebase_database.dart' as dabase;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:toldya/helper/analytics_events.dart';
import 'package:toldya/helper/daily_bonus.dart';

/// profile/{uid} altında yalnızca Cloud Functions'ın yazdığı alanlar.
const List<String> kServerOwnedProfileFields = [
  'pegCount',
  'stashCount',
  'xp',
  'weeklyXp',
  'tier',
  'lastDailyClaimAt',
  'rank',
  'predictorScore',
  'currentStreak',
  'role',
  'isVerified',
];

/// Herkese açık `profile/{uid}` yerine yalnızca sahibinin okuyabildiği
/// `profilePrivate/{uid}` altında tutulan kişisel alanlar
/// (database.rules.json ve functions/privacy_shared.js ile aynı).
const List<String> kPrivateProfileFields = [
  'email',
  'contact',
  'dob',
  'fcmToken',
  'fcmFid',
];

class AuthState extends AppState {
  AuthStatus authStatus = AuthStatus.NOT_DETERMINED;
  bool isSignInWithGoogle = false;
  User? user;
  String userId = '';
  Future<User?>? _getCurrentUserInFlight;
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  /// google_sign_in 7+: `initialize` uygulama ömründe bir kez çağrılmalı.
  /// Android'de serverClientId google-services.json'dan, iOS'ta GIDClientID
  /// Info.plist'ten okunur.
  static Future<void>? _googleSignInInit;
  Future<void> _ensureGoogleSignInInitialized() =>
      _googleSignInInit ??= _googleSignIn.initialize();
  final FirebaseStorage _firebaseStorage = FirebaseStorage.instance;
  dabase.Query? _profileQuery;
  dabase.DatabaseReference? _mutedPostIdsRef;
  StreamSubscription<DatabaseEvent>? _profileOnValueSub;
  StreamSubscription<DatabaseEvent>? _mutedPostIdsOnValueSub;
  StreamSubscription<DatabaseEvent>? _privateProfileSub;

  /// `profilePrivate/{uid}` içeriği (e-posta, telefon, doğum tarihi).
  Map<String, dynamic> _privateProfile = const {};
  List<UserModel>? _profileUserModelList;
  UserModel? _userModel;
  bool? _isAdminCached;
  List<String> _mutedPostIds = [];

  /// Hangi profil sayfası için istek açıldı; sayfa kapanınca null yapılır, böylece geciken async cevap listeye eklenmez.
  String? _pendingProfileRequestId;
  String? _profileError;

  String? get profileError => _profileError;

  void clearProfileError() {
    _profileError = null;
    notifyListeners();
  }

  UserModel? get userModel => _userModel;

  /// Ana sayfaya geçilebilir mi?
  /// Auth e-postası doğrulanmışsa ya da RTDB profili zaten doğrulanmışsa evet.
  /// İkincisi, eski hesaplarda `emailVerified` false kalsa bile girişi kesmesin diye.
  bool get canEnterHome {
    if (authStatus != AuthStatus.LOGGED_IN || user == null) return false;
    if (user!.emailVerified) return true;
    return userModel?.isVerified == true;
  }

  /// Yönetici mi? Tek kaynak: RTDB `profile/{uid}/isAdmin` (true | 1 | "true").
  /// Normal kullanıcı / admin ayrımı rütbe (XP) ile karıştırılmaz; rütbe ayrı alan.
  Future<bool> isAdminUser({bool forceRefresh = false}) async {
    if (!forceRefresh && _isAdminCached != null) return _isAdminCached!;
    final current = FirebaseAuth.instance.currentUser;
    final uid = current?.uid;
    if (uid == null || uid.isEmpty) {
      _isAdminCached = false;
      return false;
    }
    try {
      final snap =
          await FirebaseDatabase.instance.ref('profile/$uid/isAdmin').get();
      final val = snap.value;
      final isAdmin = val == true || val == 1 || val == 'true';
      _isAdminCached = isAdmin;
      return isAdmin;
    } catch (_) {
      _isAdminCached = false;
      return false;
    }
  }

  UserModel? get profileUserModel {
    if (_profileUserModelList != null && _profileUserModelList!.isNotEmpty) {
      return _profileUserModelList!.last;
    } else {
      return null;
    }
  }

  void removeLastUser() {
    _profileUserModelList?.removeLast();
  }

  /// Profil sayfası kapanırken çağrılır (AppBar geri veya sistem geri). Listede son kullanıcı bu sayfaya aitse kaldırılır (async race önlenir).
  /// profileId null/boş = "kendi profilim" sayfası kapanıyor; dolu = başka kullanıcı profil sayfası. Liste boş kalırsa ensureProfileIsCurrentUser() ile ana ekran siyah kalmaz.
  /// State-holding screens: back (AppBar or system) should run this cleanup once, then Navigator.pop.
  void profilePageClosing(String? profileId) {
    _pendingProfileRequestId = null;
    final bool isMyProfile = profileId == null || profileId.isEmpty;
    if (_profileUserModelList != null && _profileUserModelList!.isNotEmpty) {
      final String? lastUserId = _profileUserModelList!.last.userId;
      final bool removeLast = isMyProfile
          ? (lastUserId == _userModel?.userId)
          : (lastUserId == profileId);
      if (removeLast) {
        _profileUserModelList!.removeLast();
      }
    }
    if (_profileUserModelList == null || _profileUserModelList!.isEmpty) {
      debugPrint(
          '[Profile] list empty after close, calling ensureProfileIsCurrentUser _userModel=${_userModel != null}');
      if (_userModel != null && userId.isNotEmpty) {
        ensureProfileIsCurrentUser();
      } else {
        notifyListeners();
      }
    } else if (isMyProfile &&
        _userModel != null &&
        _profileUserModelList!.last.userId != _userModel!.userId) {
      // "Kendi profilim" kapatıldı; geri dönünce Profil sekmesi kendi kullanıcıyı göstermeli.
      ensureProfileIsCurrentUser();
    } else {
      notifyListeners();
    }
  }

  /// "Kendi profilim" sekmesi görünürken profileUserModel başkasıysa (örn. alt bardan dönüldü), listeyi giriş yapan kullanıcıya çevirir.
  void ensureProfileIsCurrentUser() {
    // Startup guard: don't mutate profile stack until we actually have a signed-in user.
    if (_userModel == null || userId.isEmpty) {
      return;
    }
    if (_profileUserModelList == null ||
        _profileUserModelList!.isEmpty ||
        _profileUserModelList!.last.userId != userId) {
      _profileUserModelList = [_userModel!];
      notifyListeners();
    }
  }

  /// Logout from device
  void logoutCallback() {
    final previousUserId = userId;
    unawaited(_cancelProfileDatabaseListeners());
    authStatus = AuthStatus.NOT_LOGGED_IN;
    userId = '';
    _userModel = null;
    user = null;
    _profileUserModelList = null;
    if (isSignInWithGoogle) {
      _ensureGoogleSignInInitialized().then((_) => _googleSignIn.signOut());
      logEvent('google_logout');
    }
    // FID silme yazması oturum açıkken yapılmalı (RTDB kuralları); en çok 3 sn beklenir.
    unawaited(NotificationService.instance
        .clearFidForUser(previousUserId)
        .timeout(const Duration(seconds: 3), onTimeout: () {})
        .whenComplete(() => _firebaseAuth.signOut()));
    notifyListeners();
  }

  /// Alter select auth method, login and sign up page
  void openSignUpPage() {
    authStatus = AuthStatus.NOT_LOGGED_IN;
    userId = '';
    notifyListeners();
  }

  /// RTDB profil + mutedPostIds dinleyicileri. Abonelikler saklanır; hot restart / çıkışta iptal edilir.
  void databaseInit() {
    unawaited(_databaseInitAsync());
  }

  Future<void> _cancelProfileDatabaseListeners() async {
    Future<void> safeCancel(StreamSubscription<DatabaseEvent>? sub) async {
      if (sub == null) return;
      try {
        await sub.cancel();
      } on MissingPluginException catch (_) {
        // Hot restart veya plugin yeniden bağlanırken platform kanalı yok olabilir.
      } catch (_) {}
    }

    await safeCancel(_profileOnValueSub);
    await safeCancel(_mutedPostIdsOnValueSub);
    await safeCancel(_privateProfileSub);
    _profileOnValueSub = null;
    _mutedPostIdsOnValueSub = null;
    _privateProfileSub = null;
    _privateProfile = const {};
    _profileQuery = null;
    _mutedPostIdsRef = null;
  }

  Future<void> _databaseInitAsync() async {
    try {
      final uid = user?.uid;
      if (uid == null || uid.isEmpty) return;

      await _cancelProfileDatabaseListeners();
      if (user == null || user!.uid != uid) return;

      _profileQuery = kDatabase.child("profile").child(uid);
      _profileOnValueSub = _profileQuery!.onValue.listen(_onProfileChanged);
      _mutedPostIdsRef =
          kDatabase.child("profile").child(uid).child("mutedPostIds");
      _mutedPostIdsOnValueSub = _mutedPostIdsRef!.onValue.listen((event) {
        if (event.snapshot.value != null) {
          final list = event.snapshot.value;
          if (list is List) {
            _mutedPostIds = list.map((e) => e.toString()).toList();
          } else {
            _mutedPostIds = [];
          }
        } else {
          _mutedPostIds = [];
        }
        notifyListeners();
      });
      _privateProfileSub = kDatabase
          .child('profilePrivate')
          .child(uid)
          .onValue
          .listen((event) => _onPrivateProfileChanged(uid, event));
    } catch (error) {
      cprint(error, errorIn: 'databaseInit');
    }
  }

  void _onPrivateProfileChanged(String uid, DatabaseEvent event) {
    final v = event.snapshot.value;
    _privateProfile = v is Map ? Map<String, dynamic>.from(v) : const {};
    final m = _userModel;
    if (m != null && m.userId == uid) _applyPrivateProfile(m);

    // E-posta eksikse Auth'taki adresle tamamla (yalnızca sahibine görünür).
    final authEmail = user?.uid == uid ? user?.email?.trim() : null;
    final stored = _privateProfile['email']?.toString().trim() ?? '';
    if (stored.isEmpty && authEmail != null && authEmail.isNotEmpty) {
      kDatabase.child('profilePrivate').child(uid).update({'email': authEmail});
    }
    notifyListeners();
  }

  /// `profilePrivate`'taki kişisel alanları modele işler. Henüz taşınmamış eski
  /// kayıtta değer herkese açık profilden gelir ve korunur.
  void _applyPrivateProfile(UserModel m) {
    String? pick(String k) {
      final v = _privateProfile[k];
      if (v == null) return null;
      final s = v.toString();
      return s.trim().isEmpty ? null : s;
    }

    m.email = pick('email') ?? m.email;
    m.contact = pick('contact') ?? m.contact;
    m.dob = pick('dob') ?? m.dob;
  }

  @override
  void dispose() {
    unawaited(_cancelProfileDatabaseListeners());
    super.dispose();
  }

  bool isPostMuted(String postId) {
    if (postId.isEmpty) return false;
    return _mutedPostIds.contains(postId);
  }

  Future<void> addMutedPostId(String postId) async {
    if (postId.isEmpty || _mutedPostIds.contains(postId)) return;
    _mutedPostIds = List.from(_mutedPostIds)..add(postId);
    await _mutedPostIdsRef?.set(_mutedPostIds);
    notifyListeners();
  }

  Future<void> removeMutedPostId(String postId) async {
    if (postId.isEmpty) return;
    _mutedPostIds = List.from(_mutedPostIds)..remove(postId);
    await _mutedPostIdsRef?.set(_mutedPostIds);
    notifyListeners();
  }

  /// Verify user's credentials for login
  Future<String?> signIn(String email, String password,
      {GlobalKey<ScaffoldState>? scaffoldKey}) async {
    try {
      loading = true;
      var result = await _firebaseAuth.signInWithEmailAndPassword(
          email: email, password: password);
      user = result.user;
      authStatus = AuthStatus.LOGGED_IN;
      // if(userModel.role==null){
      //   userModel.role=AppIcon.defaultRole;
      //   createUser(userModel);
      // }
      userId = user?.uid ?? '';
      if (user != null) {
        try {
          await ensureFirebaseAuthProfileInRtdb(user!);
        } catch (e) {
          // Profil okunamazsa oturum açık kalsın; aksi halde giriş başarılı
          // görünüp Splash'taki karşılama ekranına geri düşülüyor.
          cprint(e, errorIn: 'signIn profile');
        }
      }
      loading = false;
      notifyListeners();
      return user?.uid;
    } catch (error) {
      loading = false;
      cprint(error, errorIn: 'signIn');
      kAnalytics.logLogin(loginMethod: 'email_login');
      showLocalizedFirebaseAuthSnackBar(scaffoldKey, error);
      // logoutCallback();
      return null;
    }
  }

  /// Create user from `google login`
  /// If user is new then it create a new user
  /// If user is old then it just `authenticate` user and return firebase user data
  Future<User> handleGoogleSignIn() async {
    try {
      /// Record log in firebase kAnalytics about Google login
      kAnalytics.logLogin(loginMethod: 'google_login');
      await _ensureGoogleSignInInitialized();
      final GoogleSignInAccount googleUser;
      try {
        googleUser = await _googleSignIn.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          throw Exception('Google login cancelled by user');
        }
        rethrow;
      }
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      // Firebase için idToken yeterli; 7.x'te accessToken ayrı bir yetkilendirme
      // adımı gerektiriyor ve kullanılmıyor.
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      user = (await _firebaseAuth.signInWithCredential(credential)).user;
      authStatus = AuthStatus.LOGGED_IN;
      userId = user?.uid ?? '';
      isSignInWithGoogle = true;
      if (user != null) {
        await ensureGoogleProfileInRtdb(user!);
      }
      notifyListeners();
      return user!;
    } on PlatformException catch (error) {
      user = null;
      authStatus = AuthStatus.NOT_LOGGED_IN;
      cprint(error, errorIn: 'handleGoogleSignIn');
      rethrow;
    } on Exception catch (error) {
      user = null;
      authStatus = AuthStatus.NOT_LOGGED_IN;
      cprint(error, errorIn: 'handleGoogleSignIn');
      rethrow;
    } catch (error) {
      user = null;
      authStatus = AuthStatus.NOT_LOGGED_IN;
      cprint(error, errorIn: 'handleGoogleSignIn');
      rethrow;
    }
  }

  /// RTDB'de kayıtlı profil var mı? (Lig/hayalet düğümlerinden ayırt etmek için —
  /// `functions/leagues.js` ile uyumlu: createdAt / email / displayName.)
  bool _rtdbProfileDataLooksRegistered(dynamic raw) {
    if (raw == null) return false;
    if (raw is! Map) return false;
    final m = Map<String, dynamic>.from(raw);
    bool ne(String key) {
      final v = m[key];
      if (v == null) return false;
      return v.toString().trim().isNotEmpty;
    }

    return ne('createdAt') || ne('email') || ne('displayName');
  }

  /// Google girişinden sonra RTDB profili yoksa veya yalnızca lig alanları vb. hayalet ise tam profil yazar.
  /// Auth kullanıcısı eski olsa bile veritabanı silindiyse yeniden bootstrap olur.
  Future<void> ensureGoogleProfileInRtdb(User user) async {
    final creationDiff =
        DateTime.now().difference(user.metadata.creationTime ?? DateTime.now());
    final isBrandNewAuth = creationDiff < const Duration(seconds: 15);

    final snap = await kDatabase.child('profile').child(user.uid).once();
    final raw = snap.snapshot.value;
    final needsBootstrap = !_rtdbProfileDataLooksRegistered(raw);

    if (!needsBootstrap) {
      if (!isBrandNewAuth) {
        cprint('Last login at: ${user.metadata.lastSignInTime}');
      }
      return;
    }

    final model = UserModel(
      bio: 'Edit profile to update bio',
      dob: DateTime(1950, DateTime.now().month, DateTime.now().day + 3)
          .toString(),
      location: 'Somewhere in universe',
      profilePic: user.photoURL,
      displayName: user.displayName ?? '',
      email: user.email ?? '',
      key: user.uid,
      userId: user.uid,
      contact: user.phoneNumber,
      isVerified: false,
      pegCount: AppIcon.pegCount,
      stashCount: 0,
      xp: 0,
      rank: AppIcon.defaultRank,
      predictorScore: 0,
      role: Role.defaultRole,
    );

    if (isBrandNewAuth) {
      createUser(model, newUser: true);
    } else {
      model.userName = getUserName(id: user.uid, name: model.displayName ?? '');
      model.createdAt = DateTime.now().toUtc().toString();
      createUser(model, newUser: false);
    }
  }

  /// Firebase Auth'ta var olan ama RTDB `profile/{uid}` kaydı silinmiş
  /// kullanıcıları tekrar kullanılabilir hale getirir. Özellikle eski
  /// email/password hesapları aynı e-posta ile tekrar giriş yaptığında Home
  /// ekranının boş profil yüzünden kırılmasını önler.
  Future<void> ensureFirebaseAuthProfileInRtdb(User user) async {
    final snap = await kDatabase.child('profile').child(user.uid).once();
    final raw = snap.snapshot.value;
    if (_rtdbProfileDataLooksRegistered(raw)) return;

    final email = user.email ?? '';
    final fallbackName = email.contains('@')
        ? email.split('@').first
        : (user.displayName ?? 'Toldya User');
    final displayName = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim()
        : fallbackName;

    final model = UserModel(
      bio: 'Edit profile to update bio',
      dob: DateTime(1950, DateTime.now().month, DateTime.now().day + 3)
          .toString(),
      location: 'Somewhere in universe',
      profilePic: user.photoURL ?? DefaultProfilePics.assetForUser(user.uid),
      displayName: displayName,
      email: email,
      key: user.uid,
      userId: user.uid,
      contact: user.phoneNumber,
      isVerified: user.emailVerified,
      pegCount: AppIcon.pegCount,
      stashCount: 0,
      xp: 0,
      rank: AppIcon.defaultRank,
      predictorScore: 0,
      role: Role.defaultRole,
    );
    model.userName = getUserName(id: user.uid, name: model.displayName ?? '');
    model.createdAt = DateTime.now().toUtc().toString();
    createUser(model, newUser: false);
  }

  /// Create user profile from Apple sign-in.
  Future<void> createUserFromAppleSignIn(
    User user,
    AuthorizationCredentialAppleID appleCredential,
  ) async {
    final displayName = <String?>[
      appleCredential.givenName,
      appleCredential.familyName,
    ].whereType<String>().where((e) => e.trim().isNotEmpty).join(' ').trim();

    final userEmail = appleCredential.email ?? user.email ?? '';

    var diff =
        DateTime.now().difference(user.metadata.creationTime ?? DateTime.now());
    if (diff < const Duration(seconds: 15)) {
      // Ensure firebase profile fields are populated for later use.
      if (displayName.isNotEmpty) {
        await user.updateProfile(displayName: displayName);
      }

      final model = UserModel(
        bio: 'Edit profile to update bio',
        dob: DateTime(1950, DateTime.now().month, DateTime.now().day + 3)
            .toString(),
        location: 'Somewhere in universe',
        profilePic: null,
        displayName:
            displayName.isNotEmpty ? displayName : (user.displayName ?? ''),
        email: userEmail,
        key: user.uid,
        userId: user.uid,
        contact: null,
        isVerified: false,
        pegCount: AppIcon.pegCount,
        stashCount: 0,
        xp: 0,
        rank: AppIcon.defaultRank,
        predictorScore: 0,
        role: Role.defaultRole,
      );
      createUser(model, newUser: true);
      kAnalytics.logSignUp(signUpMethod: 'apple_sign_up');
    } else {
      final snap = await kDatabase.child('profile').child(user.uid).once();
      final raw = snap.snapshot.value;
      if (_rtdbProfileDataLooksRegistered(raw)) {
        cprint('Last login at: ${user.metadata.lastSignInTime}',
            event: 'apple_login');
        return;
      }

      final restored = UserModel(
        bio: 'Edit profile to update bio',
        dob: DateTime(1950, DateTime.now().month, DateTime.now().day + 3)
            .toString(),
        location: 'Somewhere in universe',
        profilePic: null,
        displayName:
            displayName.isNotEmpty ? displayName : (user.displayName ?? ''),
        email: userEmail,
        key: user.uid,
        userId: user.uid,
        contact: null,
        isVerified: false,
        pegCount: AppIcon.pegCount,
        stashCount: 0,
        xp: 0,
        rank: AppIcon.defaultRank,
        predictorScore: 0,
        role: Role.defaultRole,
      );
      restored.userName =
          getUserName(id: user.uid, name: restored.displayName ?? '');
      restored.createdAt = DateTime.now().toUtc().toString();
      createUser(restored, newUser: false);
      cprint('Restored Apple user RTDB profile after empty/partial snapshot',
          event: 'apple_login');
    }
  }

  /// Create user from `Apple sign-in`.
  Future<User> handleAppleSignIn() async {
    try {
      kAnalytics.logLogin(loginMethod: 'apple_login');

      final rawNonce = generateNonce();
      final nonce = sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      if (appleCredential.identityToken == null) {
        throw Exception('Apple identityToken is null');
      }

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      user = (await _firebaseAuth.signInWithCredential(oauthCredential)).user;
      authStatus = AuthStatus.LOGGED_IN;
      userId = user?.uid ?? '';

      if (user != null) {
        await createUserFromAppleSignIn(user!, appleCredential);
      }

      notifyListeners();
      return user!;
    } on PlatformException catch (error) {
      user = null;
      authStatus = AuthStatus.NOT_LOGGED_IN;
      cprint(error, errorIn: 'handleAppleSignIn');
      rethrow;
    } catch (error) {
      user = null;
      authStatus = AuthStatus.NOT_LOGGED_IN;
      cprint(error, errorIn: 'handleAppleSignIn');
      rethrow;
    }
  }

  /// Create new user's profile in db
  Future<String?> signUp(UserModel userModel,
      {GlobalKey<ScaffoldState>? scaffoldKey, String? password}) async {
    try {
      loading = true;
      var result = await _firebaseAuth.createUserWithEmailAndPassword(
        email: userModel.email ?? '',
        password: password ?? '',
      );
      user = result.user!;
      authStatus = AuthStatus.LOGGED_IN;
      kAnalytics.logSignUp(signUpMethod: 'register');
      result.user!.updateProfile(
          displayName: userModel.displayName, photoURL: userModel.profilePic);

      _userModel = userModel;
      _userModel!.key = user!.uid;
      _userModel!.userId = user!.uid;
      createUser(_userModel!, newUser: true);
      return user!.uid;
    } catch (error) {
      loading = false;
      cprint(error, errorIn: 'signUp');
      showLocalizedFirebaseAuthSnackBar(scaffoldKey, error);
      return null;
    }
  }

  /// Tahmin katılımı sonrası sadece bakiye alanlarını günceller (backend zaten DB'yi güncelledi).
  void updateBalanceFromStake(int newPegCount, int newStashBalance) {
    if (_userModel != null) {
      _userModel!.pegCount = newPegCount;
      _userModel!.stashCount = newStashBalance;
      notifyListeners();
    }
  }

  /// Optimistic UI & rollback: bakiye alanlarını doğrudan günceller (submitStake anında veya geri alımda kullanılır).
  void setBalanceOptimistic(int pegCount, int stashCount) {
    if (_userModel != null) {
      _userModel!.pegCount = pegCount;
      _userModel!.stashCount = stashCount;
      notifyListeners();
    }
  }

  /// Bugün (Türkiye saatine göre) günlük bonus alınabilir mi?
  bool get canClaimDailyBonus =>
      canClaimDailyBonusAt(_userModel?.lastDailyClaimAt, DateTime.now());

  /// Günlük bonusu alır (Callable). Başarıda bakiye ve lastDailyClaimAt güncellenir.
  /// Dönüş: `ok` başarıyı, `message` kullanıcıya gösterilecek metni verir
  /// (hata mesajı ya da başarı mesajı; [context] yerelleştirilmiş yedek metin için).
  Future<({bool ok, String message})> claimDailyBonus(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable("claimDailyBonus")
          .call<Map<dynamic, dynamic>>({});
      final data = result.data;
      if (data["ok"] != true) return (ok: false, message: l10n.errorGeneric);
      if (_userModel != null) {
        _userModel!.pegCount =
            data["newBalance"] as int? ?? _userModel!.pegCount;
        _userModel!.lastDailyClaimAt = DateTime.now().toUtc().toIso8601String();
        notifyListeners();
      }
      AnalyticsEvents.dailyBonusClaimed();
      return (
        ok: true,
        message: data["message"] as String? ?? l10n.dailyBonusClaimed,
      );
    } on FirebaseFunctionsException catch (e) {
      return (ok: false, message: e.message ?? l10n.errorGeneric);
    } catch (_) {
      return (ok: false, message: l10n.errorGeneric);
    }
  }

  Future<void> _writeProfileDefaults(
      DatabaseReference profileRef, Map<String, dynamic> defaults) async {
    try {
      await profileRef.update(defaults);
    } catch (e) {
      cprint(e, errorIn: 'createUser.defaults');
    }
  }

  /// `Create` and `Update` user
  /// IF `newUser` is true new user is created
  /// Else existing user will update with new values
  void createUser(UserModel user, {bool newUser = false}) {
    final normalizedUserId = (user.userId ?? '').trim();
    if (normalizedUserId.isEmpty) {
      cprint('createUser blocked: empty userId', errorIn: 'createUser');
      return;
    }
    user.userId = normalizedUserId;
    if (newUser) {
      user.userName =
          getUserName(id: user.userId ?? '', name: user.displayName ?? '');
      kAnalytics.logEvent(name: 'create_newUser');
      user.createdAt = DateTime.now().toUtc().toString();
    }
    // Important:
    // `profile/{uid}` altında `isAdmin` gibi alanlar `UserModel` içinde olmayabilir.
    // RTDB'de `set(...)` tüm child'ları overwrite ettiği için bu alanlar silinip
    // admin flag yanlışlıkla `false`'a düşebiliyor. Bu yüzden merge/update yapıyoruz.
    final data = Map<String, dynamic>.from(user.toJson() as Map);
    // Bakiye, XP, skor ve rol sunucuya ait: istemcideki (eski olabilecek) kopya
    // sunucunun atomik artışlarını ezmesin. Güvenlik kuralları bu alanlara yalnızca
    // ilk kayıtta varsayılan değerin yazılmasına izin verir; bu yüzden ayrı bir
    // yazmada gönderilir ki reddedilirse profilin geri kalanı yine kaydedilsin.
    final defaults = <String, dynamic>{};
    for (final k in kServerOwnedProfileFields) {
      final v = data.remove(k);
      if (newUser && v != null) defaults[k] = v;
    }
    // Kişisel alanlar yalnızca sahibinin okuyabildiği profilePrivate'a yazılır;
    // herkese açık profildeki eski kopyaları (eski sürümden kalma) silinir.
    final privateData = <String, dynamic>{};
    for (final k in kPrivateProfileFields) {
      final v = data[k];
      // FCM kaydını NotificationService yazar (fcmFid); burada yalnızca temizlenir.
      if (k != 'fcmToken' && k != 'fcmFid' && v is String && v.trim().isNotEmpty) {
        privateData[k] = v;
      }
      data[k] = null;
    }
    if (privateData.isNotEmpty) {
      kDatabase.child('profilePrivate').child(normalizedUserId).update(privateData);
    }
    final profileRef = kDatabase.child('profile').child(normalizedUserId);
    profileRef.update(data);
    if (defaults.isNotEmpty) {
      _writeProfileDefaults(profileRef, defaults);
    }
    _userModel = user;
    if (_profileUserModelList != null) {
      _profileUserModelList!.last = _userModel!;
    }
    loading = false;
  }

  /// Fetch current user profile
  Future<User?> getCurrentUser() async {
    // Avoid duplicate calls during startup/rebuilds.
    final existing = _getCurrentUserInFlight;
    if (existing != null) return existing;

    final fut = () async {
      try {
        loading = true;
        logEvent('get_currentUSer');
        user = _firebaseAuth.currentUser;
        if (user != null) {
          authStatus = AuthStatus.LOGGED_IN;
          userId = user!.uid;
          try {
            await ensureFirebaseAuthProfileInRtdb(user!);
          } catch (e) {
            cprint(e, errorIn: 'getCurrentUser profile');
          }
          getProfileUser();
        } else {
          authStatus = AuthStatus.NOT_LOGGED_IN;
        }
        loading = false;
        return user;
      } catch (error) {
        loading = false;
        cprint(error, errorIn: 'getCurrentUser');
        final current = _firebaseAuth.currentUser;
        if (current != null) {
          user = current;
          userId = current.uid;
          authStatus = AuthStatus.LOGGED_IN;
        } else {
          authStatus = AuthStatus.NOT_LOGGED_IN;
        }
        return user;
      } finally {
        _getCurrentUserInFlight = null;
      }
    }();

    _getCurrentUserInFlight = fut;
    return fut;
  }

  /// Reload user to get refresh user data
  Future<void> reloadUser() async {
    if (user == null) return;
    await user!.reload();
    user = _firebaseAuth.currentUser;
    if (user != null && user!.emailVerified) {
      _userModel?.isVerified = true;
      // If user verifed his email
      // Update user in firebase realtime kDatabase
      if (_userModel != null) createUser(_userModel!);
      cprint('UserModel email verification complete');
      // Analytics'e e-posta/ad gönderilmez (kişisel veri).
      logEvent('email_verification_complete');
    }
  }

  /// Sessiz yenileme: VerifyEmailPage'in 3 saniyelik polling Timer'ı bunu çağırır.
  /// Doğrulanmadıysa dinleyici tetiklenmez (gereksiz rebuild engellenir);
  /// doğrulanırsa `true` döner ama state hâlâ değiştirilmez. Kullanıcı arayüzü
  /// önce başarı animasyonunu oynatır, ardından `promoteToVerifiedAndContinue`
  /// ile splash → HomePage geçişi tetiklenir.
  Future<bool> reloadAndCheckEmailVerified() async {
    try {
      final current = _firebaseAuth.currentUser;
      if (current == null) return false;
      await current.reload();
      final refreshed = _firebaseAuth.currentUser;
      if (refreshed == null) return false;
      // Pollin sırasında her zaman en taze auth referansını saklarız.
      user = refreshed;
      return refreshed.emailVerified;
    } catch (e) {
      cprint(e, errorIn: 'reloadAndCheckEmailVerified');
      return false;
    }
  }

  /// Doğrulama animasyonu tamamlandıktan sonra çağrılır:
  /// - Auth user referansı tazelenir
  /// - RTDB profili `isVerified=true` ile güncellenir
  /// - notifyListeners → SplashPage rebuild → HomePage
  Future<void> promoteToVerifiedAndContinue() async {
    try {
      final current = _firebaseAuth.currentUser;
      if (current == null) return;
      await current.reload();
      user = _firebaseAuth.currentUser;
      if (user == null || !user!.emailVerified) {
        notifyListeners();
        return;
      }
      _userModel?.isVerified = true;
      // Analytics'e e-posta/ad gönderilmez (kişisel veri).
      logEvent('email_verification_complete');
      if (_userModel != null) {
        createUser(_userModel!);
      }
      notifyListeners();
    } catch (e) {
      cprint(e, errorIn: 'promoteToVerifiedAndContinue');
      notifyListeners();
    }
  }

  ActionCodeSettings get _emailVerificationActionCodeSettings {
    return ActionCodeSettings(
      url: kEmailVerificationContinueUrl,
      // Android package fields intentionally omitted:
      // Firebase turns those links into *.page.link Dynamic Links, which can
      // show an OAuth-domain error before the user ever returns to Toldya.
      handleCodeInApp: false,
    );
  }

  ActionCodeSettings get _passwordResetActionCodeSettings {
    return ActionCodeSettings(
      url: kPasswordResetContinueUrl,
      handleCodeInApp: false,
    );
  }

  Future<void> _sendEmailVerificationWithToldyaContinueUrl(
      User currentUser) async {
    try {
      await currentUser
          .sendEmailVerification(_emailVerificationActionCodeSettings);
    } on FirebaseAuthException catch (e) {
      // Firebase Console'da continue URL domain'i henüz whitelist edilmediyse
      // kullanıcıyı bloklamamak için varsayılan doğrulama linkine düş.
      if (e.code == 'unauthorized-continue-uri' ||
          e.code == 'invalid-continue-uri') {
        await currentUser.sendEmailVerification();
      } else {
        rethrow;
      }
    }
  }

  /// Send email verification link to email2
  Future<void> sendEmailVerification(
      GlobalKey<ScaffoldState> scaffoldKey) async {
    final currentUser = _firebaseAuth.currentUser;
    if (currentUser == null) return;
    _sendEmailVerificationWithToldyaContinueUrl(currentUser).then((_) {
      // Analytics'e e-posta/ad gönderilmez (kişisel veri).
      logEvent('email_verifcation_sent');
      final ctx = scaffoldKey.currentContext;
      if (ctx != null && ctx.mounted) {
        customSnackBar(
            scaffoldKey, AppLocalizations.of(ctx)!.emailVerificationSent);
      }
    }).catchError((error) {
      cprint((error as dynamic).message, errorIn: 'sendEmailVerification');
      // Analytics'e e-posta/ad gönderilmez (kişisel veri).
      logEvent('email_verifcation_block');
      showLocalizedFirebaseAuthSnackBar(scaffoldKey, error);
    });
  }

  /// SnackBar göstermeden doğrulama bağlantısını yeniden gönderir
  /// (VerifyEmailPage açılışında otomatik tetiklemek için kullanılır).
  /// Hata fırlatır; çağıran taraf 60s spam koruma sayacını ona göre yönetir.
  Future<void> sendEmailVerificationSilent() async {
    final currentUser = _firebaseAuth.currentUser;
    if (currentUser == null) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    if (currentUser.emailVerified) return;
    await _sendEmailVerificationWithToldyaContinueUrl(currentUser);
    // Analytics'e e-posta/ad gönderilmez (kişisel veri).
    logEvent('email_verifcation_sent');
  }

  /// Check if user's email is verified
  Future<bool> emailVerified() async {
    User? currentUser = _firebaseAuth.currentUser;
    return currentUser?.emailVerified ?? false;
  }

  /// Send password reset link to email
  Future<bool> forgetPassword(String email,
      {GlobalKey<ScaffoldState>? scaffoldKey}) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(
        email: email.trim().toLowerCase(),
        actionCodeSettings: _passwordResetActionCodeSettings,
      );
      final ctx = scaffoldKey?.currentContext;
      if (scaffoldKey != null && ctx != null && ctx.mounted) {
        customSnackBar(
            scaffoldKey, AppLocalizations.of(ctx)!.resetPasswordSent);
      }
      logEvent('forgot+password');
      return true;
    } catch (error) {
      cprint(error, errorIn: 'forgetPassword');
      showLocalizedFirebaseAuthSnackBar(scaffoldKey, error);
      return false;
    }
  }

  /// `Update user` profile
  Future<void> updateUserProfileOld(
      UserModel userModel, GlobalKey<ScaffoldState> scaffoldKey,
      {File? image, File? bannerImage}) async {
    try {
      if (image == null && bannerImage == null) {
        createUser(userModel);
      } else {
        /// upload profile image if not null
        if (image != null) {
          /// get image storage path from server
          userModel.profilePic = await _uploadFileToStorage(image,
              'user/profile/${userModel.userName}/${path.basename(image.path)}');
          // print(fileURL);
          var name = userModel.displayName ?? user?.displayName ?? '';
          _firebaseAuth.currentUser?.updateProfile(
              displayName: name, photoURL: userModel.profilePic);
        }

        /// upload banner image if not null
        if (bannerImage != null) {
          /// get banner storage path from server
          userModel.bannerImage = await _uploadFileToStorage(bannerImage,
              'user/profile/${userModel.userName}/${path.basename(bannerImage.path)}');
        }

        createUser(userModel);
      }

      logEvent('update_user');
      final ctx = scaffoldKey.currentContext;
      if (ctx != null && ctx.mounted) {
        customSnackBar(scaffoldKey, AppLocalizations.of(ctx)!.changesSaved);
      }
    } catch (error) {
      cprint(error, errorIn: 'updateUserProfile');
    }
  }

  /// `Update user` profile
  Future<void> updateUserProfile(
      UserModel userModel, GlobalKey<ScaffoldState> scaffoldKey,
      {String? image, String? bannerImage, String? successMessage}) async {
    try {
      if (image == null && bannerImage == null) {
        createUser(userModel);
      } else {
        /// upload profile image if not null
        if (image != null) {
          /// get image storage path from server
          userModel.profilePic = image;
          // print(fileURL);
          var name = userModel.displayName ?? user?.displayName ?? '';
          _firebaseAuth.currentUser?.updateProfile(
              displayName: name, photoURL: userModel.profilePic);
        }

        /// upload banner image if not null
        if (bannerImage != null) {
          /// get banner storage path from server
          userModel.bannerImage = bannerImage;
        }

        createUser(userModel);
      }

      logEvent('update_user');
      final ctx = scaffoldKey.currentContext;
      if (ctx != null && ctx.mounted) {
        customSnackBar(scaffoldKey,
            successMessage ?? AppLocalizations.of(ctx)!.changesSaved);
      }
    } catch (error) {
      cprint(error, errorIn: 'updateUserProfile');
    }
  }

  Future<String> _uploadFileToStorage(File file, path) async {
    var task = _firebaseStorage.ref().child(path);
    var status = await task.putFile(file);
    debugPrint(status.state.toString());

    /// get file storage path from server
    return await task.getDownloadURL();
  }

  /// `Fetch` user `detail` whoose userId is passed
  Future<UserModel?> getuserDetail(String userId) async {
    var snapshot = await kDatabase.child('profile').child(userId).once();
    if (snapshot.snapshot.value != null) {
      var map = snapshot.snapshot.value;
      var profileUser =
          UserModel.fromJson(Map<String, dynamic>.from(map as Map));
      profileUser.key = snapshot.snapshot.key;
      return profileUser;
    } else {
      return null;
    }
  }

  /// RTDB'de yalnızca lig alanları veya eksik şema ile kalmış profilleri Auth + varsayılanlarla tamamlar.
  void _ensureProfileCompleteness() {
    final u = user;
    final m = _userModel;
    if (u == null || m == null) return;

    final patch = <String, dynamic>{};

    // E-posta herkese açık profile yazılmaz; eksikse _onPrivateProfileChanged
    // profilePrivate'a tamamlar.

    final authName = u.displayName;
    if ((m.displayName == null || m.displayName!.trim().isEmpty) &&
        authName != null &&
        authName.trim().isNotEmpty) {
      patch['displayName'] = authName.trim();
      m.displayName = authName.trim();
    }

    if (m.bio == null || m.bio!.trim().isEmpty) {
      const defaultBio = 'Edit profile to update bio';
      patch['bio'] = defaultBio;
      m.bio = defaultBio;
    }

    if (m.userId == null || m.userId!.trim().isEmpty) {
      m.userId = u.uid;
      patch['userId'] = u.uid;
    }

    if (m.userName == null || m.userName!.trim().isEmpty) {
      final un = getUserName(id: m.userId ?? u.uid, name: m.displayName ?? '');
      patch['userName'] = un;
      m.userName = un;
    }

    if (m.createdAt == null || m.createdAt!.trim().isEmpty) {
      final ca = DateTime.now().toUtc().toString();
      patch['createdAt'] = ca;
      m.createdAt = ca;
    }

    if (m.pegCount == null) {
      patch['pegCount'] = AppIcon.pegCount;
      m.pegCount = AppIcon.pegCount;
    }
    if (m.stashCount == null) {
      patch['stashCount'] = 0;
      m.stashCount = 0;
    }
    if (m.xp == null) {
      patch['xp'] = 0;
      m.xp = 0;
    }
    if (m.rank == null) {
      patch['rank'] = AppIcon.defaultRank;
      m.rank = AppIcon.defaultRank;
    }
    if (m.predictorScore == null) {
      patch['predictorScore'] = 0;
      m.predictorScore = 0;
    }
    if (m.role == null) {
      patch['role'] = Role.defaultRole;
      m.role = Role.defaultRole;
    }

    if (patch.isEmpty) return;

    kDatabase.child('profile').child(u.uid).update(patch);
  }

  /// Fetch user profile
  /// If `userProfileId` is null then logged in user's profile will fetched.
  /// Does not clear _profileUserModelList; keeps previous data until new data or error.
  void getProfileUser({String? userProfileId}) {
    _profileError = null;
    loading = true;
    _profileUserModelList ??= [];

    userProfileId = userProfileId ?? user?.uid ?? '';
    _pendingProfileRequestId = userProfileId;
    final requestedId = userProfileId;

    runWithTimeoutAndRetry(
            () => kDatabase.child("profile").child(userProfileId!).once())
        .then((snapshot) {
      if (requestedId != _pendingProfileRequestId) return;
      if (snapshot.snapshot.value != null) {
        var map = snapshot.snapshot.value;
        if (map != null) {
          _profileUserModelList!
              .add(UserModel.fromJson(Map<String, dynamic>.from(map as Map)));
          if (user?.uid != null && userProfileId == user!.uid) {
            _userModel = _profileUserModelList!.last;
            _applyPrivateProfile(_userModel!);
            // RTDB'de doğrulanmış hesabı Auth'taki eski emailVerified=false ezmesin.
            // Aksi halde giriş başarılı olur, Splash yine doğrulama ekranında kalır.
            if (user!.emailVerified) {
              _userModel!.isVerified = true;
            }
            updateFCMToken();
            _ensureProfileCompleteness();
          }
          logEvent('get_profile');
        }
      } else if (user != null && userProfileId == user!.uid) {
        ensureFirebaseAuthProfileInRtdb(user!).then((_) {
          if (requestedId != _pendingProfileRequestId) return;
          if (_userModel != null) {
            _profileUserModelList = [_userModel!];
            updateFCMToken();
          }
          loading = false;
          notifyListeners();
        });
        return;
      }
      loading = false;
      notifyListeners();
    }).catchError((error) {
      loading = false;
      _profileError = error?.toString() ?? 'Failed to load profile';
      cprint(error, errorIn: 'getProfileUser');
      notifyListeners();
    });
  }

  /// Giriş sonrası bu cihazın FCM kaydını (FID) profile yazdırır.
  /// Kayıt NotificationService'te; aynı FID tekrar yazılmaz.
  void updateFCMToken() {
    if (user?.uid == null || user!.uid.isEmpty) return;
    unawaited(NotificationService.instance.registerAndPersist());
  }

  void addBlackList(String userId) {
    final currentUser = userModel;
    if (currentUser == null) return;
    final currentUserId = (currentUser.userId ?? '').trim();
    if (currentUserId.isEmpty) {
      cprint('addBlackList blocked: current userId empty',
          errorIn: 'addBlackList');
      return;
    }
    try {
      if (currentUser.blackList != null &&
          currentUser.blackList!.isNotEmpty &&
          currentUser.blackList!.any((id) => id == userId)) {
        /// If logged-in user `alredy follow `profile user then
        /// 1.Remove logged-in user from profile user's `follower` list
        /// 2.Remove profile user from logged-in user's `following` list
        // profileUserModel.followersList.remove(userModel.userId);

        currentUser.blackList?.removeWhere((id) => id == userId);
        cprint('user removed from blackList ', event: 'remove_blackList');
      } else {
        currentUser.blackList ??= [];
        currentUser.blackList!.add(userId);
      }
      kDatabase
          .child('profile')
          .child(currentUserId)
          .child('blackList')
          .set(currentUser.blackList);
      cprint('user added to blackList list', event: 'add_blackList');
      notifyListeners();
    } catch (error) {
      cprint(error, errorIn: 'blackList');
    }
  }

  /// Trigger when logged-in user's profile change or updated
  /// Firebase event callback for profile update
  void _onProfileChanged(DatabaseEvent event) {
    if (event.snapshot.value != null && user != null) {
      final updatedUser = UserModel.fromJson(
          Map<String, dynamic>.from(event.snapshot.value as Map));
      if (updatedUser.userId == user!.uid) {
        _applyPrivateProfile(updatedUser);
        _userModel = updatedUser;
        // Clear cached admin flag so future checks re-read profile/isAdmin.
        _isAdminCached = null;
      }
      cprint('UserModel Updated');
      notifyListeners();
    }
  }

  /// Generates a cryptographically secure random nonce, to be included in a
  /// credential request.
  String generateNonce([int length = 32]) {
    final charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)])
        .join();
  }

  /// Returns the sha256 hash of [input] in hex notation.
  String sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }
}
