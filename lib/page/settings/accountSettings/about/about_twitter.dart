import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/page/settings/widgets/header_widget.dart';
import 'package:toldya/page/settings/widgets/settings_row_widget.dart';
import 'package:toldya/widgets/custom_app_bar.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:toldya/widgets/toldya_logo.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        isBackButton: true,
        title: customTitleText(
          AppLocalizations.of(context)!.aboutToldya,
        ),
      ),
      body: ListView(
        physics: BouncingScrollPhysics(),
        children: <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: ToldyaLogo(
                height: 56,
                fit: BoxFit.contain,
              ),
            ),
          ),
          HeaderWidget(
            AppLocalizations.of(context)!.helpHeader,
            secondHeader: true,
          ),
          SettingRowWidget(
            AppLocalizations.of(context)!.helpCenterTitle,
            vPadding: 0,
            showDivider: false,
            onPressed: (){
              launchURL('https://github.com/orbislas-ai/toldya/issues');
            },
          ),
          HeaderWidget(AppLocalizations.of(context)!.legal),
          SettingRowWidget(
            AppLocalizations.of(context)!.termsOfServiceTitle,
            showDivider: true,
          ),
          SettingRowWidget(
            AppLocalizations.of(context)!.privacyPolicyTitle,
            showDivider: true,
          ),
          SettingRowWidget(
            AppLocalizations.of(context)!.cookieUseTitle,
            showDivider: true,
          ),
          SettingRowWidget(
            AppLocalizations.of(context)!.legalNoticesTitle,
            showDivider: true,
            onPressed: () async {
              showLicensePage(
                context: context,
                applicationName: 'Toldya',
                applicationVersion: '1.0.0',
                useRootNavigator: true,
              );
            },
          ),
          HeaderWidget(AppLocalizations.of(context)!.developer),
          SettingRowWidget(
            "Github",
            showDivider: true,
            onPressed: (){
              launchURL("https://github.com/TheAlphamerc");
            }
          ),
          SettingRowWidget(
            "LinkidIn",
            showDivider: true,
            onPressed: (){
              launchURL("https://www.linkedin.com/in/thealphamerc/");
            }
          ),
          SettingRowWidget(
            "Twitter",
            showDivider: true,
            onPressed: (){
              launchURL("https://twitter.com/TheAlphaMerc");
            }
          ),
          SettingRowWidget(
            "Blog",
            showDivider: true,
            onPressed: (){
              launchURL("https://dev.to/thealphamerc");
            }
          ),
        ],
      ),
    );
  }
}
