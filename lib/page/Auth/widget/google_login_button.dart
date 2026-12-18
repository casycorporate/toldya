import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:toldya/widgets/newWidget/custom_loader.dart';
import 'package:toldya/widgets/newWidget/ripple_button.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class GoogleLoginButton extends StatelessWidget {
  const GoogleLoginButton({super.key, required this.loader, this.loginCallback});
  final CustomLoader loader;
  final Function? loginCallback;
  void _googleLogin(BuildContext context) {
    var state = Provider.of<AuthState>(context, listen: false);
    loader.showLoader(context);
    state.handleGoogleSignIn().then((status) {
      loader.hideLoader();
      if (!context.mounted) return;
      if (state.user != null) {
        if (Navigator.canPop(context)) Navigator.pop(context);
        loginCallback?.call();
      } else {
        cprint('Unable to login', errorIn: '_googleLoginButton');
      }
    }).catchError((Object error, StackTrace stackTrace) {
      loader.hideLoader();
      cprint(error, errorIn: '_googleLogin');
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context)!;
      String message = l10n.googleSignInFailed;
      if (error is FirebaseAuthException) {
        message = localizedFirebaseAuthError(l10n, error);
      } else if (error is GoogleSignInException) {
        if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
            error.code == GoogleSignInExceptionCode.providerConfigurationError) {
          message = l10n.googleSignInNotConfigured;
        }
      } else if (error is PlatformException) {
        if (error.code == 'sign_in_failed' && error.message?.contains('10') == true) {
          message = l10n.googleSignInNotConfigured;
        }
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: AppColors.danger),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = AppColors.surface;
    const textColor = AppColors.ink;
    return RippleButton(
      onPressed: () => _googleLogin(context),
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(
            color: AppColors.ruleStrong,
            width: 1,
          ),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Image.asset(
              'assets/images/google_logo.png',
              height: 22,
              width: 22,
            ),
            SizedBox(width: 12),
            Text(
              AppLocalizations.of(context)!.googleSignInButton,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
