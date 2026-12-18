import 'package:material_ui/material_ui.dart';
import 'package:toldya/helper/theme.dart';

/// Başlık metni. Manşet kuralı: 18pt ve üstü serif (Fraunces) başlık,
/// daha küçükleri (ad, buton, satır başlığı) Inter.
class TitleText extends StatelessWidget {
  final String text;
  final double fontSize;
  final Color? color;
  final FontWeight fontWeight;
  final TextAlign textAlign;
  final TextOverflow overflow;
  const TitleText(
    this.text, {
    super.key,
    this.fontSize = 18,
    this.color,
    this.fontWeight = FontWeight.w700,
    this.textAlign = TextAlign.left,
    this.overflow = TextOverflow.visible,
  });
  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Manset.ink;
    final style = fontSize >= 18
        ? MansetType.headline(
            fontSize: fontSize, fontWeight: fontWeight, color: effectiveColor)
        : MansetType.body(
            fontSize: fontSize, fontWeight: fontWeight, color: effectiveColor);
    return Text(text, style: style, textAlign: textAlign, overflow: overflow);
  }
}
