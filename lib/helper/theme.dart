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

/// Manşet tipografisi: başlıklar Fraunces, gövde Inter.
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
  }) =>
      GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color ?? Manset.inkSoft,
        height: height,
      );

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

/// 8px grid spacing
const double spacing4 = 4.0;
const double spacing8 = 8.0;
const double spacing12 = 12.0;
const double spacing16 = 16.0;
const double spacing24 = 24.0;
const double spacing32 = 32.0;

/// Bileşen radius (8–16px)
const double radiusSmall = 8.0;
const double radiusMedium = 12.0;
const double radiusCard = 16.0;

/// Minimal gölge (flat / çok hafif depth)
List<BoxShadow> shadow = <BoxShadow>[
  BoxShadow(
    blurRadius: 6,
    offset: Offset(0, 2),
    color: Colors.black26,
    spreadRadius: 0,
  ),
];
String get description => '';
TextStyle get onPrimaryTitleText =>
    TextStyle(color: Colors.white, fontWeight: FontWeight.w600);
TextStyle get onPrimarySubTitleText => TextStyle(color: Colors.white);
BoxDecoration softDecoration = BoxDecoration(
  boxShadow: <BoxShadow>[
    BoxShadow(
      blurRadius: 8,
      offset: Offset(5, 5),
      color: Color(0xffe2e5ed),
      spreadRadius: 5,
    ),
    BoxShadow(
      blurRadius: 8,
      offset: Offset(-5, -5),
      color: Color(0xffffffff),
      spreadRadius: 5,
    ),
  ],
  color: Color(0xfff1f3f6),
);
TextStyle get titleStyle =>
    TextStyle(
        color: useDarkTheme ? AppColor.textPrimaryDark : AppColor.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.bold);
TextStyle get subtitleStyle => TextStyle(
    color: useDarkTheme ? AppColor.textSecondaryDark : AppColor.darkGrey,
    fontSize: 14,
    fontWeight: FontWeight.bold);
TextStyle get userNameStyle => TextStyle(
    color: useDarkTheme ? AppColor.textSecondaryDark : AppColor.darkGrey,
    fontSize: 12,
    fontWeight: FontWeight.bold);
TextStyle get textStyle14 => TextStyle(
    color: useDarkTheme ? AppColor.textSecondaryDark : AppColor.darkGrey,
    fontSize: 14,
    fontWeight: FontWeight.bold);

class ToldyaColor {
  /// Logo mavisi (#2563EB) – yeni Toldya logosu ile uyumlu
  static final Color logoBlue = Color(0xFF2563EB);
  static final Color logoBlueLight = Color(0xFF3B82F6);
  static final Color bondiBlue = Color.fromRGBO(0, 132, 180, 1.0);
  static final Color yesGreen = Color.fromRGBO(18, 176, 55, 1);
  static final Color okRed = Color.fromRGBO(102, 37, 17, 1);
  static final Color noRed = Color.fromRGBO(217, 4, 4, 1);
  static final Color cerulean = Color.fromRGBO(0, 172, 237, 1.0);
  static final Color spindle = Color.fromRGBO(192, 222, 237, 1.0);
  static final Color white = Color.fromRGBO(255, 255, 255, 1.0);
  static final Color black = Color.fromRGBO(0, 0, 0, 1.0);
  static final Color woodsmoke = Color.fromRGBO(20, 23, 2, 1.0);
  static final Color woodsmoke_50 = Color.fromRGBO(20, 23, 2, 0.5);
  static final Color mystic = Color.fromRGBO(230, 236, 240, 1.0);
  static final Color dodgetBlue = Color(0xfff7892b);
  static final Color dodgetBlue_50 = Color.fromRGBO(29, 162, 240, 0.5);
  static final Color paleSky = Color.fromRGBO(101, 119, 133, 1.0);
  static final Color ceriseRed = Color.fromRGBO(224, 36, 94, 1.0);
  static final Color paleSky50 = Color.fromRGBO(101, 118, 133, 0.5);
  static final Color primaryColor = Colors.yellow.shade500;
}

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

/// Koyu tema kapalı: Manşet açık tema tek tema.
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
  static ThemeData get apptheme => useDarkTheme ? _darkTheme : _lightTheme;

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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Manset.ink,
        side: BorderSide(color: Manset.ruleStrong),
        minimumSize: Size(44, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Manset.yes),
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

  static final ThemeData _darkTheme = ThemeData(
    brightness: Brightness.dark,
    primarySwatch: Colors.blue,
    scaffoldBackgroundColor: AppColor.surfaceDark,
    primaryColor: ToldyaColor.logoBlue,
    cardColor: AppColor.cardDark,
    unselectedWidgetColor: AppColor.textSecondaryDark,
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColor.cardDark,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColor.surfaceDark,
      foregroundColor: AppColor.textPrimaryDark,
      iconTheme: IconThemeData(color: AppColor.textPrimaryDark, size: 24),
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: AppColor.textPrimaryDark,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: titleStyle.copyWith(color: ToldyaColor.logoBlue, fontSize: 14),
      unselectedLabelColor: AppColor.textSecondaryDark,
      unselectedLabelStyle: titleStyle.copyWith(color: AppColor.textSecondaryDark, fontSize: 14),
      labelColor: ToldyaColor.logoBlue,
      labelPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      indicatorColor: ToldyaColor.logoBlue,
      indicatorSize: TabBarIndicatorSize.label,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: ToldyaColor.logoBlue,
      foregroundColor: Colors.white,
      elevation: 2,
    ),
    colorScheme: ColorScheme.dark(
      primary: ToldyaColor.logoBlue,
      secondary: AppNeon.cyan,
      surface: AppColor.cardDark,
      error: AppNeon.red,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: AppColor.textPrimaryDark,
      onError: Colors.white,
    ),
  );
}