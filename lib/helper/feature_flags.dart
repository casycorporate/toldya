import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Remote Config ile açılıp kapanan özellikler.
///
/// Varsayılanlar burada tutulur; Firebase konsolunda aynı anahtar
/// tanımlanmadıkça uygulama bu değerlerle çalışır.
class FeatureFlags {
  FeatureFlags._();

  /// Ücretli puan paketleri (uygulama içi satın alma).
  /// İlk dönemde uygulamada hiçbir ücret olmasın diye varsayılan kapalı.
  /// Gerçek IAP entegrasyonu ve hukuki inceleme bittikten sonra
  /// Remote Config'te `tokenPacksEnabled = true` yapılarak açılabilir.
  static const String tokenPacksEnabledKey = 'tokenPacksEnabled';

  static const Map<String, Object> defaults = {
    tokenPacksEnabledKey: false,
  };

  static Future<void> setDefaults() async {
    try {
      await FirebaseRemoteConfig.instance.setDefaults(defaults);
    } catch (e, st) {
      debugPrint('[FeatureFlags] setDefaults failed: $e\n$st');
    }
  }

  static bool get tokenPacksEnabled {
    try {
      return FirebaseRemoteConfig.instance.getBool(tokenPacksEnabledKey);
    } catch (_) {
      return false;
    }
  }
}
