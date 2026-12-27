// App look (design handover 2026-12-04): wood for controls, parchment for
// reports, brass for the main action. Every text color keeps at least
// 4.5 : 1 contrast against its surface (WCAG AA).
//
// Fonts are bundled (assets/fonts, SIL OFL): the game must work offline,
// so nothing is fetched at runtime.

import 'package:material_ui/material_ui.dart';

/// Colors outside the Material 3 [ColorScheme].
@immutable
class PkColors extends ThemeExtension<PkColors> {
  const PkColors({
    required this.nachtholz,
    required this.eiche,
    required this.eicheHell,
    required this.fuge,
    required this.leinen,
    required this.leinenMatt,
    required this.leinenSchwach,
    required this.pergament,
    required this.pergamentLinie,
    required this.tinte,
    required this.tinteMatt,
    required this.messing,
    required this.messingDunkel,
    required this.aufMessing,
    required this.zinnober,
    required this.zinnoberAufPergament,
    required this.zinnoberFlaeche,
    required this.moos,
    required this.moosAufPergament,
    required this.kobalt,
    required this.kobaltAufPergament,
    required this.zinnoberGrund,
    required this.kobaltGrund,
  });

  // Wood
  final Color nachtholz; // background, map margin
  final Color eiche; // bars, sheets
  final Color eicheHell; // rows, fields, highlighted card
  final Color fuge; // dividers, borders
  final Color leinen; // text on wood (14 : 1)
  final Color leinenMatt; // secondary text on wood (8.8 : 1)
  final Color leinenSchwach; // labels, hints (5.3 : 1)
  // Parchment
  final Color pergament; // report surface
  final Color pergamentLinie; // ledger lines
  final Color tinte; // text on parchment (10.9 : 1)
  final Color tinteMatt; // secondary text on parchment (5.8 : 1)
  // Accents
  final Color messing; // primary action, selection
  final Color messingDunkel; // outline of secondary buttons
  final Color aufMessing; // text on brass (8.8 : 1)
  final Color zinnober; // war, loss, danger on wood
  final Color zinnoberAufPergament;
  final Color zinnoberFlaeche; // filled danger button, white text (6.1 : 1)
  final Color moos; // peace, gain on wood
  final Color moosAufPergament;
  final Color kobalt; // info, espionage on wood
  final Color kobaltAufPergament;
  // State surfaces on wood (design review 2026-12-04): light red or blue
  // fills failed WCAG AA (brass on red ~3 : 1, linen on blue 1.65 : 1).
  final Color zinnoberGrund; // error, warning, attack (linen 12.5 : 1)
  final Color kobaltGrund; // info, selection, opponent's proposal (11.8 : 1)

  static const PkColors standard = PkColors(
    nachtholz: Color(0xFF17110C),
    eiche: Color(0xFF221912),
    eicheHell: Color(0xFF2E2218),
    fuge: Color(0xFF4D3A29),
    leinen: Color(0xFFF1E6D2),
    leinenMatt: Color(0xFFC9B79B),
    leinenSchwach: Color(0xFFA08C70),
    pergament: Color(0xFFE3CF9F),
    pergamentLinie: Color(0xFFC9B27C),
    tinte: Color(0xFF2A1B0E),
    tinteMatt: Color(0xFF5E4626),
    messing: Color(0xFFE2B04A),
    messingDunkel: Color(0xFFB8893A),
    aufMessing: Color(0xFF23170C),
    zinnober: Color(0xFFE0775C),
    zinnoberAufPergament: Color(0xFF9E3320),
    zinnoberFlaeche: Color(0xFFA8402B),
    moos: Color(0xFF9BC98A),
    moosAufPergament: Color(0xFF2F5A20),
    kobalt: Color(0xFF93B9E6),
    kobaltAufPergament: Color(0xFF2F5A8A),
    zinnoberGrund: Color(0xFF3B1C14),
    kobaltGrund: Color(0xFF1E2A38),
  );

  @override
  PkColors copyWith() => this;

  @override
  PkColors lerp(ThemeExtension<PkColors>? other, double t) =>
      (other is PkColors && t >= 0.5) ? other : this;
}

extension PkThemeX on BuildContext {
  PkColors get pk => Theme.of(this).extension<PkColors>() ?? PkColors.standard;
}

const String pkTitleFont = 'GrenzeGotisch';
const String pkBodyFont = 'SourceSans3';

/// Title face: only for titles, realm names and years, from 16 pt up.
TextStyle pkTitle(double size, {Color? color}) => TextStyle(
  fontFamily: pkTitleFont,
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: 1.1,
  color: color,
);

/// Numbers always use tabular figures so columns line up.
const List<FontFeature> pkTabular = [FontFeature.tabularFigures()];

ThemeData pkTheme() {
  const c = PkColors.standard;
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFE2B04A),
    onPrimary: Color(0xFF23170C),
    primaryContainer: Color(0xFF3A2B1F),
    onPrimaryContainer: Color(0xFFF1E6D2),
    secondary: Color(0xFFB8893A),
    onSecondary: Color(0xFF23170C),
    secondaryContainer: Color(0xFF3A2B1F),
    onSecondaryContainer: Color(0xFFF1E6D2),
    tertiary: Color(0xFF93B9E6),
    onTertiary: Color(0xFF17110C),
    error: Color(0xFFE0775C),
    onError: Color(0xFF23170C),
    errorContainer: Color(0xFFA8402B),
    onErrorContainer: Colors.white,
    surface: Color(0xFF17110C),
    onSurface: Color(0xFFF1E6D2),
    onSurfaceVariant: Color(0xFFC9B79B),
    surfaceContainerLowest: Color(0xFF17110C),
    surfaceContainerLow: Color(0xFF221912),
    surfaceContainer: Color(0xFF221912),
    surfaceContainerHigh: Color(0xFF2E2218),
    surfaceContainerHighest: Color(0xFF3A2B1F),
    outline: Color(0xFFA08C70),
    outlineVariant: Color(0xFF4D3A29),
    inverseSurface: Color(0xFFF1E6D2),
    onInverseSurface: Color(0xFF221912),
    inversePrimary: Color(0xFF8A6420),
    surfaceTint: Colors.transparent,
  );

  final base = Typography.material2021(platform: TargetPlatform.android).white
      .apply(
        fontFamily: pkBodyFont,
        bodyColor: c.leinen,
        displayColor: c.leinen,
      );

  final text = base.copyWith(
    displayLarge: pkTitle(52, color: c.leinen),
    displayMedium: pkTitle(44, color: c.leinen),
    displaySmall: pkTitle(38, color: c.leinen),
    headlineLarge: pkTitle(32, color: c.leinen),
    headlineMedium: pkTitle(29, color: c.leinen),
    headlineSmall: pkTitle(27, color: c.leinen),
    titleLarge: pkTitle(23, color: c.leinen),
    titleMedium: base.titleMedium?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: base.titleSmall?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
    ),
    bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.4),
    bodyMedium: base.bodyMedium?.copyWith(fontSize: 15, height: 1.4),
    bodySmall: base.bodySmall?.copyWith(
      fontSize: 13.5,
      height: 1.35,
      color: c.leinenMatt,
    ),
    labelLarge: base.labelLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
    labelMedium: base.labelMedium?.copyWith(
      fontSize: 14.5,
      fontWeight: FontWeight.w700,
      color: c.leinenMatt,
    ),
  );

  const minTap = Size(48, 48);
  final r8 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: pkBodyFont,
    scaffoldBackgroundColor: c.nachtholz,
    canvasColor: c.eiche,
    textTheme: text,
    // Accessibility: generous minimum touch targets.
    materialTapTargetSize: MaterialTapTargetSize.padded,
    extensions: const [PkColors.standard],
    dividerTheme: DividerThemeData(color: c.fuge, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.eiche,
      foregroundColor: c.leinen,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: pkTitle(25, color: c.leinen),
      shape: Border(bottom: BorderSide(color: c.fuge)),
    ),
    cardTheme: CardThemeData(
      color: c.eicheHell,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: c.fuge),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.messing,
        foregroundColor: c.aufMessing,
        disabledBackgroundColor: c.fuge,
        disabledForegroundColor: c.leinenSchwach,
        minimumSize: minTap,
        shape: r8,
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.eicheHell,
        foregroundColor: c.messing,
        minimumSize: minTap,
        shape: r8,
        elevation: 0,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.messing,
        side: BorderSide(color: c.messingDunkel, width: 1.5),
        minimumSize: minTap,
        shape: r8,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.messing,
        minimumSize: minTap,
        shape: r8,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.leinen,
        minimumSize: minTap,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: c.messing,
        selectedForegroundColor: c.aufMessing,
        foregroundColor: c.messing,
        side: BorderSide(color: c.messingDunkel),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      selectedColor: c.eicheHell,
      checkmarkColor: c.messing,
      side: BorderSide(color: c.fuge),
      labelStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.eiche,
      modalBackgroundColor: c.eiche,
      // material_ui dims with 32 % by default, too little on dark wood.
      modalBarrierColor: Colors.black54,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.fuge,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        side: BorderSide(color: c.fuge),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.eiche,
      barrierColor: Colors.black54,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.fuge),
      ),
      titleTextStyle: pkTitle(25, color: c.leinen),
      contentTextStyle: text.bodyMedium,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.eiche,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: c.fuge),
      ),
      textStyle: text.bodyMedium,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.eicheHell,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.fuge),
      ),
      textStyle: text.bodyMedium?.copyWith(fontSize: 14),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.eicheHell,
      contentTextStyle: text.bodyMedium,
      actionTextColor: c.messing,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: c.fuge),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.eiche,
      indicatorColor: c.eicheHell,
      surfaceTintColor: Colors.transparent,
      height: 64,
      labelTextStyle: WidgetStatePropertyAll(
        text.bodySmall?.copyWith(fontSize: 12.5, color: c.leinenMatt),
      ),
      iconTheme: WidgetStatePropertyAll(IconThemeData(color: c.leinenMatt)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: c.messing,
      unselectedLabelColor: c.leinenMatt,
      indicatorColor: c.messing,
      dividerColor: c.fuge,
      labelStyle: text.labelLarge,
      unselectedLabelStyle: text.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.messing,
      inactiveTrackColor: c.fuge,
      thumbColor: c.messing,
      trackHeight: 4,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.aufMessing : c.leinenMatt,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.messing : c.fuge,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.messing : null,
      ),
      checkColor: WidgetStatePropertyAll(c.aufMessing),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.messing : c.leinenMatt,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.messing,
      linearTrackColor: c.fuge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.eicheHell,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.fuge),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.fuge),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.messing, width: 2),
      ),
      labelStyle: TextStyle(color: c.leinenMatt),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 8,
      iconColor: c.leinenMatt,
      textColor: c.leinen,
      titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      subtitleTextStyle: text.bodyMedium?.copyWith(
        fontSize: 14,
        color: c.leinenMatt,
      ),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: c.messing,
      collapsedIconColor: c.leinenMatt,
      textColor: c.leinen,
      collapsedTextColor: c.leinen,
    ),
  );
}

/// Parchment variant of [base] for reports (turn report, chronicles):
/// ink text on parchment, dark ink buttons, ledger-colored lines.
ThemeData pkParchmentTheme(ThemeData base) {
  const c = PkColors.standard;
  final scheme = base.colorScheme.copyWith(
    brightness: Brightness.light,
    primary: c.tinte,
    onPrimary: c.pergament,
    secondary: c.tinteMatt,
    onSecondary: c.pergament,
    error: c.zinnoberAufPergament,
    onError: c.pergament,
    tertiary: c.kobaltAufPergament,
    surface: c.pergament,
    onSurface: c.tinte,
    onSurfaceVariant: c.tinteMatt,
    outline: c.tinteMatt,
    outlineVariant: c.pergamentLinie,
  );
  final text = base.textTheme.apply(bodyColor: c.tinte, displayColor: c.tinte);
  final r8 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  return base.copyWith(
    colorScheme: scheme,
    textTheme: text.copyWith(
      bodySmall: text.bodySmall?.copyWith(color: c.tinteMatt),
      labelMedium: text.labelMedium?.copyWith(color: c.tinteMatt),
    ),
    iconTheme: IconThemeData(color: c.tinteMatt),
    dividerTheme: DividerThemeData(color: c.pergamentLinie, thickness: 1),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: c.pergament,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      titleTextStyle: pkTitle(34, color: c.tinte),
      contentTextStyle: text.bodyMedium,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.tinte,
        foregroundColor: c.pergament,
        minimumSize: const Size(48, 48),
        shape: r8,
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 18),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.tinte,
        side: BorderSide(color: c.tinteMatt, width: 1.5),
        minimumSize: const Size(48, 48),
        shape: r8,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.tinte,
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: c.tinteMatt),
    ),
    // Without this a field keeps the wood fill (eicheHell) under ink text:
    // a newborn's name was barely readable (2026-12-06).
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.tinteMatt),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.tinteMatt),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.tinte, width: 2),
      ),
      labelStyle: TextStyle(color: c.tinteMatt),
      floatingLabelStyle: TextStyle(color: c.tinte),
      hintStyle: TextStyle(color: c.tinteMatt),
      counterStyle: TextStyle(color: c.tinteMatt),
      suffixIconColor: c.tinteMatt,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.tinte,
      selectionColor: c.tinte.withValues(alpha: 0.25),
      selectionHandleColor: c.tinte,
    ),
    // Without these the tiles inherit linen (wood) text: unreadable here.
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: c.tinte,
      collapsedIconColor: c.tinteMatt,
      textColor: c.tinte,
      collapsedTextColor: c.tinte,
    ),
    listTileTheme: base.listTileTheme.copyWith(
      iconColor: c.tinteMatt,
      textColor: c.tinte,
      titleTextStyle: base.listTileTheme.titleTextStyle?.copyWith(
        color: c.tinte,
      ),
      subtitleTextStyle: base.listTileTheme.subtitleTextStyle?.copyWith(
        color: c.tinteMatt,
      ),
    ),
  );
}
