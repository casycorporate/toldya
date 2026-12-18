import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';

/// Tasarım: "Hızlı" (2026-12). Koyu lacivert zemin, Space Grotesk başlıklar,
/// Inter gövde, yuvarlak kartlar; Evet mavi, Hayır turuncu, seri amber.
/// Eski token adları (AppColor.*, MockupDesign, AppNeon) geriye dönük uyumluluk
/// için duruyor ve bu paletin değerlerini taşıyor.
///
/// Ad eşlemesi: `paper` = sayfa zemini, `ink` = en yüksek kontrastlı ön plan
/// (metin, ana buton dolgusu). Ana buton `ink` dolgu + `paper` yazıdır.

/// Renk paleti — tek doğruluk kaynağı.
class AppColors {
  AppColors._();
  /// Sayfa zemini (koyu lacivert)
  static const Color paper = Color(0xFF0E1220);
  /// En koyu zemin (sayfa dışı, kaplama)
  static const Color paperDeep = Color(0xFF070A14);
  /// Kart, sheet, giriş alanı yüzeyi
  static const Color surface = Color(0xFF1B2136);
  /// İkinci seviye yüzey (pasif chip, avatar zemini, iz)
  static const Color tint = Color(0xFF262C42);
  /// Ön plan (ana metin, ana buton dolgusu)
  static const Color ink = Color(0xFFF2F4FA);
  /// Gövde metni
  static const Color inkSoft = Color(0xFFC9CEE0);
  /// İkincil metin
  static const Color muted = Color(0xFFA3AAC2);
  /// İnce ayırıcı çizgi
  static const Color rule = Color(0xFF262C42);
  /// Belirgin çizgi / kenarlık
  static const Color ruleStrong = Color(0xFF343B57);
  /// Evet (dolgu; üstünde beyaz yazı)
  static const Color yes = Color(0xFF3D6BFF);
  /// Evet (koyu zemin üstünde metin)
  static const Color yesText = Color(0xFF8FB0FF);
  /// Hayır (dolgu; üstünde beyaz yazı)
  static const Color no = Color(0xFFD9581A);
  /// Hayır (koyu zemin üstünde metin)
  static const Color noText = Color(0xFFFF9A5C);
  /// Uyarı etiketi zemini
  static const Color warnBg = Color(0xFF3A2618);
  /// Seri / alev
  static const Color streak = Color(0xFFFFB27A);

  /// Puan ekranı zemini: Evet tarafı (koyu mavi) ve Hayır tarafı (koyu turuncu).
  static const Color yesDeep = Color(0xFF0B1A44);
  static const Color noDeep = Color(0xFF3A1808);
  /// Başarı / kazanç
  static const Color success = Color(0xFF5BD98A);
  /// Hata / düşme
  static const Color danger = Color(0xFFFF6B6B);
}

/// Tipografi: başlıklar ve büyük rakamlar Space Grotesk, geri kalan her şey Inter.
///
/// Kural: Space Grotesk yalnızca başlıklarda ve büyük rakamlarda. Buton,
/// etiket, alan, gövde ve küçük notlar Inter. Yeni kodda doğrudan GoogleFonts veya
/// fontFamily kullanma; aşağıdaki rollerden birini seç.
class AppType {
  AppType._();

  /// Başlık (Space Grotesk) (soru başlıkları, profil adı, büyük rakamlar).
  static TextStyle headline({
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.spaceGrotesk(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color ?? AppColors.ink,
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
        color: color ?? AppColors.inkSoft,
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
      body(fontSize: 15, fontWeight: FontWeight.w600, color: color ?? AppColors.ink, height: 1.3);

  /// Buton ve sekme etiketi. Inter 15 kalın.
  static TextStyle button({Color? color}) =>
      body(fontSize: 15, fontWeight: FontWeight.w700, color: color ?? AppColors.ink);

  /// Küçük etiket / meta (tarih, kullanıcı adı, chip). Inter 13.
  static TextStyle label({Color? color, FontWeight fontWeight = FontWeight.w500}) =>
      body(fontSize: 13, fontWeight: fontWeight, color: color ?? AppColors.muted, height: 1.3);

  /// En küçük not (yardım metni, sayaç). Inter 12.
  static TextStyle caption({Color? color}) =>
      body(fontSize: 12, fontWeight: FontWeight.w400, color: color ?? AppColors.muted, height: 1.35);

  /// Gazete "üst başlığı": büyük harf, aralıklı, bölüm etiketi. Inter 11.
  static TextStyle kicker({Color? color}) => body(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: color ?? AppColors.muted,
        letterSpacing: 1.1,
      );

  /// Büyük rakam (puan, oran, sayaç). Serif.
  static TextStyle numeral({double fontSize = 24, Color? color}) =>
      headline(fontSize: fontSize, fontWeight: FontWeight.w700, color: color, height: 1.1);

  /// Uygulama geneli metin teması: Inter gövde, Fraunces display/headline/title.
  static TextTheme textTheme(TextTheme base) {
    final inter = GoogleFonts.interTextTheme(base).apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );
    TextStyle? serif(TextStyle? s) => s == null
        ? null
        : GoogleFonts.spaceGrotesk(textStyle: s, color: AppColors.ink);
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
class AppRadius {
  AppRadius._();
  /// Buton, giriş alanı, küçük kutu.
  static const double control = 14.0;
  /// Etiket/rozet, küçük chip.
  static const double tag = 10.0;
  /// Kart, panel, bottom sheet, diyalog.
  static const double card = 20.0;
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
const double radiusSmall = AppRadius.control;
const double radiusMedium = AppRadius.tag;
const double radiusCard = AppRadius.card;

/// Manşet gölgesizdir; eski çağrılar için boş liste.
List<BoxShadow> shadow = const <BoxShadow>[];
String get description => '';
TextStyle get onPrimaryTitleText =>
    AppType.body(color: AppColors.paper, fontWeight: FontWeight.w600);
TextStyle get onPrimarySubTitleText => AppType.body(color: AppColors.paper);
TextStyle get titleStyle => AppType.body(
    color: AppColors.ink, fontSize: 16, fontWeight: FontWeight.w700);
TextStyle get subtitleStyle => AppType.body(
    color: AppColors.muted, fontSize: 14, fontWeight: FontWeight.w600);
TextStyle get userNameStyle => AppType.label();
TextStyle get textStyle14 => AppType.body(
    color: AppColors.muted, fontSize: 14, fontWeight: FontWeight.w600);

/// Eski "neon" vurgu adları; Manşet'te kâğıt üstünde okunur tonlara eşlendi.
class AppNeon {
  static final Color orange = AppColors.no;
  static final Color cyan = AppColors.yes;
  static final Color green = AppColors.success;
  static final Color red = AppColors.danger;
  static final Color pink = AppColors.no;
  static final Color blue = AppColors.yes;
}

class AppColor {
  /// Ana vurgu: Manşet'te mürekkep (turuncu kâğıt üstünde okunmuyordu).
  static final Color primary = AppColors.ink;
  static final Color secondary = AppColors.ink;
  static final Color darkGrey = AppColors.muted;
  static final Color lightGrey = AppColors.ruleStrong;
  static final Color extraLightGrey = AppColors.rule;
  static final Color extraExtraLightGrey = AppColors.paperDeep;
  static final Color white = Color(0xFFffffff);
  // Aşağıdaki "*Dark" adları eski koyu temadan kalma; değerleri Manşet.
  static final Color surfaceDark = AppColors.paper;
  static final Color cardDark = AppColors.surface;
  static final Color cardDarkBorder = AppColors.rule;
  static final Color textPrimary = AppColors.ink;
  static final Color textPrimaryDark = AppColors.ink;
  static final Color textSecondaryDark = AppColors.muted;
}

/// Koyu tema yok: Manşet açık tema tek tema. Eski çağrılar için false.
bool get useDarkTheme => false;

/// Mockup’larla uyumlu tek tip değerler (kart, boşluk, radius)
class MockupDesign {
  MockupDesign._();
  // Renkler (Manşet)
  static const Color background = AppColors.paper;
  static const Color card = AppColors.surface;
  static const Color cardBorder = AppColors.rule;
  static const Color accentOrange = AppColors.no;
  static const Color accentCyan = AppColors.yes;
  static const Color accentLogoBlue = AppColors.yes;
  static const Color textPrimary = AppColors.ink;
  static const Color textSecondary = AppColors.muted;
  // Ölçüler
  static const double cardRadius = AppRadius.card;
  static const double cardPadding = 16.0;
  static const double screenPadding = 16.0;
  static const double avatarBorderWidth = 2.0;
  /// Manşet gölgesiz; ayrım ince çizgilerle yapılır.
  static List<BoxShadow> get cardShadow => const <BoxShadow>[];
}

class AppTheme {
  static ThemeData get apptheme => _theme;

  /// Hızlı koyu tema (tek tema).
  static final ThemeData _theme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.paper,
    canvasColor: AppColors.paper,
    primaryColor: AppColors.ink,
    cardColor: AppColors.surface,
    dividerColor: AppColors.rule,
    unselectedWidgetColor: AppColors.muted,
    dividerTheme: DividerThemeData(color: AppColors.rule, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      modalBackgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      iconTheme: IconThemeData(color: AppColors.ink, size: 24),
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.spaceGrotesk(
        color: AppColors.ink,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    ),
    iconTheme: IconThemeData(color: AppColors.ink),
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
      labelColor: AppColors.ink,
      unselectedLabelColor: AppColors.muted,
      labelPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      indicatorColor: AppColors.ink,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: AppColors.rule,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.ink,
      foregroundColor: AppColors.paper,
      elevation: 0,
      shape: CircleBorder(),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.paper,
        elevation: 0,
        minimumSize: Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: BorderSide(color: AppColors.ruleStrong),
        minimumSize: Size(44, 44),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.yesText,
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: BorderSide(color: AppColors.ruleStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: BorderSide(color: AppColors.ruleStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: BorderSide(color: AppColors.ink, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.paper,
      selectedColor: AppColors.ink,
      side: BorderSide(color: AppColors.ruleStrong),
      shape: StadiumBorder(),
      labelStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: GoogleFonts.inter(color: AppColors.paper),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.ink),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.paper : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.yes : AppColors.tint),
    ),
    colorScheme: ColorScheme.dark(
      primary: AppColors.ink,
      onPrimary: AppColors.paper,
      secondary: AppColors.yes,
      onSecondary: Colors.white,
      tertiary: AppColors.no,
      onTertiary: Colors.white,
      surface: AppColors.paper,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      surfaceContainerHighest: AppColors.tint,
      outline: AppColors.ruleStrong,
      outlineVariant: AppColors.rule,
      error: AppColors.danger,
      onError: Colors.white,
    ),
  );
}
