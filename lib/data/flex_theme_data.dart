import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:tipitaka_pali/services/prefs.dart';

class MyThemes {
  static const orange2Name = 'Orange 2';
  static const lacquerName = 'Lacquer';
  static const FlexSchemeColor myScheme1Dark = FlexSchemeColor(
    primary: Color(0xFF9E7389),
    primaryContainer: Color(0xFF775C69),
    secondary: Color(0xFF738F81),
    secondaryContainer: Color(0xFF5C7267),
    // Again we use same secondaryVariant color as optional custom app bar color.
    appBarColor: Color(0xFF5C7267),
  );

  static const FlexSchemeColor myScheme1Light = FlexSchemeColor(
    primary: Color(0xFF4E0028),
    primaryContainer: Color(0xFF320019),
    secondary: Color(0xFF003419),
    secondaryContainer: Color(0xFF002411),
    // The built in schemes use their secondary variant color as their
    // custom app bar color, it could of course be any color, but for consistency
    // we will do the same in this custom FlexSchemeColor.
    appBarColor: Color(0xFF002411),
  );
}

// Create a custom flex scheme color for a light theme.
const FlexSchemeColor myScheme1Light = FlexSchemeColor(
  primary: Color(0xFF4E0028),
  primaryContainer: Color(0xFF320019),
  secondary: Color(0xFF003419),
  secondaryContainer: Color(0xFF002411),
  // The built in schemes use their secondary variant color as their
  // custom app bar color, it could of course be any color, but for consistency
  // we will do the same in this custom FlexSchemeColor.
  appBarColor: Color(0xFF002411),
);
// Create a corresponding custom flex scheme color for a dark theme.
const FlexSchemeColor myScheme1Dark = FlexSchemeColor(
  primary: Color(0xFF9E7389),
  primaryContainer: Color(0xFF775C69),
  secondary: Color(0xFF738F81),
  secondaryContainer: Color(0xFF5C7267),
  // Again we use same secondaryVariant color as optional custom app bar color.
  appBarColor: Color(0xFF5C7267),
);

// You can build a scheme the long way, by specifying all the required hand
// picked scheme colors, like above, or can also build schemes from a
// single primary color. With the [.from] factory, then the only required color
// is the primary color, the other colors will be computed. You can optionally
// also provide the primaryVariant, secondary and secondaryVariant colors with
// the factory, but any color that is not provided will always be computed for
// the full set of required colors in a FlexSchemeColor.

// In this example we create our 2nd scheme from just a primary color
// for the light and dark schemes. The custom app bar color will in this case
// also receive the same color value as the one that is computed for
// secondaryVariant color, this is the default with the [from] factory.
final FlexSchemeColor myScheme2Light =
    FlexSchemeColor.from(primary: const Color(0xFF4C4E06));
final FlexSchemeColor myScheme2Dark =
    FlexSchemeColor.from(primary: const Color(0xFF9D9E76));

// For our 3rd custom scheme we will define primary and secondary colors, but no
// variant colors, we will not make any dark scheme definitions either.
final FlexSchemeColor myScheme3Light = FlexSchemeColor.from(
  primary: const Color(0xFF993200),
  secondary: const Color(0xFF1B5C62),
);

// Create a list with all color schemes we will use, starting with all
// the built-in ones and then adding our custom ones at the end.
final List<FlexSchemeData> myFlexSchemes = <FlexSchemeData>[
  // Use the built in FlexColor schemes, but exclude the placeholder for custom
  // scheme, a selection that would typically be used to compose a theme
  // interactively in the app using a color picker, we won't be doing that in
  // this example.
  ...FlexColor.schemesList,
  // Then add our first custom FlexSchemeData to the list, we give it a name
  // and description too.
  const FlexSchemeData(
    name: 'Toledo purple',
    description: 'Purple theme, created from full custom defined color scheme.',
    // FlexSchemeData holds separate defined color schemes for light and
    // matching dark theme colors. Dark theme colors need to be much less
    // saturated than light theme. Using the same colors in light and dark
    // theme modes does not look nice.
    light: myScheme1Light,
    dark: myScheme1Dark,
  ),
  // Do the same for our second custom scheme.
  FlexSchemeData(
    name: 'Olive green',
    description:
        'Olive green theme, created from primary light and dark colors.',
    light: myScheme2Light,
    dark: myScheme2Dark,
  ),
  // We also do the same for our 3rd custom scheme, BUT we create its matching
  // dark colors, from the light FlexSchemeColor with the toDark method.
  FlexSchemeData(
    name: 'Oregon orange',
    description: 'Custom orange and blue theme, from only light scheme colors.',
    light: myScheme3Light,
    // We create the dark desaturated colors from the light scheme.
    dark: myScheme3Light.toDark(),
  ),
  const FlexSchemeData(
    name: MyThemes.orange2Name,
    description: FlexColor.mangoDescription,
    light: FlexSchemeColor(
      primary: FlexColor.mangoLightPrimary,
      primaryContainer: FlexColor.mangoLightPrimaryContainer,
      secondary: FlexColor.mangoLightSecondary,
      secondaryContainer: FlexColor.mangoLightSecondaryContainer,
      tertiary: FlexColor.mangoLightTertiary,
      tertiaryContainer: FlexColor.mangoLightTertiaryContainer,
      appBarColor: FlexColor.mangoLightTertiary,
      error: FlexColor.materialLightError,
      swapOnMaterial3: true,
    ),
    dark: FlexSchemeColor(
      primary: FlexColor.mangoDarkPrimary,
      primaryContainer: FlexColor.mangoDarkPrimaryContainer,
      secondary: FlexColor.mangoDarkSecondary,
      secondaryContainer: FlexColor.mangoDarkSecondaryContainer,
      tertiary: FlexColor.mangoDarkTertiary,
      tertiaryContainer: FlexColor.mangoDarkTertiaryContainer,
      appBarColor: FlexColor.mangoDarkTertiary,
      error: FlexColor.materialDarkError,
      swapOnMaterial3: true,
    ),
  ),
  const FlexSchemeData(
    name: 'Mahayana blue',
    description: 'Mahayana Blue Color grey blue',
    light: FlexSchemeColor(
      primary: Color(0xFF00296B),
      primaryContainer: Color(0xFFA0C2ED),
      secondary: Color(0xFFD26900),
      secondaryContainer: Color(0xFFFFD270),
      tertiary: Color(0xFF5C5C95),
      tertiaryContainer: Color(0xFFC8DBF8),
      appBarColor: Colors.red,
    ),
    dark: FlexSchemeColor(
      primary: Color(0xFFB1CFF5),
      primaryContainer: Color(0xFF3873BA),
      secondary: Color(0xFFFFD270),
      secondaryContainer: Color(0xFFD26900),
      tertiary: Color(0xFFC9CBFC),
      tertiaryContainer: Color(0xFF535393),
    ),
  ),

  // @rydmike: DESIGN TIP: You cannot use same primary secondary colors in
  // light and dark mode, it creates themes with poor contrast in light or dark
  // mode depending on selected colors. The colors needs to be tunes for
  // each mode to look good.
  const FlexSchemeData(
    name: 'Pa-Auk Burgundy',
    description: 'Paauka Color Burgundy',
    light: FlexSchemeColor(
      primary: Color.fromARGB(255, 61, 10, 41),
      secondary: Color(0xFFD26900),
      swapOnMaterial3: true,
      appBarColor: FlexColor.mangoDarkTertiary,
    ),
    dark: FlexSchemeColor(
      primary: Color.fromARGB(255, 61, 10, 41),
      secondary: Color(0xFFD26900),
      swapOnMaterial3: true,
      appBarColor: FlexColor.amberDarkTertiary,
    ),
  ),
  const FlexSchemeData(
    name: 'Sayalay Pink',
    description: 'Pink Color of Nun',
    light: FlexSchemeColor(
      primary: Color.fromARGB(255, 209, 158, 190),
      secondary: Color.fromARGB(255, 72, 49, 69),
    ),
    dark: FlexSchemeColor(
      primary: Color.fromARGB(255, 209, 158, 190),
      secondary: Color.fromARGB(255, 72, 49, 69),
    ),
  ),
  // Cream paper, lacquer-brown bars and gold, after the reader redesign
  // by Iuliu Pop. Chosen, it also restyles the page: see [Lacquer].
  const FlexSchemeData(
    name: MyThemes.lacquerName,
    description: 'Cream paper with lacquer brown and gold',
    light: FlexSchemeColor(
      primary: Color(0xFF8A4319),
      primaryContainer: Color(0xFFF2E6D1),
      secondary: Color(0xFFA66A23),
      secondaryContainer: Color(0xFFF6EFDD),
      tertiary: Color(0xFFEAC88E),
      tertiaryContainer: Color(0xFFF6EFDD),
      appBarColor: Color(0xFF82401D),
    ),
    dark: FlexSchemeColor(
      primary: Color(0xFFFFCC87),
      primaryContainer: Color(0xFF493725),
      secondary: Color(0xFFEAC88E),
      secondaryContainer: Color(0xFF2A241F),
      tertiary: Color(0xFFE8CAB0),
      tertiaryContainer: Color(0xFF2A241F),
      appBarColor: Color(0xFF733517),
    ),
  ),
];

/// Lacquer's own colours, from the redesign's design tokens.
abstract final class Lacquer {
  static const paper = Color(0xFFFFFDF6);
  static const library = Color(0xFFFBFAF6);
  static const night = Color(0xFF171512);
  static const nightLibrary = Color(0xFF1F1B18);
  static const bar = Color(0xFF82401D);
  static const tabs = Color(0xFF733517);
  static const gold = Color(0xFFEAC88E);
  static const ink = Color(0xFF352A20);
  static const nightInk = Color(0xFFFBF0DB);
  static const translation = Color(0xFF75462D);
  static const nightTranslation = Color(0xFFE8CAB0);
  static const heading = Color(0xFF8A4319);
  static const nightHeading = Color(0xFFFFCC87);
  static const rule = Color(0xFFDED2BD);
  static const nightRule = Color(0xFF5E503F);
  // Parchment, the redesign's middle mode.
  static const parchment = Color(0xFFF5EBD6);
  static const parchmentLibrary = Color(0xFFEFE2C8);
  static const parchmentRaised = Color(0xFFE6D0A8);
  static const parchmentRule = Color(0xFFCDB996);
}

/// The look of the app and the page, after the reader redesign by Iuliu
/// Pop: a warm paper, ink, italic translations and headings and a dark
/// band for the bars, all in the colours of the theme chosen. Lacquer, the
/// theme made for it, has the redesign's own colours exactly.
abstract final class Look {
  /// The line height of the page.
  static const lineHeight = 1.48;

  /// The theme chosen, or the default one when the index saved is not in
  /// this build's list (a theme added in a later build).
  static FlexSchemeData get scheme {
    final i = Prefs.themeIndex;
    return myFlexSchemes[
        i >= 0 && i < myFlexSchemes.length ? i : Prefs.lacquerThemeIndex];
  }

  static bool get lacquer => scheme.name == MyThemes.lacquerName;

  static Color _primary(bool dark) =>
      dark ? scheme.dark.primary : scheme.light.primary;
  static Color _secondary(bool dark) =>
      dark ? scheme.dark.secondary : scheme.light.secondary;

  /// [c] with its lightness held between [min] and [max], and its
  /// saturation at most [sat].
  static Color _tone(Color c, double min, double max, {double sat = 1}) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness(hsl.lightness.clamp(min, max))
        .withSaturation(hsl.saturation.clamp(0, sat))
        .toColor();
  }

  static Color _tint(Color c, double amount, Color over) =>
      Color.alphaBlend(c.withValues(alpha: amount), over);

  /// The page without a paper.
  static Color page({required bool dark}) {
    if (lacquer) return dark ? Lacquer.night : Lacquer.paper;
    return dark
        ? _tint(_primary(true), 0.05, const Color(0xFF161514))
        : _tint(_primary(false), 0.025, const Color(0xFFFFFDF8));
  }

  /// The medium page without a paper: the redesign's parchment, and the
  /// panels with it when it is the page chosen.
  static bool get parchmentOn =>
      Prefs.selectedPageTheme == PageTheme.medium &&
      Prefs.pagePaper == 0 &&
      !Prefs.darkThemeOn;

  static Color parchment() => lacquer
      ? Lacquer.parchment
      : _tint(_primary(false), 0.04, Lacquer.parchment);

  static Color parchmentSide() => lacquer
      ? Lacquer.parchmentLibrary
      : _tint(_primary(false), 0.05, Lacquer.parchmentLibrary);

  static Color parchmentRaised() => lacquer
      ? Lacquer.parchmentRaised
      : _tint(_primary(false), 0.10, Lacquer.parchmentRaised);

  static Color parchmentRule() => lacquer
      ? Lacquer.parchmentRule
      : _tint(_primary(false), 0.10, Lacquer.parchmentRule);

  /// Panels beside the page: library, dictionary, settings.
  static Color side({required bool dark}) {
    if (lacquer) return dark ? Lacquer.nightLibrary : Lacquer.library;
    return dark
        ? _tint(_primary(true), 0.07, const Color(0xFF1E1C1A))
        : _tint(_primary(false), 0.04, const Color(0xFFFBFAF6));
  }

  /// A raised surface: a hovered row, a chosen one.
  static Color raised({required bool dark}) => dark
      ? _tint(_primary(true), 0.10, const Color(0xFF2A2622))
      : _tint(_primary(false), 0.10, const Color(0xFFF7F2E8));

  /// A light wash behind a field, a hovered row or a held button: the
  /// redesign's note colour.
  static Color note({required bool dark}) {
    if (lacquer) {
      if (dark) return const Color(0xFF2A241F);
      return parchmentOn ? const Color(0xFFEBDDBF) : const Color(0xFFF6EFDD);
    }
    if (dark) return _tint(_primary(true), 0.10, const Color(0xFF2A241F));
    return parchmentOn
        ? _tint(_primary(false), 0.08, const Color(0xFFEBDDBF))
        : _tint(_primary(false), 0.06, const Color(0xFFF6EFDD));
  }

  /// Quieter text and icons: labels, hints, tools at rest.
  static Color muted({required bool dark}) {
    if (lacquer) {
      if (dark) return const Color(0xFFCDBEA8);
      return parchmentOn ? const Color(0xFF594B39) : const Color(0xFF6F6351);
    }
    return dark
        ? _tint(_primary(true), 0.08, const Color(0xFFCDBEA8))
        : _tint(_primary(false), 0.10, const Color(0xFF6F6351));
  }

  /// The text of the page.
  static Color ink({required bool dark}) {
    if (lacquer) return dark ? Lacquer.nightInk : Lacquer.ink;
    return dark
        ? _tint(_primary(true), 0.06, const Color(0xFFF6F1E9))
        : _tint(_primary(false), 0.12, const Color(0xFF2B2925));
  }

  static Color translation({required bool dark}) {
    if (lacquer) return dark ? Lacquer.nightTranslation : Lacquer.translation;
    return dark
        ? _tone(_primary(true), 0.76, 0.84, sat: 0.55)
        : _tone(_primary(false), 0.24, 0.32, sat: 0.6);
  }

  static Color heading({required bool dark}) {
    if (lacquer) return dark ? Lacquer.nightHeading : Lacquer.heading;
    return dark
        ? _tone(_primary(true), 0.72, 0.80)
        : _tone(_primary(false), 0.28, 0.36);
  }

  static Color rule({required bool dark}) {
    if (lacquer) return dark ? Lacquer.nightRule : Lacquer.rule;
    return dark
        ? _tint(_primary(true), 0.15, const Color(0xFF4A4642))
        : _tint(_primary(false), 0.12, const Color(0xFFDDD8CF));
  }

  /// The app bar and the band behind the reader's tabs.
  static Color bar({required bool dark}) {
    if (lacquer) return dark ? Lacquer.tabs : Lacquer.bar;
    return _tone(_primary(false), 0.20, 0.30, sat: 0.7);
  }

  /// The tab strip: a shade darker than the bar; the page in the dark.
  static Color strip({required bool dark}) {
    if (lacquer) return dark ? Lacquer.night : Lacquer.tabs;
    if (dark) return page(dark: true);
    final hsl = HSLColor.fromColor(bar(dark: false));
    return hsl.withLightness((hsl.lightness - 0.04).clamp(0, 1)).toColor();
  }

  /// Text and icons on the bar: the paper.
  static Color onBar() => lacquer ? Lacquer.paper : const Color(0xFFFFFDF8);

  /// The accent on the bar: Lacquer's gold, else a light tone of the
  /// theme's second colour.
  static Color barAccent() {
    if (lacquer) return Lacquer.gold;
    return _tone(_secondary(false), 0.76, 0.82, sat: 0.6);
  }
}
