import 'package:toldya/helper/theme.dart';
import 'package:material_ui/material_ui.dart';

class SettingsAppBar extends StatelessWidget implements PreferredSizeWidget {
  SettingsAppBar({super.key, this.title = '', this.subtitle = ''});
  final String title, subtitle;
  final Size appBarHeight = Size.fromHeight(60.0);
  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          SizedBox(height: 5),
          Text(
            title,
            style: AppType.headline(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          Text(
            subtitle,
            style: AppType.label(),
          )
        ],
      ),
      iconTheme: const IconThemeData(color: AppColors.ink),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    );
  }

  @override
  Size get preferredSize => appBarHeight;
}
