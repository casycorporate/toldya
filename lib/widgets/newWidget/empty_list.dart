import 'package:material_ui/material_ui.dart';
import 'package:toldya/widgets/manset/manset.dart';
import '../custom_widgets.dart';

/// Liste boş durumu; görünüm [MansetEmptyState] ile ortak.
class EmptyList extends StatelessWidget {
  const EmptyList(this.title, {super.key, this.subTitle = ''});

  final String subTitle;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: fullHeight(context) - 135,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: NotifyText(title: title, subTitle: subTitle),
    );
  }
}

class NotifyText extends StatelessWidget {
  final String subTitle;
  final String title;
  const NotifyText({super.key, this.subTitle = '', this.title = ''});

  @override
  Widget build(BuildContext context) {
    return MansetEmptyState(title: title, subtitle: subTitle);
  }
}
