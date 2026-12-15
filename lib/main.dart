import 'package:toldya/page/feed/composeToldya/state/compose_toldya_state.dart';
import 'package:toldya/services/app_link_service.dart';
import 'package:toldya/services/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/state/searchState.dart';
import 'package:flutter_picker/flutter_picker.dart';
import 'helper/routes.dart';
import 'state/appState.dart';
import 'package:provider/provider.dart';
import 'state/authState.dart';
import 'state/chats/chatState.dart';
import 'state/feedState.dart';
import 'package:google_fonts/google_fonts.dart';
import 'state/notificationState.dart';

/// Navigator key for FCM deep linking (NotificationService uses this).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Debug observer to log route pops (e.g. back from Profile).
class _NavObserver extends NavigatorObserver {
  @override
  void didPop(Route route, Route? previousRoute) {
    debugPrint('[Nav] didPop current=${route.settings.name} previous=${previousRoute?.settings.name}');
    super.didPop(route, previousRoute);
  }
}

Future<void> _configureFirebaseRemoteConfig() async {
  try {
    await FirebaseRemoteConfig.instance.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(minutes: 1),
        // Yerelde/cache: Firebase varsayılanı ~12 saat; debug/profile'da her açılışta sunucudan oku.
        minimumFetchInterval: (kDebugMode || kProfileMode)
            ? Duration.zero
            : const Duration(hours: 12),
      ),
    );
  } catch (e, st) {
    debugPrint('[RemoteConfig] setConfigSettings failed: $e\n$st');
  }
}

/// K9: Çökmeleri Crashlytics'e gönder. Debug derlemelerde toplama kapalı (geliştirici çökmeleri karışmasın).
void _configureCrashlytics() {
  if (kIsWeb) return;
  try {
    FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e, st) {
    debugPrint('[Crashlytics] setup failed: $e\n$st');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  _configureCrashlytics();
  await _configureFirebaseRemoteConfig();

  // Realtime Database: enable disk persistence for offline/cached data (Android/iOS only; no-op on web).
  try {
    FirebaseDatabase.instance.setPersistenceEnabled(true);
  } catch (_) {}

  // Startup optimization:
  // - runApp ASAP (render first frame)
  // - defer AppCheck/FCM/locale IO to after first frame inside MyApp.
  runApp(const MyApp(initialLocale: Locale('tr')));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.initialLocale});
  final Locale initialLocale;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _deferredInit();
    });
  }

  Future<void> _deferredInit() async {
    // App Check: do not block first frame (enforcement disabled server-side).
    try {
      const bool kForceDebugAppCheck = false;
      final bool useDebugProvider = kForceDebugAppCheck || kDebugMode || kProfileMode;
      if (useDebugProvider) {
        await FirebaseAppCheck.instance.activate(
          providerAndroid: const AndroidDebugProvider(),
          providerApple: const AppleDebugProvider(),
        );
      } else {
        await FirebaseAppCheck.instance.activate(
          providerAndroid: const AndroidPlayIntegrityProvider(),
          providerApple: const AppleAppAttestProvider(),
        );
      }
    } catch (e) {
      debugPrint('[AppCheck] activate failed: $e');
    }

    // FCM: init notification service after first frame.
    try {
      await NotificationService.init(navigatorKey);
    } catch (e) {
      debugPrint('[FCM] NotificationService init failed: $e');
    }

    // App Links (email-verified https deep links).
    try {
      await AppLinkService.init();
    } catch (e) {
      debugPrint('[AppLink] init failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>(create: (_) => AppState(initialLocale: widget.initialLocale)),
        ChangeNotifierProvider<AuthState>(create: (_) => AuthState()),
        ChangeNotifierProvider<FeedState>(create: (_) => FeedState()),
        ChangeNotifierProvider<ChatState>(create: (_) => ChatState()),
        ChangeNotifierProvider<SearchState>(create: (_) => SearchState()),
        ChangeNotifierProvider<ComposeToldyaState>(create: (_) => ComposeToldyaState()),
        ChangeNotifierProvider<NotificationState>(
            create: (_) => NotificationState()),
      ],
      child: _LocaleLoader(
        child: Consumer<AppState>(
        builder: (context, appState, _) {
          return MaterialApp(
            key: ValueKey<String>(appState.locale.languageCode),
            navigatorKey: navigatorKey,
            navigatorObservers: [_NavObserver()],
            title: 'Toldya',
            theme: AppTheme.apptheme.copyWith(
              textTheme: GoogleFonts.sawarabiMinchoTextTheme(
                Theme.of(context).textTheme,
              ),
            ),
            debugShowCheckedModeBanner: false,
            routes: Routes.route(),
            onGenerateRoute: (settings) => Routes.onGenerateRoute(settings),
            onUnknownRoute: (settings) => Routes.onUnknownRoute(settings),
            initialRoute: "SplashPage",
            // material_ui'ye geçmemiş paketler (flutter_picker, sign_in_with_apple,
            // google_sign_in...) eski Theme/MaterialLocalizations'ı okur; köprü
            // bunları uygulamanın temasıyla besler.
            // Köprü bilerek deprecated (geçici geçiş aracı); bağımlılıklar
            // material_ui'ye geçince kaldırılmalı.
            builder: (context, child) =>
                // ignore: deprecated_member_use
                MaterialUiCompatibilityBridge(child: child!),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
              PickerLocalizationsDelegate.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            locale: appState.locale,
            localeResolutionCallback: (_, __) {
              return appState.locale;
            },
          );
        },
        ),
      ),
    );
  }
}

/// Loads saved locale once from SharedPreferences. Must be a descendant of MultiProvider.
class _LocaleLoader extends StatefulWidget {
  final Widget child;

  const _LocaleLoader({required this.child});

  @override
  State<_LocaleLoader> createState() => _LocaleLoaderState();
}

class _LocaleLoaderState extends State<_LocaleLoader> {
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      Provider.of<AppState>(context, listen: false).loadLocale();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
