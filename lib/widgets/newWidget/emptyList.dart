import 'package:material_ui/material_ui.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/widgets/newWidget/title_text.dart';
import '../customWidgets.dart';

class EmptyList extends StatelessWidget {
  EmptyList(this.title, {this.subTitle = ''});

  final String subTitle;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: fullHeight(context) - 135,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: NotifyText(title: title, subTitle: subTitle)
    );
  }
}

class NotifyText extends StatelessWidget {
  final String subTitle;
  final String title;
  const NotifyText({Key? key, this.subTitle = '', this.title = ''}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          TitleText(title, fontSize: 20, textAlign: TextAlign.center),
          SizedBox(
            height: 20,
          ),
          TitleText(
            subTitle,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            textAlign: TextAlign.center,
          ),
        ],
      );
  }
}