import 'package:material_ui/material_ui.dart';
import 'package:toldya/widgets/newWidget/title_text.dart';
import '../custom_widgets.dart';

class EmptyList extends StatelessWidget {
  const EmptyList(this.title, {super.key, this.subTitle = ''});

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
  const NotifyText({super.key, this.subTitle = '', this.title = ''});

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
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
            textAlign: TextAlign.center,
          ),
        ],
      );
  }
}