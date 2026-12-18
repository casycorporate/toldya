import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tasarım: "Manşet" (2026-12). Açık kâğıt zemin, Fraunces serif başlıklar,
/// Inter gövde, ince çizgiler; renk yalnızca Evet (mavi) ve Hayır (turuncu).
/// Eski koyu tema token adları (AppColor.*Dark, MockupDesign) geriye dönük
/// uyumluluk için duruyor ama artık Manşet değerlerini taşıyor.

/// Manşet paleti — tek doğruluk kaynağı.
class Manset {
  Manset._();
  /// Zemin (kâğıt)
  static const Color paper = Color(0xFFF6F3EC);
  /// Koyu kâğıt (sayfa dışı, ikincil zemin)
  static const Color paperDeep = Color(0xFFECE7DC);
  /// Seçim paneli, giriş alanları gibi öne çıkan yüzeyler
  static const Color surface = Color(0xFFFFFFFF);
  /// Hafif ton (avatar zemini, pasif chip)
  static const Color tint = Color(0xFFE7E1D3);
  /// Mürekkep (ana metin, ana buton)
  static const Color ink = Color(0xFF1A1712);
  /// Gövde metni (ana metinden bir ton açık)
  static const Color inkSoft = Color(0xFF3D372D);
  /// İkincil metin
  static const Color muted = Color(0xFF5E574A);
  /// İnce ayırıcı çizgi
  static const Color rule = Color(0xFFD9D1BF);
  /// Belirgin çizgi / kenarlık
  static const Color ruleStrong = Color(0xFFCFC6B2);
  /// Evet
  static const Color yes = Color(0xFF1F4FD1);
  /// Hayır (dolgu)
  static const Color no = Color(0xFFC2410C);
  /// Hayır (kâğıt üstünde metin; 4.5:1 kontrast)
  static const Color noText = Color(0xFF9A330A);
  /// Uyarı etiketi zemini (ör. "İtiraz süresinde")
  static const Color warnBg = Color(0xFFFCE9DF);
  /// Başarı / yükselme (lig) — kâğıt üstünde okunur yeşil
  static const Color success = Color(0xFF2E7D32);
  /// Hata / düşme
  static const Color danger = Color(0xFFB42318);
}

/// Manşet tipografisi: başlıklar Fraunces (serif), geri kalan her şey Inter.
///
/// Kural: serif yalnızca başlıklarda ve büyük rakamlarda. Buton, etiket,
/// alan, gövde ve küçük notlar Inter. Yeni kodda doğrudan GoogleFonts veya
/// fontFamily kullanma; aşağıdaki rollerden birini seç.
class MansetType {
  MansetType._();

  /// Serif başlık (soru başlıkları, profil adı, büyük rakamlar).
  static TextStyle headline({
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.fraunces(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color ?? Manset.ink,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Gövde metni (Inter).
  static TextStyle body({
    double fontSize = 15,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color ?? Manset.inkSoft,
        height: height,
        letterSpacing: letterSpacing,
      );

  // ---- İsimli roller (tek ölçek) ----

  /// Ekran/hero başlığı: giriş ekranları, büyük boş durumlar. Serif 28.
  static TextStyle display({Color? color}) =>
      headline(fontSize: 28, fontWeight: FontWeight.w700, color: color, height: 1.15);

  /// Sayfa veya kart başlığı. Serif 20.
  static TextStyle title({Color? color, double fontSize = 20}) =>
      headline(fontSize: fontSize, fontWeight: FontWeight.w600, color: color, height: 1.25);

  /// Bölüm/satır başlığı (liste öğesi adı, ayar başlığı). Inter 15 kalın.
  static TextStyle subtitle({Color? color}) =>
      body(fontSize: 15, fontWeight: FontWeight.w600, color: color ?? Manset.ink, height: 1.3);

  /// Buton ve sekme etiketi. Inter 15 kalın.
  static TextStyle button({Color? color}) =>
      body(fontSize: 15, fontWeight: FontWeight.w700, color: color ?? Manset.ink);

  /// Küçük etiket / meta (tarih, kullanıcı adı, chip). Inter 13.
  static TextStyle label({Color? color, FontWeight fontWeight = FontWeight.w500}) =>
      body(fontSize: 13, fontWeight: fontWeight, color: color ?? Manset.muted, height: 1.3);

  /// En küçük not (yardım metni, sayaç). Inter 12.
  static TextStyle caption({Color? color}) =>
      body(fontSize: 12, fontWeight: FontWeight.w400, color: color ?? Manset.muted, height: 1.35);

  /// Gazete "üst başlığı": büyük harf, aralıklı, bölüm etiketi. Inter 11.
  static TextStyle kicker({Color? color}) => body(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: color ?? Manset.muted,
        letterSpacing: 1.1,
      );

  /// Büyük rakam (puan, oran, sayaç). Serif.
  static TextStyle numeral({double fontSize = 24, Color? color}) =>
      headline(fontSize: fontSize, fontWeight: FontWeight.w700, color: color, height: 1.1);

  /// Uygulama geneli metin teması: Inter gövde, Fraunces display/headline/title.
  static TextTheme textTheme(TextTheme base) {
    final inter = GoogleFonts.interTextTheme(base).apply(
      bodyColor: Manset.ink,
      displayColor: Manset.ink,
    );
    TextStyle? serif(TextStyle? s) => s == null
        ? null
        : GoogleFonts.fraunces(textStyle: s, color: Manset.ink);
    return inter.copyWith(
      displayLarge: serif(inter.displayLarge),
      displayMedium: serif(inter.displayMedium),
      displaySmall: serif(inter.displaySmall),
      headlineLarge: serif(inter.headlineLarge),
      headlineMedium: serif(inter.headlineMedium),
      headlineSmall: serif(inter.headlineSmall),
      titleLarge: serif(inter.titleLarge),
    );
  }
}

/// Köşe ölçeği. Yalnızca bu dört değer kullanılır.
class MansetRadius {
  MansetRadius._();
  /// Buton, giriş alanı, küçük kutu.
  static const double control = 6.0;
  /// Etiket/rozet, küçük chip.
  static const double tag = 8.0;
  /// Kart, panel, bottom sheet, diyalog.
  static const double card = 16.0;
  /// Hap (avatar halkası, sayaç, segment).
  static const double pill = 999.0;
}

/// 4'ün katı boşluk ölçeği.
const double spacing4 = 4.0;
const double spacing8 = 8.0;
const double spacing12 = 12.0;
const double spacing16 = 16.0;
const double spacing24 = 24.0;
const double spacing32 = 32.0;

/// Eski adlar; Manşet köşe ölçeğine eşlendi.
const double radiusSmall = MansetRadius.control;
const double radiusMedium = MansetRadius.tag;
const double radiusCard = MansetRadius.card;

/// Manşet gölgesizdir; eski çağrılar için boş liste.
List<BoxShadow> shadow = const <BoxShadow>[];
String get description => '';
TextStyle get onPrimaryTitleText =>
    MansetType.body(color: Manset.paper, fontWeight: FontWeight.w600);
TextStyle get onPrimarySubTitleText => MansetType.body(color: Manset.paper);
TextStyle get titleStyle => MansetType.body(
    color: Manset.ink, fontSize: 16, fontWeight: FontWeight.w700);
TextStyle get subtitleStyle => MansetType.body(
    color: Manset.muted, fontSize: 14, fontWeight: FontWeight.w600);
TextStyle get userNameStyle => MansetType.label();
TextStyle get textStyle14 => MansetType.body(
    color: Manset.muted, fontSize: 14, fontWeight: FontWeight.w600);

/// Eski "neon" vurgu adları; Manşet'te kâğıt üstünde okunur tonlara eşlendi.
class AppNeon {
  static final Color orange = Manset.no;
  static final Color cyan = Manset.yes;
  static final Color green = Manset.success;
  static final Color red = Manset.danger;
  static final Color pink = Manset.no;
  static final Color blue = Manset.yes;
}

class AppColor {
  /// Ana vurgu: Manşet'te mürekkep (turuncu kâğıt üstünde okunmuyordu).
  static final Color primary = Manset.ink;
  static final Color secondary = Manset.ink;
  static final Color darkGrey = Manset.muted;
  static final Color lightGrey = Manset.ruleStrong;
  static final Color extraLightGrey = Manset.rule;
  static final Color extraExtraLightGrey = Manset.paperDeep;
  static final Color white = Color(0xFFffffff);
  // Aşağıdaki "*Dark" adları eski koyu temadan kalma; değerleri Manşet.
  static final Color surfaceDark = Manset.paper;
  static final Color cardDark = Manset.paper;
  static final Color cardDarkBorder = Manset.rule;
  static final Color textPrimary = Manset.ink;
  static final Color textPrimaryDark = Manset.ink;
  static final Color textSecondaryDark = Manset.muted;
}

/// Koyu tema yok: Manşet açık tema tek tema. Eski çağrılar için false.
bool get useDarkTheme => false;

/// Mockup’larla uyumlu tek tip değerler (kart, boşluk, radius)
class MockupDesign {
  MockupDesign._();
  // Renkler (Manşet)
  static const Color background = Manset.paper;
  static const Color card = Manset.paper;
  static const Color cardBorder = Manset.rule;
  static const Color accentOrange = Manset.no;
  static const Color accentCyan = Manset.yes;
  static const Color accentLogoBlue = Manset.yes;
  static const Color textPrimary = Manset.ink;
  static const Color textSecondary = Manset.muted;
  // Ölçüler
  static const double cardRadius = 16.0;
  static const double cardPadding = 16.0;
  static const double screenPadding = 16.0;
  static const double avatarBorderWidth = 2.0;
  /// Manşet gölgesiz; ayrım ince çizgilerle yapılır.
  static List<BoxShadow> get cardShadow => const <BoxShadow>[];
}

class AppTheme {
  static ThemeData get apptheme => _lightTheme;

  /// Manşet açık tema.
  static final ThemeData _lightTheme = ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: Manset.paper,
    canvasColor: Manset.paper,
    primaryColor: Manset.ink,
    cardColor: Manset.paper,
    dividerColor: Manset.rule,
    unselectedWidgetColor: Manset.muted,
    dividerTheme: DividerThemeData(color: Manset.rule, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Manset.surface,
      modalBackgroundColor: Manset.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Manset.surface,
      surfaceTintColor: Colors.transparent,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Manset.paper,
      foregroundColor: Manset.ink,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: Manset.ink, size: 24),
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.fraunces(
        color: Manset.ink,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    ),
    iconTheme: IconThemeData(color: Manset.ink),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700),
      unselectedLabelStyle:
          GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
      labelColor: Manset.ink,
      unselectedLabelColor: Manset.muted,
      labelPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      indicatorColor: Manset.ink,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Manset.rule,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Manset.ink,
      foregroundColor: Manset.paper,
      elevation: 0,
      shape: CircleBorder(),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Manset.ink,
        foregroundColor: Manset.paper,
        elevation: 0,
        minimumSize: Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MansetRadius.control)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Manset.ink,
        side: BorderSide(color: Manset.ruleStrong),
        minimumSize: Size(44, 44),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MansetRadius.control)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Manset.yes,
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Manset.surface,
      hintStyle: TextStyle(color: Manset.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: Manset.ruleStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: Manset.ruleStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: Manset.ink, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Manset.paper,
      selectedColor: Manset.ink,
      side: BorderSide(color: Manset.ruleStrong),
      shape: StadiumBorder(),
      labelStyle: GoogleFonts.inter(fontSize: 13, color: Manset.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Manset.ink,
      contentTextStyle: GoogleFonts.inter(color: Manset.paper),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Manset.ink),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Manset.paper : Manset.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Manset.yes : Manset.tint),
    ),
    colorScheme: ColorScheme.light(
      primary: Manset.ink,
      onPrimary: Manset.paper,
      secondary: Manset.yes,
      onSecondary: Colors.white,
      tertiary: Manset.no,
      onTertiary: Colors.white,
      surface: Manset.paper,
      onSurface: Manset.ink,
      onSurfaceVariant: Manset.muted,
      surfaceContainerHighest: Manset.tint,
      outline: Manset.ruleStrong,
      outlineVariant: Manset.rule,
      error: Manset.danger,
      onError: Colors.white,
    ),
  );
}
