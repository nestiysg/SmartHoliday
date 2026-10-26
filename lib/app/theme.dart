import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Smart Holiday colours: the **My Wallet** theme shared by the Nestiy apps (nestiysg/MyWallet,
/// lib/theme/app_theme.dart): Nestiy green on an off-white page, white cards with hairline borders,
/// and green-tinted charcoal at night so Nestiy's glow stands out.
///
/// The colours follow [dark], which [ThemeController] sets before the app rebuilds.
class AppColors {
  AppColors._();

  /// Whether the dark theme is showing.
  static bool dark = false;

  static Color _p(int light, int night) => Color(dark ? night : light);

  static Color get bg => _p(0xFFFAFAFA, 0xFF121614);
  static Color get card => _p(0xFFFFFFFF, 0xFF1C211E);

  /// Soft fill for chips, progress tracks and selected states.
  static Color get soft => _p(0xFFF1F5F2, 0xFF242B27);
  static Color get ink => _p(0xFF212121, 0xFFECEFEC);
  static Color get muted => _p(0xFF64748B, 0xFFA7B2AA);
  static Color get line => _p(0xFFE5E7EB, 0xFF323A35);

  /// Buttons and highlights: My Wallet's deep green.
  static Color get primary => _p(0xFF2E7D32, 0xFF3E9A45);
  static Color get onPrimary => _p(0xFFFFFFFF, 0xFFFFFFFF);

  /// Accent text and icons (links, selected tabs).
  static Color get accent => _p(0xFF2E7D32, 0xFF7CC383);

  /// The soft green panels behind Nestiy (the greeting card).
  static Color get sky => _p(0xFFEAF4EB, 0xFF1B2A20);

  /// Tints for cards and icon tiles.
  static Color get peach => _p(0xFFFFF7ED, 0xFF29281F);
  static Color get skyTint => _p(0xFFEFF6FF, 0xFF1E292A);
  static Color get skyText => _p(0xFF1D6FB8, 0xFFA3CBD3);
  static Color get lavender => _p(0xFFEEF2FF, 0xFF25262D);
  static Color get lavenderText => _p(0xFF4F46E5, 0xFFB9BCDA);

  /// Saved, synced, downloaded.
  static Color get mint => _p(0xFFDCFCE7, 0xFF1C3324);
  static Color get mintText => _p(0xFF166534, 0xFF86EFAC);

  static Color get star => _p(0xFFFFFFFF, 0xFFBBD9BE);
  static Color get danger => _p(0xFFE72608, 0xFFF87171);
  static Color get errorFill => _p(0xFFFEF2F2, 0xFF2C1A1A);
  static Color get notice => _p(0xFFFFF7ED, 0xFF29281F);
  static Color get barrier => _p(0x66212121, 0x99000000);

  /// Fixed brand colours (the same in both themes).
  static const roof = Color(0xFFE9877D);
  static const chimney = Color(0xFF4C9DBF);
  static const wing = Color(0xFF8E7FD6);
  static const glow = Color(0xFFF6B98A);

  /// My Wallet's Nestiy green (logo tiles, selected pills).
  static const green = Color(0xFF70B275);
}

const kFont = 'Manrope';

Color get kDialogBarrier => AppColors.barrier;

TextStyle heading(double size, {Color? color, FontWeight weight = FontWeight.w800}) =>
    TextStyle(fontFamily: kFont, fontSize: size, fontWeight: weight, color: color ?? AppColors.ink, height: 1.15, letterSpacing: size >= 22 ? -0.3 : 0);

TextStyle body(double size, {Color? color, FontWeight weight = FontWeight.w600}) =>
    TextStyle(fontFamily: kFont, fontSize: size, fontWeight: weight, color: color ?? AppColors.ink, height: 1.35);

/// Soft shadow under cards.
List<BoxShadow> cardShadow() => AppColors.dark
    ? const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4))]
    : const [BoxShadow(color: Color(0x0A000000), blurRadius: 14, offset: Offset(0, 4))];

/// The theme for the current [AppColors.dark].
ThemeData buildTheme() {
  final dark = AppColors.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    secondary: AppColors.chimney,
    surface: AppColors.card,
    onSurface: AppColors.ink,
    error: AppColors.danger,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: kFont);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    iconTheme: IconThemeData(color: AppColors.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: heading(22),
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    cardTheme: CardThemeData(color: AppColors.card, elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    dividerTheme: DividerThemeData(color: AppColors.line, space: 1),
    listTileTheme: ListTileThemeData(iconColor: AppColors.ink, textColor: AppColors.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      labelStyle: body(15, color: AppColors.muted),
      hintStyle: body(15, color: AppColors.muted, weight: FontWeight.w600),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.line, width: 1.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.line, width: 1.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.accent, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: heading(17),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.ink,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: AppColors.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: heading(15, weight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.accent, textStyle: body(15, weight: FontWeight.w800))),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.mintText : null),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: heading(20),
      contentTextStyle: body(15, weight: FontWeight.w600),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    ),
    popupMenuTheme: PopupMenuThemeData(color: AppColors.card, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), textStyle: body(15)),
    snackBarTheme: SnackBarThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), behavior: SnackBarBehavior.floating),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.primary, linearTrackColor: AppColors.soft),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.mintText : Colors.transparent),
      checkColor: WidgetStateProperty.all(AppColors.bg),
      side: BorderSide(color: AppColors.line, width: 2),
    ),
  );
}
