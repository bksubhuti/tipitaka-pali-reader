import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:tipitaka_pali/data/flex_theme_data.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/services/provider/locale_change_notifier.dart';

import '../../utils/font_utils.dart';
import '../system_fonts.dart';

class ThemeChangeNotifier extends ChangeNotifier {
  ThemeChangeNotifier() {
    _loadAppFont();
  }

  ThemeMode themeMode = (Prefs.darkThemeOn) ? ThemeMode.dark : ThemeMode.light;
  // ignore: unused_field
  int _themeIndex = 1;
  bool _useM3 = true;

  set useM3(bool val) {
    _useM3 = val;
    notifyListeners();
  }

  set themeIndex(int val) {
    _themeIndex = val;
    notifyListeners();
  }

  List<bool> get isSelected => List.generate(
        PageTheme.values.length,
        (i) => i == Prefs.selectedPageTheme.index,
      );

  bool get isDarkMode => themeMode == ThemeMode.dark;

  int get pagePaper => Prefs.pagePaper;

  void onChangePagePaper(int index) {
    Prefs.pagePaper = index;
    notifyListeners();
  }

  void toggleTheme(PageTheme theme) {
    Prefs.selectedPageTheme = theme;

    if (theme == PageTheme.dark) {
      themeMode = ThemeMode.dark;
      Prefs.darkThemeOn = true;
    } else {
      themeMode = ThemeMode.light;
      Prefs.darkThemeOn = false;
    }

    notifyListeners();
  }

  void onChangeFontSize(double fontSize) {
    Prefs.uiFontSize = fontSize;
    notifyListeners();
  }

  // --- Text Display Mode ---
  TextDisplayMode get textDisplayMode => Prefs.textDisplayMode;

  void onChangeTextDisplayMode(TextDisplayMode mode) {
    Prefs.textDisplayMode = mode;
    notifyListeners(); // This tells the Reader to refresh and hide/show text!
  }

  // --- Colors ---
  int get paliTextColor => Prefs.paliTextColor;

  void onChangePaliTextColor(int colorValue) {
    Prefs.paliTextColor = colorValue;
    notifyListeners(); // This tells the Reader to immediately repaint the Pali text!
  }

  int get translationColor => Prefs.translationColor;

  void onChangeTranslationColor(int colorValue) {
    Prefs.translationColor = colorValue;
    notifyListeners(); // This tells the Reader to immediately repaint the Translation text!
  }

  // Put this right near your textDisplayMode methods
  bool get isPaliBold => Prefs.isPaliBold;

  void onChangeIsPaliBold(bool isBold) {
    Prefs.isPaliBold = isBold;
    notifyListeners(); // Instantly updates the Reader view!
  }

  /// The font chosen for the menus, or null for the language's own.
  String? get appFont => Prefs.appFontName.isEmpty ? null : Prefs.appFontName;

  /// Uses [family] for the menus and settings, loading it first when it is
  /// one of the device's own fonts. Null goes back to the language's own.
  Future<void> onChangeAppFont(String? family,
      {List<String> files = const []}) async {
    if (family != null && files.isNotEmpty) {
      await SystemFonts.load(family, files);
    }
    Prefs.setAppFont(family ?? '', files);
    notifyListeners();
  }

  /// A font from the device for the menus is loaded again at each start,
  /// and the app redrawn in it once it is.
  void _loadAppFont() {
    final name = Prefs.appFontName;
    final files = Prefs.appFontFiles;
    if (name.isEmpty || files.isEmpty) return;
    SystemFonts.load(name, files)
        .then((_) => notifyListeners(), onError: (_) {});
  }

  bool get sideBySide => Prefs.sideBySide;

  void onChangeSideBySide(bool on) {
    Prefs.sideBySide = on;
    notifyListeners();
  }

  bool get xray => Prefs.xray;

  void onChangeXray(bool on) {
    Prefs.xray = on;
    notifyListeners();
  }

  // Pāḷi Script settings: here, not in a controller of their own, so the
  // open pages redraw as soon as they change.
  bool get showAlternatePali => Prefs.isShowAlternatePali;

  void onChangeShowAlternatePali(bool on) {
    Prefs.isShowAlternatePali = on;
    notifyListeners();
  }

  bool get showPtsNumber => Prefs.isShowPtsNumber;

  void onChangeShowPtsNumber(bool on) {
    Prefs.isShowPtsNumber = on;
    notifyListeners();
  }

  bool get showThaiNumber => Prefs.isShowThaiNumber;

  void onChangeShowThaiNumber(bool on) {
    Prefs.isShowThaiNumber = on;
    notifyListeners();
  }

  bool get showVriNumber => Prefs.isShowVriNumber;

  void onChangeShowVriNumber(bool on) {
    Prefs.isShowVriNumber = on;
    notifyListeners();
  }

  // Returns dark ThemeData made by FlexColorScheme
  ThemeData get darkTheme => _look(_darkTheme, dark: true);
  ThemeData get _darkTheme => FlexThemeData.dark(
        colors: Look.scheme.dark,
        surfaceMode: FlexSurfaceMode.highScaffoldLowSurface,
        blendLevel: 2,
        tabBarStyle: FlexTabBarStyle.forAppBar,
        transparentStatusBar: true,
        subThemesData: FlexSubThemesData(
          appBarScrolledUnderElevation: Prefs.useM3 ? 6 : 0,
          blendOnLevel: 15,
          useTextTheme: true,
          useM2StyleDividerInM3: true,
          elevatedButtonSchemeColor: SchemeColor.onPrimaryContainer,
          elevatedButtonSecondarySchemeColor: SchemeColor.primaryContainer,
          inputDecoratorSchemeColor: SchemeColor.primary,
          inputDecoratorBackgroundAlpha: 28,
          inputDecoratorRadius: 8.0,
          inputDecoratorUnfocusedHasBorder: false,
          fabUseShape: true,
          fabAlwaysCircular: true,
          fabSchemeColor: SchemeColor.secondary,
          alignedDropdown: true,
          useInputDecoratorThemeInDialogs: true,
          drawerWidth: 300,
          tabBarIndicatorSize: TabBarIndicatorSize.tab,
          cardElevation: Prefs.useM3 ? 2 : 4,
          interactionEffects: true,
        ),
        keyColors: Prefs.useM3
            ? const FlexKeyColors(
                useSecondary: true,
                useTertiary: true,
                keepPrimary: true,
                keepSecondary: true,
                keepTertiary: true,
              )
            : null,
        tones: FlexTones.candyPop(Brightness.dark),
        visualDensity: FlexColorScheme.comfortablePlatformDensity,
        textTheme: _textTheme,
        // The UI font for every kind of text in the app's own interface:
        // set on the text theme alone it missed buttons, menus, chips,
        // dialog titles and navigation labels, which stayed in the system
        // font.
        fontFamily: _uiFont,
        useMaterial3: Prefs.useM3,
      ).copyWith(
        // Custom ExpansionTileTheme that removes the extra borders.
        expansionTileTheme: const ExpansionTileThemeData(
          shape: Border(),
          collapsedShape: Border(),
        ),
      );

  /// The look's paper surfaces and dark bars, in the theme's colours, over
  /// the theme FlexColorScheme makes from them.
  ThemeData _look(ThemeData base, {required bool dark}) {
    // On the parchment page the panels are parchment too, as in the
    // redesign's middle mode.
    final parchment = !dark && Look.parchmentOn;
    final page = parchment ? Look.parchment() : Look.page(dark: dark);
    final side = parchment ? Look.parchmentSide() : Look.side(dark: dark);
    final raised =
        parchment ? Look.parchmentRaised() : Look.raised(dark: dark);
    final ink = Look.ink(dark: dark);
    final rule = parchment ? Look.parchmentRule() : Look.rule(dark: dark);
    final title = Look.heading(dark: dark);
    return base.copyWith(
      scaffoldBackgroundColor: page,
      canvasColor: page,
      dividerColor: rule,
      colorScheme: base.colorScheme.copyWith(
        surface: page,
        onSurface: ink,
        surfaceContainerLowest: page,
        surfaceContainerLow: side,
        surfaceContainer: side,
        surfaceContainerHigh: raised,
        surfaceContainerHighest: raised,
        outlineVariant: rule,
      ),
      // The panels' bars on the panel's paper, as in the redesign, where
      // only the reader's tab strip is dark: their own controls, many in
      // set colours, stay readable.
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: side,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: ink),
        actionsIconTheme: IconThemeData(color: title),
        titleTextStyle: (base.appBarTheme.titleTextStyle ??
                base.textTheme.titleLarge ??
                const TextStyle())
            .copyWith(color: title),
      ),
      navigationRailTheme:
          base.navigationRailTheme.copyWith(backgroundColor: side),
      drawerTheme: base.drawerTheme.copyWith(backgroundColor: side),
      dialogTheme: base.dialogTheme.copyWith(backgroundColor: page),
      cardTheme: base.cardTheme.copyWith(
        color: side,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }

  // Returns light ThemeData made by FlexColorScheme
  ThemeData get themeData => _look(_lightTheme, dark: false);
  ThemeData get _lightTheme => FlexThemeData.light(
        colors: Look.scheme.light,
        surfaceMode: FlexSurfaceMode.highScaffoldLowSurface,
        blendLevel: 1,
        appBarStyle: Prefs.useM3 ? FlexAppBarStyle.surface : null,
        tabBarStyle: FlexTabBarStyle.forAppBar,
        transparentStatusBar: true,
        appBarElevation: Prefs.useM3 ? 3 : 0,
        subThemesData: FlexSubThemesData(
          appBarScrolledUnderElevation: Prefs.useM3 ? 6 : 0,
          blendOnLevel: 8,
          blendOnColors: false,
          useTextTheme: true,
          useM2StyleDividerInM3: true,
          elevatedButtonSchemeColor: SchemeColor.onPrimaryContainer,
          elevatedButtonSecondarySchemeColor: SchemeColor.primaryContainer,
          inputDecoratorSchemeColor: SchemeColor.primary,
          inputDecoratorBackgroundAlpha: 23,
          inputDecoratorRadius: 8.0,
          inputDecoratorUnfocusedHasBorder: false,
          fabUseShape: true,
          fabAlwaysCircular: true,
          fabSchemeColor: SchemeColor.secondary,
          alignedDropdown: true,
          useInputDecoratorThemeInDialogs: true,
          drawerWidth: 300,
          chipSelectedSchemeColor:
              Prefs.useM3 ? SchemeColor.primaryContainer : null,
          tabBarIndicatorSize: TabBarIndicatorSize.tab,
          cardElevation: Prefs.useM3 ? 2 : 4,
          interactionEffects: true,
        ),
        keyColors: Prefs.useM3
            ? const FlexKeyColors(
                useSecondary: true,
                useTertiary: true,
                keepPrimary: true,
                keepSecondary: true,
                keepTertiary: true,
              )
            : null,
        tones: FlexTones.candyPop(Brightness.light),
        visualDensity: FlexColorScheme.comfortablePlatformDensity,
        textTheme: _textTheme,
        // The UI font for every kind of text in the app's own interface:
        // set on the text theme alone it missed buttons, menus, chips,
        // dialog titles and navigation labels, which stayed in the system
        // font.
        fontFamily: _uiFont,
        useMaterial3: Prefs.useM3,
      ).copyWith(
        // Custom ExpansionTileTheme that removes the extra borders.
        expansionTileTheme: const ExpansionTileThemeData(
          shape: Border(),
          collapsedShape: Border(),
        ),
      );

  /// The font chosen as the UI font in Settings › Theme, or the one that
  /// goes with the app's language.
  String? get _uiFont =>
      FontUtils.getfontNameByLocale(locale: LocaleChangeNotifier().localeString);

  TextTheme get _textTheme {
    // this was changed for getting the laos font to work in the UI section of the
    // choose book screen.  However, it was decided not to support the Laos fonts unless
    // the copyright is properly expressed.
    // there seemed to be a little bit of a bug with going from lao script back to other scripts
    // if you did, you needed to restart the app.  To remedy this.. you can totally remove the code that
    // has the fontFamily for TextStyle parameter.

    // TODO need to follow up on lao font and test.
    final theFont = _uiFont;

    return TextTheme(
      bodyLarge: TextStyle(
        fontSize: Prefs.uiFontSize + 2,
        fontWeight: FontWeight.w400,
        fontFamily: theFont, // passing the font name
      ),
      bodyMedium: TextStyle(
        fontSize: Prefs.uiFontSize,
        fontWeight: FontWeight.w400,
        fontFamily: theFont, // passing the font name
      ),
      bodySmall: TextStyle(
        fontSize: Prefs.uiFontSize - 3,
        fontWeight: FontWeight.w400,
        fontFamily: theFont, // passing the font name
      ),
      titleLarge: TextStyle(
        fontSize: Prefs.uiFontSize + 3,
        fontWeight: FontWeight.w600,
        fontFamily: theFont, // passing the font name
      ),
      titleMedium: TextStyle(
        fontSize: Prefs.uiFontSize + 2,
        fontWeight: FontWeight.w600,
        fontFamily: theFont, // passing the font name
      ),
      titleSmall: TextStyle(
        fontSize: Prefs.uiFontSize,
        fontWeight: FontWeight.w600,
        fontFamily: theFont, // passing the font name
      ),
    );
  }
}
