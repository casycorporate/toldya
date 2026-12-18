import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/widgets/toldya_logo.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/page/common/splash.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:toldya/widgets/newWidget/title_text.dart';

class UpdateApp extends StatefulWidget {
  const UpdateApp({super.key});

  @override
  State<UpdateApp> createState() => _UpdateAppState();
}

class _UpdateAppState extends State<UpdateApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (context) => SplashPage()));
    }
  }

  /// iOS'ta App Store, diğerlerinde Play Store. iOS bağlantısı Remote Config `iosStoreUrl`
  /// ile kod değişikliği olmadan güncellenebilir.
  String _storeUrl() {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      String remote = '';
      try {
        remote = FirebaseRemoteConfig.instance.getString('iosStoreUrl').trim();
      } catch (_) {}
      if (remote.isNotEmpty) return remote;
      if (StoreLinks.appStore.isNotEmpty) return StoreLinks.appStore;
      return StoreLinks.appStoreSearchFallback;
    }
    return StoreLinks.playStore;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Container(
        margin: EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ToldyaLogo(
              height: 80,
              fit: BoxFit.contain,
            ),
            TitleText(
              AppLocalizations.of(context)!.newUpdateAvailable,
              fontSize: 25,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 20),
            TitleText(
              AppLocalizations.of(context)!.unsupportedVersionMessage,
              fontSize: 14,
              color: AppColor.darkGrey,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 30),
            Container(
              width: fullWidth(context),
              margin: EdgeInsets.symmetric(vertical: 35),
              child: TextButton(
                style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control)),
                  backgroundColor: AppColors.ink,
                  padding: EdgeInsets.symmetric(horizontal: 30, vertical: 10),
                ),
                onPressed: () {
                  launchURL(_storeUrl());
                },
                child: TitleText(AppLocalizations.of(context)!.updateNow, color: AppColors.paper),
              ),
            )
          ],
        ),
      ),
    );
  }
}
