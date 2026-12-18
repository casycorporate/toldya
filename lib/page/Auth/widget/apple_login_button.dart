import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:toldya/widgets/newWidget/custom_loader.dart';
import 'package:toldya/widgets/newWidget/ripple_button.dart';

class AppleLoginButton extends StatelessWidget {
  const AppleLoginButton({
    super.key,
    required this.loader,
    this.loginCallback,
  });

  final CustomLoader loader;
  final Function? loginCallback;

  void _appleLogin(BuildContext context) {
    final state = Provider.of<AuthState>(context, listen: false);
    loader.showLoader(context);

    state.handleAppleSignIn().then((_) {
      loader.hideLoader();
      if (!context.mounted) return;
      if (state.user != null) {
        if (Navigator.canPop(context)) Navigator.pop(context);
        loginCallback?.call();
      } else {
        cprint('Unable to login', errorIn: '_appleLoginButton');
      }
    }).catchError((Object error, StackTrace stackTrace) {
      loader.hideLoader();
      cprint(error, errorIn: '_appleLogin');
      if (!context.mounted) return;

      final l10n = AppLocalizations.of(context)!;
      String message = l10n.appleSignInFailed;
      if (error is FirebaseAuthException) {
        message = localizedFirebaseAuthError(l10n, error);
      } else if (error is PlatformException) {
        if (error.code == 'sign_in_failed' && error.message?.contains('10') == true) {
          message = l10n.appleSignInNotConfigured;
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
      onPressed: () => _appleLogin(context),
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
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
            Icon(Icons.apple, size: 22, color: textColor),
            const SizedBox(width: 12),
            Text(
              AppLocalizations.of(context)!.appleSignInButton,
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

