import 'dart:io';

import 'package:toldya/helper/utility.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:toldya/helper/constant.dart';

/// Top-level handler for FCM background messages (app terminated/background).
/// Must be top-level or static to be used with [FirebaseMessaging.onBackgroundMessage].
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (message.data.isNotEmpty) {
    cprint('Background message data: ${message.data}', event: 'FCM_BACKGROUND');
  }
}

/// FCM tabanlı bildirim servisi: izin, token, foreground heads-up,
/// background/terminated yönlendirme (deep linking).
class NotificationService {
  NotificationService._();

  static final NotificationService _instance = NotificationService._();
  static NotificationService get instance => _instance;

  static GlobalKey<NavigatorState>? navigatorKey;

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'Bildirimler';

  bool _initialized = false;
  String? _currentFid;
  String? _lastSavedFid;
  String? _lastSavedUid;

  /// Uygulama başlarken runApp öncesinde çağrılmalı.
  /// [navigatorKeyParam] MaterialApp'e verilen navigatorKey ile aynı olmalı.
  static Future<void> init(GlobalKey<NavigatorState>? navigatorKeyParam) async {
    navigatorKey = navigatorKeyParam;
    await instance._init();
  }

  Future<void> _init() async {
    if (_initialized) return;

    await _requestPermission();
    await _initLocalNotifications();
    _setupRegistrationHandlers();
    await _register();
    _setupForegroundHandler();
    _setupBackgroundOpenedHandler();
    _setupInitialMessageHandler();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    _initialized = true;
    cprint('NotificationService initialized', event: 'FCM_INIT');
  }

  /// Firebase bildirim izinlerini ister (iOS/Android).
  Future<bool> _requestPermission() async {
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    final granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
    cprint('FCM permission granted: $granted', event: 'FCM_PERMISSION');
    return granted;
  }

  /// İzin al (dışarıdan da çağrılabilir).
  Future<bool> requestPermission() async => _requestPermission();

  /// Bu cihazı FCM'e kaydeder ve (giriş yapılmışsa) FID'yi yalnızca sahibinin
  /// okuyabildiği `profilePrivate/{uid}/fcmFid`'e yazar.
  ///
  /// firebase_messaging 17 ile token API'si (getToken/onTokenRefresh)
  /// yerini Firebase Installation ID (FID) tabanlı register/onRegistered'a
  /// bıraktı. AndroidManifest ve Info.plist'te FID kaydı açık; bu durumda
  /// getToken() hata verir. Sunucu `profilePrivate/{uid}/fcmFid`'e `fid` hedefiyle
  /// gönderir, yalnızca eski sürümlerin yazdığı `fcmToken`'a geri düşer.
  Future<void> registerAndPersist() async {
    final fid = _currentFid;
    if (fid != null && fid.isNotEmpty) {
      await _persistFidForCurrentUser(fid);
      return;
    }
    await _register();
  }

  /// Çıkışta çağrılır (oturum kapanmadan önce): bu cihazın FID'sini [uid]
  /// profilinden siler. Aksi halde aynı cihazda sonra giriş yapan hesap,
  /// önceki kullanıcının bildirimlerini almaya devam ederdi. Profilde başka
  /// bir cihazın FID'si varsa (kullanıcı oraya da giriş yaptıysa) dokunulmaz.
  Future<void> clearFidForUser(String uid) async {
    _lastSavedUid = null;
    _lastSavedFid = null;
    final fid = _currentFid;
    if (uid.isEmpty || fid == null || fid.isEmpty) return;
    try {
      final ref = FirebaseDatabase.instance.ref().child('profilePrivate').child(uid).child('fcmFid');
      final snap = await ref.get();
      if (snap.value?.toString() == fid) {
        await ref.remove();
        cprint('FCM FID removed from profilePrivate/$uid', event: 'FCM_FID_CLEARED');
      }
    } catch (e) {
      cprint(e, errorIn: 'clearFidForUser');
    }
  }

  Future<void> _register() async {
    try {
      // Sonuç onRegistered akışından gelir.
      await _fcm.register();
    } catch (e) {
      cprint(e, errorIn: 'FCM register');
    }
  }

  void _setupRegistrationHandlers() {
    _fcm.onRegistered.listen((fid) async {
      if (fid.isEmpty) return;
      if (_currentFid != fid) {
        cprint('FCM registered (FID): $fid', event: 'FCM_REGISTERED');
      }
      _currentFid = fid;
      await _persistFidForCurrentUser(fid);
    });
    _fcm.onUnregistered.listen((fid) async {
      cprint('FCM unregistered (FID): $fid', event: 'FCM_UNREGISTERED');
      if (_currentFid == fid) _currentFid = null;
    });
  }

  Future<void> _persistFidForCurrentUser(String fid) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    // Aynı oturumda gereksiz yazmaları önle.
    if (_lastSavedUid == uid && _lastSavedFid == fid) return;

    try {
      await FirebaseDatabase.instance
          .ref()
          .child('profilePrivate')
          .child(uid)
          .update({'fcmFid': fid});
      _lastSavedUid = uid;
      _lastSavedFid = fid;
      cprint('FCM FID saved to profilePrivate/$uid', event: 'FCM_FID_SAVED');
    } catch (e) {
      cprint(e, errorIn: '_persistFidForCurrentUser');
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher_foreground');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _onLocalNotificationTapped,
    );

    if (Platform.isAndroid) {
      final channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Uygulama bildirimleri',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }
  }

  void _onLocalNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) {
      try {
        final parts = payload.split('|');
        if (parts.length >= 2) {
          final type = parts[0];
          final id = parts.length > 2 ? parts.sublist(1).join('|') : parts[1];
          handleNotificationNavigation({'type': type, 'id': id});
        }
      } catch (_) {}
    }
  }

  /// Foreground: FCM mesajı gelince heads-up yerel bildirim göster.
  void _setupForegroundHandler() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      cprint('FCM foreground message: ${message.notification?.title}',
          event: 'FCM_FOREGROUND');

      final title = message.notification?.title ?? 'Bildirim';
      final body = message.notification?.body ?? '';
      final data = message.data;

      _showHeadsUpNotification(
        title: title,
        body: body,
        payload: data.isNotEmpty ? _dataToPayload(data) : null,
      );
    });
  }

  String? _dataToPayload(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    final id = data['id']?.toString() ?? data['toldyaId']?.toString() ?? '';
    if (type.isEmpty) return null;
    return '$type|$id';
  }

  Future<void> _showHeadsUpNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Uygulama bildirimleri',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(0x7FFFFFFF),
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  /// Arka plan: Kullanıcı bildirime tıkladığında uygulama açılır ve bu tetiklenir.
  void _setupBackgroundOpenedHandler() {
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      cprint('FCM opened from background: ${message.data}', event: 'FCM_OPENED');
      if (message.data.isNotEmpty) {
        handleNotificationNavigation(message.data);
      }
    });
  }

  /// Terminated: Uygulama kapalıyken bildirimle açıldığında ilk mesajı işle.
  void _setupInitialMessageHandler() {
    _fcm.getInitialMessage().then((RemoteMessage? message) {
      if (message != null && message.data.isNotEmpty) {
        cprint('FCM initial message (terminated): ${message.data}',
            event: 'FCM_INITIAL');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          handleNotificationNavigation(message.data);
        });
      }
    });
  }

  /// Payload'taki [data] ile type/id'e göre ilgili sayfaya yönlendirir.
  /// [data]: { "type": "prediction_result" | "new_follower" | ..., "id": "..." }
  static void handleNotificationNavigation(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    final id = data['id']?.toString() ??
        data['toldyaId']?.toString() ??
        data['senderId']?.toString() ??
        '';

    final key = navigatorKey;
    if (key?.currentState == null) return;

    final navigator = key!.currentState!;

    switch (type) {
      case 'toldya':
      case 'prediction_result':
        if (id.isNotEmpty) {
          if (!kEnablePostDetail) {
            return;
          }
          navigator.pushNamed('/toldya/$id');
        }
        break;
      case 'profile':
        if (id.isNotEmpty) {
          navigator.pushNamed('/profile/$id');
        }
        break;
      case 'NotificationType.Mention':
      case 'Mention':
        if (id.isNotEmpty) {
          if (!kEnablePostDetail) {
            return;
          }
          navigator.pushNamed('/toldya/$id');
        }
        break;
      case 'NotificationType.Message':
      case 'Message':
        if (id.isNotEmpty) {
          navigator.pushNamed('/ChatScreenPage');
        }
        break;
      default:
        if (id.isNotEmpty) {
          if (!kEnablePostDetail) {
            return;
          }
          navigator.pushNamed('/toldya/$id');
        }
        break;
    }
  }
}
