import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toldya/widgets/toldya_logo.dart';
import 'package:toldya/widgets/custom_widgets.dart';

class CustomLoader {
  static CustomLoader? _customLoader;

  CustomLoader._createObject();

  factory CustomLoader() {
    if (_customLoader != null) {
      return _customLoader!;
    } else {
      _customLoader = CustomLoader._createObject();
      return _customLoader!;
    }
  }

  //static OverlayEntry _overlayEntry;
  late OverlayState _overlayState; //= new OverlayState();
  OverlayEntry? _overlayEntry;

  void _buildLoader() {
    _overlayEntry = OverlayEntry(
      builder: (context) {
        return SizedBox(
            height: fullHeight(context),
            width: fullWidth(context),
            child: buildLoader(context));
      },
    );
  }

  void showLoader(BuildContext context) {
    _overlayState = Overlay.of(context);
    _buildLoader();
    _overlayState.insert(_overlayEntry!);
  }

  void hideLoader() {
    try {
      _overlayEntry?.remove();
      _overlayEntry = null;
    } catch (e) {
      debugPrint("Exception:: $e");
    }
  }

  CustomScreenLoader buildLoader(BuildContext context, {Color? backgroundColor}) {
    final theme = Theme.of(context);
    final bg = backgroundColor ??
        (theme.brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.75)
            : const Color(0xffa8a8a8).withValues(alpha: 0.5));
    var height = 150.0;
    return CustomScreenLoader(
      height: height,
      width: height,
      backgroundColor: bg,
    );
  }
}

class CustomScreenLoader extends StatelessWidget {
  final Color backgroundColor;
  final double height;
  final double width;
  const CustomScreenLoader({
    super.key,
    this.backgroundColor = const Color(0xfff8f8f8),
    this.height = 30,
    this.width = 30,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final indicatorColor = theme.colorScheme.primary;
    return Container(
      color: backgroundColor,
      child: Container(
        height: height,
        width: height,
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Platform.isIOS
                ? CupertinoActivityIndicator(
                    radius: 35,
                    color: indicatorColor,
                  )
                : CircularProgressIndicator(
                    strokeWidth: 2,
                    color: indicatorColor,
                    backgroundColor: isDark
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.12)
                        : null,
                  ),
            ToldyaLogo(
              height: 30,
              width: 30,
              fit: BoxFit.contain,
            )
          ],
        ),
      ),
    );
  }
}
