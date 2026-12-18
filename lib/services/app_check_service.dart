import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// K5: App Check etkinleştirme ve token erişimi tek yerden.
///
/// Release: Android Play Integrity, iOS App Attest.
/// Debug/profile: App Check kapalı. Kayıtsız debug jetonu girişi kesmesin.
///
/// `httpsCallable`, Realtime Database ve Storage, App Check etkinse token'ı kendileri ekler.
/// Elle HTTP çağrısı yapan yerler (ör. `submitStake`) [token] kullanmalı.
class AppCheckService {
  AppCheckService._();

  /// Geliştirici cihazında release derlemeyi debug provider ile denemek için true yapın.
  static const bool forceDebugProvider = false;

  static Future<void>? _activation;
  static bool _reportedTokenFailure = false;

  /// Bir kez etkinleştirir; tekrar çağrılar aynı Future'ı döndürür.
  static Future<void> activate() => _activation ??= _activate();

  static Future<void> _activate() async {
    // Debug/profile: kayıtlı olmayan debug jetonu Auth isteğine yapışıyor ve
    // "App attestation failed" / "Too many attempts" ile girişi düşürüyor.
    // Release Play Integrity / App Attest kullanmaya devam eder.
    if (!forceDebugProvider && (kDebugMode || kProfileMode)) {
      debugPrint(
        '[AppCheck] debug/profile: skipped so an unregistered debug token cannot block login',
      );
      return;
    }
    final useDebugProvider = forceDebugProvider;
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: useDebugProvider
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: useDebugProvider
            ? const AppleDebugProvider()
            : const AppleAppAttestProvider(),
      );
      await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);
    } catch (e, st) {
      debugPrint('[AppCheck] activate failed: $e');
      _report(e, st, 'app_check_activate');
    }
  }

  /// Geçerli App Check token'ı; alınamazsa null (istek yine gönderilir, sunucu karar verir).
  static Future<String?> token() async {
    try {
      await activate();
      final t = await FirebaseAppCheck.instance.getToken();
      return (t == null || t.isEmpty) ? null : t;
    } catch (e, st) {
      debugPrint('[AppCheck] getToken failed: $e');
      // Oturum başına bir kez raporla: zorunluluk öncesi istemci tarafı hata oranını görmek için.
      if (!_reportedTokenFailure) {
        _reportedTokenFailure = true;
        _report(e, st, 'app_check_token');
      }
      return null;
    }
  }

  static void _report(Object e, StackTrace st, String reason) {
    if (kDebugMode || kIsWeb) return;
    try {
      FirebaseCrashlytics.instance.recordError(e, st, reason: reason, fatal: false);
    } catch (_) {}
  }
}
