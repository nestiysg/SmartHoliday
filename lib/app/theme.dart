import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// My Holiday colours: the **Glass theme**, the Nestiy apps' benchmark (owner, 7 Dec 2026; spec in
/// nestiysg/mywallet docs/glass-theme/README.md): a calm page with a faint mint glow, see-through
/// glass cards with a 1 px bright edge, and glossy green for the chosen thing and main buttons.
///
/// The colours follow [dark], which [ThemeController] sets before the app rebuilds.
class AppColors {
  AppColors._();

  /// Whether the dark theme is showing.
  static bool dark = false;

  static Color _p(int light, int night) => Color(dark ? night : light);

  static Color get bg => _p(0xFFF4F7F5, 0xFF141A18);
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

  // ---- Glass theme (values from My Wallet's AppTheme) ----

  /// Text fields on the glass pages.
  static Color get glassField => dark ? const Color(0xFF242A27) : Colors.white.withValues(alpha: 0.88);

  /// A row inside a glass card.
  static Color get glassRow => dark ? const Color(0xFF272D2A) : Colors.white.withValues(alpha: 0.8);

  /// A bar's empty track.
  static Color get glassTrack => _p(0xFFE3E8E5, 0xFF3D4341);

  /// The bright green of the glass look (chips, bars).
  static Color get glassGreen => _p(0xFF2E9B57, 0xFF5EE08A);

  /// The 1 px bright edge of glass cards.
  static Color get glassEdge => dark ? const Color(0xFF3B423E) : Colors.white;

  /// The selected item and main buttons: glossy green, dark enough for white text.
  static const selectedGloss = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6FD08B), Color(0xFF2F8F4E)]);

  /// The glossy green as one colour (where a gradient can't be drawn, e.g. chips).
  static const glossSolid = Color(0xFF3FA662);

  /// The soft green glow under the selected gloss.
  static List<BoxShadow> get greenGlow => [BoxShadow(color: const Color(0xFF2F8F4E).withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 4))];
}

/// A glass card (final Glass theme, My Wallet build 38): one plain colour, with the thickness in
/// the rim ([GlassRim], which takes no layout room). No shadow. Radius 22 for tiles, 24 for big
/// cards, 20 for list cards, 16 for bars.
BoxDecoration glassDecoration({double radius = 22, bool shadow = false}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  color: AppColors.dark ? const Color(0xFF282E2B) : const Color(0xFFFBFCFB),
  border: GlassRim(dark: AppColors.dark),
);

/// The glass rim (copied from My Wallet's app_theme.dart): a 1.6 px stroke graded top to bottom,
/// in light a fine darker line just outside it, and a soft inner highlight under the top edge.
/// Its dimensions are zero, so it never adds layout room (fixed-height tiles don't overflow).
class GlassRim extends BoxBorder {
  const GlassRim({required this.dark});
  final bool dark;

  @override
  BorderSide get top => BorderSide.none;
  @override
  BorderSide get bottom => BorderSide.none;
  @override
  bool get isUniform => true;
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  ShapeBorder scale(double t) => this;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection, BoxShape shape = BoxShape.rectangle, BorderRadius? borderRadius}) {
    final radius = borderRadius ?? BorderRadius.zero;
    Color w(double a) => (dark ? const Color(0xFFE8F0EA) : Colors.white).withValues(alpha: a);
    canvas.drawRRect(
      radius.toRRect(rect).deflate(0.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark ? [w(0.34), w(0.14), w(0.08), w(0.16)] : [w(1), w(0.95), w(0.85), w(1)],
          stops: const [0, 0.25, 0.7, 1],
        ).createShader(rect),
    );
    if (!dark) {
      canvas.drawRRect(
        radius.toRRect(rect).inflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF1E5032).withValues(alpha: 0.08),
      );
    }
    canvas.drawRRect(
      radius.toRRect(rect).deflate(2.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [w(dark ? 0.16 : 0.9), w(0)],
          stops: const [0, 0.22],
        ).createShader(rect),
    );
  }
}

/// A smaller glass square inside a glass card (an icon or a picture).
BoxDecoration glassInset({double radius = 16}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  color: AppColors.dark ? const Color(0xFF353C38) : Colors.white.withValues(alpha: 0.85),
  boxShadow: [BoxShadow(color: AppColors.dark ? const Color(0xFF454C48) : Colors.white, spreadRadius: 1)],
);

/// Draws a main button's background: the selected gloss with the green glow (grey when disabled).
Widget _glossButtonBackground(BuildContext context, Set<WidgetState> states, Widget? child) {
  final disabled = states.contains(WidgetState.disabled);
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: disabled ? null : AppColors.selectedGloss,
      color: disabled ? AppColors.glassTrack : null,
      boxShadow: disabled ? null : AppColors.greenGlow,
    ),
    child: child,
  );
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
      fillColor: AppColors.glassField,
      labelStyle: body(15, color: AppColors.muted),
      hintStyle: body(15, color: AppColors.muted, weight: FontWeight.w600),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.line, width: 1.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.dark ? AppColors.glassEdge : AppColors.line, width: 1)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.accent, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        // the glossy green with its glow (Glass theme), drawn by backgroundBuilder
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        foregroundColor: Colors.white,
        backgroundBuilder: _glossButtonBackground,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: heading(17),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.glassField,
        foregroundColor: AppColors.ink,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: AppColors.dark ? AppColors.glassEdge : AppColors.line, width: 1.2),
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
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.glassGreen, linearTrackColor: AppColors.glassTrack),
    // choices (themes, travel style, a trip's sections): glass when free, glossy green when chosen
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.glassField,
      selectedColor: AppColors.glossSolid,
      secondarySelectedColor: AppColors.glossSolid,
      checkmarkColor: Colors.white,
      labelStyle: body(13.5, weight: FontWeight.w800),
      secondaryLabelStyle: body(13.5, color: Colors.white, weight: FontWeight.w800),
      side: BorderSide(color: AppColors.dark ? AppColors.glassEdge : Colors.white, width: 1),
      shape: const StadiumBorder(),
      selectedShadowColor: const Color(0x732F8F4E),
      elevation: 0,
      pressElevation: 0,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.mintText : Colors.transparent),
      checkColor: WidgetStateProperty.all(AppColors.bg),
      side: BorderSide(color: AppColors.line, width: 2),
    ),
  );
}
