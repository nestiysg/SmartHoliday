import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Smart Holiday colours (design/DESIGN_BRIEF.md): "Nestiy sky" by day and "Nestiy twilight"
/// at night. Accents come from the official character (brand/nestiy-turnaround.jpg): the
/// coral roof, the blue chimney, the iridescent wings and the peach glow.
///
/// The colours follow [dark], which [ThemeController] sets before the app rebuilds.
class AppColors {
  AppColors._();

  /// Whether the dark (twilight) theme is showing.
  static bool dark = false;

  static Color _p(int light, int night) => Color(dark ? night : light);

  static Color get bg => _p(0xFFF6F7FB, 0xFF121733);
  static Color get card => _p(0xFFFFFFFF, 0xFF1C2246);

  /// Soft fill for chips, progress tracks and selected states.
  static Color get soft => _p(0xFFEFF1F8, 0xFF262D5A);
  static Color get ink => _p(0xFF1C2340, 0xFFF4F2FA);
  static Color get muted => _p(0xFF5B6280, 0xFFB0B4D2);
  static Color get line => _p(0xFFE3E6F0, 0xFF2F3768);

  /// Buttons and highlights: coral roof by day, peach glow at night.
  static Color get primary => _p(0xFFD45F57, 0xFFF6B98A);
  static Color get onPrimary => _p(0xFFFFFFFF, 0xFF1C2340);

  /// Accent text and icons.
  static Color get accent => _p(0xFFC24E47, 0xFFF6B98A);

  /// The sky panels behind Nestiy.
  static Color get sky => _p(0xFFDCEEFB, 0xFF1A2350);

  /// Tints for cards and icon tiles.
  static Color get peach => _p(0xFFFDEBD9, 0xFF3A2F4C);
  static Color get skyTint => _p(0xFFE6F2FB, 0xFF1D2A57);
  static Color get skyText => _p(0xFF2F7395, 0xFF9BD0EC);
  static Color get lavender => _p(0xFFEEEAFB, 0xFF2B2A5C);
  static Color get lavenderText => _p(0xFF6C5CC4, 0xFFC8BDF2);

  /// Saved, synced, downloaded.
  static Color get mint => _p(0xFFE0F4EA, 0xFF1E3B3B);
  static Color get mintText => _p(0xFF2E7D57, 0xFF86DDB0);

  static Color get star => _p(0xFFFFFFFF, 0xFFF6D9B8);
  static Color get danger => _p(0xFFC9473F, 0xFFFF8A80);
  static Color get errorFill => _p(0xFFFDECEA, 0xFF40243A);
  static Color get notice => _p(0xFFFFF4E4, 0xFF3A2E3A);
  static Color get barrier => _p(0x661C2340, 0x99050818);

  /// Fixed brand colours (the same in both themes).
  static const roof = Color(0xFFE9877D);
  static const chimney = Color(0xFF4C9DBF);
  static const wing = Color(0xFF8E7FD6);
  static const glow = Color(0xFFF6B98A);
}

const kFont = 'Nunito';

Color get kDialogBarrier => AppColors.barrier;

TextStyle heading(double size, {Color? color, FontWeight weight = FontWeight.w900}) =>
    TextStyle(fontFamily: kFont, fontSize: size, fontWeight: weight, color: color ?? AppColors.ink, height: 1.15, letterSpacing: size >= 22 ? -0.3 : 0);

TextStyle body(double size, {Color? color, FontWeight weight = FontWeight.w700}) =>
    TextStyle(fontFamily: kFont, fontSize: size, fontWeight: weight, color: color ?? AppColors.ink, height: 1.35);

/// Soft shadow under cards.
List<BoxShadow> cardShadow() => AppColors.dark
    ? const [BoxShadow(color: Color(0x59000000), blurRadius: 24, offset: Offset(0, 6))]
    : const [BoxShadow(color: Color(0x141C2340), blurRadius: 20, offset: Offset(0, 6))];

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
