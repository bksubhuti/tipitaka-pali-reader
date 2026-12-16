// import to copy////////////////////
//import 'package:tipitaka_pali/services/prefs.dart';

// Shared prefs package import

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tipitaka_pali/utils/simple_encryptor.dart';

import '../data/constants.dart';
import '../data/page_papers.dart';
import '../data/flex_theme_data.dart';
import 'package:tipitaka_pali/services/country_service.dart';
import 'package:tipitaka_pali/utils/platform_info.dart';

enum PageTheme {
  light,
  medium,
  dark,
}

enum TextDisplayMode { paliOnly, paliAndTranslation, translationOnly }

// preference names
const String localeValPref = "localeVal";
const String themeIndexPref = "themeIndex";
const String themeNamePref = "themeNamePref";
const String darkThemeOnPref = "darkThemeOn";
const String readerFontSizePref = "fontSize";
const String uiFontSizePref = "ui_fontSize";
const String dictionaryFontSizePref = "dictionaryFontSize";
const String databaseVersionPref = "databaseVersion";
const String isDatabaseSavedPref = "isDatabaseSaved";
const String isShowAlternatePaliPref = 'showAlternatePali';
const String isShowPtsNumberPref = 'showPtsNumber';
const String isShowThaiNumberPref = 'showThaiNumber';
const String isShowVriNumberPref = 'showVriNumber';
const String currentScriptLocaleCodePref = 'currentScriptLocaleCode';
const String queryModePref = 'queryMode';
const String wordDistancePref = 'wordDistance';
const String isPeuPref = "isPeuOn";
const String isDpdPref = "isDpdOn";
const String selectedPageColorPref = "selectedPageColor";
const String pagePaperPref = "pagePaper";
const String darkPagePaperPref = "darkPagePaper";
const String databaseDirPathPref = "databaseDirPath";
const String saveClickToClipboardPref = "saveClickToClipbard";
const String multiTabModePref = "multiTabMode";
const String animationSpeedPref = "animationSpeed";
const String selectedMainCategoryFiltersPref = "selectedMainCategoryFilters";
const String selectedSubCategoryFiltersPref = "selectedSubCategoryFilters";
const String tabsVisiblePref = "tabsVisible";
const String controlBarShowPref = "controlBarShow";
const String isFuzzyPref = "isFuzzy";
const String newTabAtEnd = 'newTabAtEnd';
const String isDpdGrammarOnPref = "isDpdGrammarOn";
const String alwaysShowDpdSplitterPref = "alwasyShowDpdSplitter";
const String numberBooksOpenedPref = "numberBooksOpened";
const String numberWordsLookedUpPref = "numberWordsLookedUp";
const String okToRatePref = "okToRate";
const String multiHighlightPref = "singleHighlight";
const String expandedBookListPref = "expandedBookList";
const String bookListAsTreePref = "bookListAsTree";
const String bookListViewPref = "bookListView";
const String readingPlaceBookPref = "readingPlaceBook";
const String readingPlaceBookNamePref = "readingPlaceBookName";
const String readingPlacePagePref = "readingPlacePage";
const String searchSnippetWordsPref = "searchSnippetWords";
const String messagePref = "message";
const String messageDatePref = "messageDate";
const String lastDateCheckedMessagePref = "lastDateCheckedMessage";
const String versionNumberPref = "versionNumber";
const String keyBookViewModeIndex = 'book_view_mode';
const String emailPref = 'username';
const String passwordPref = 'password';
const String isSignedInPref = 'isSignedIn'; // true if user is signed in
const String lastSyncDatePref = 'lastSyncDate';
const String disableVelthuisPref = 'disableVelthuis';
const String persitentSearchFilterPref = 'persistentSearchFilter';
const String useM3Pref = 'useM3';
const String romanFontNamePref = "romanFontName";
const String romanFontFilesPref = "romanFontFiles";
const String oldPasswordPref = 'oldPassword';
const String oldUsernamePref = 'oldUsername';
const String hideScrollbarPref = 'hideScrollbar';
const String hideTtsControlsPref = 'hideTtsControls';
const String hideIPAPref = 'hideIPA';
const String hideSanskritPref = 'hideSanskrit';
const String panelWidthKey = 'panelWidth';
const String openRouterApiKeyPref = "openRouterApiKey";
const String openRouterPromptPref = 'openRouterPrompt';
const String aiHeavyModelPref = 'aiHeavyModel';
const String aiLightModelPref = 'aiLightModel';
const String openRouterHeavyModelPref = 'openRouterHeavyModel';
const String openRouterLightModelPref = 'openRouterLightModel';

const String openRouterPromptKeyPref = 'openRouterPromptKey';
const String useCumAlgoPref = 'useCumAlgo';
const String aiProviderModePref = 'aiProviderMode';
const String aiSponsoredHeavyModelPref = 'aiSponsoredHeavyModel';
const String aiSponsoredLightModelPref = 'aiSponsoredLightModel';
const String aiSponsoredProviderPref = 'aiSponsoredProvider';
const String aiSponsoredIsBlacklistedCountryPref =
    'aiSponsoredIsBlacklistedCountry';

const String aiSponsoredInitialModelPref = 'aiSponsoredInitialModel';
const String aiSponsoredTriesLeftPref = 'aiSponsoredTriesLeft';
const String aiSponsoredResetDatePref = 'aiSponsoredResetDate_v2';
const String geminiDirectApiKeyPref = 'geminiDirectApiKey';
const String aiMaxResultsPref = 'aiMaxResults';
const String windowWidthPref = "windowWidth";
const String windowHeightPref = "windowHeight";
const String windowXPref = "windowX";
const String windowYPref = "windowY";
const String paliTextColorPref = "paliTextColor";
const String translationColorPref = "translationColor";
const String activeLanguagesPref = "activeLanguages";
const String ttsLanguagesPref = "ttsLanguages";
const String ttsSpeedPref = "ttsSpeed";
const String ttsPaliSpeedPref = "ttsPaliSpeed";
const String ttsPaliVoicePref = "ttsPaliVoice";
const String knownLanguagesPref = "knownLanguages";
const String languageChoiceMadePref = "languageChoiceMade";
const String translationTermsAcceptedPref = "translationTermsAccepted";
const String textDisplayModePref = "textDisplayMode";
const String isPaliBoldPref = "isPaliBold";
const String isTranslationItalicPref = "isTranslationItalic";
const String sideBySidePref = "sideBySide";
const String xrayPref = "xray";
const String copyFormattedPref = "copyFormatted";
const String xrayNoticeShownPref = "xrayNoticeShown";
const String paperOfferShownPref = "paperOfferShown";
const String fontNoticeShownPref = "fontNoticeShown";
const String sangahaFixedPref = "sangahaFixed";
const String hideTranslationNagPref = "hideTranslationNag";
const String updateCheckedOnPref = "updateCheckedOn";
const String latestBuildPref = "latestBuild";
const String updateDismissedBuildPref = "updateDismissedBuild";
const String homeVideoUrlPref = "homeVideoUrl";
const String homeVideoTitlePref = "homeVideoTitle";
const String homeVideoDismissedPref = "homeVideoDismissed";
const String homeVideosPref = "homeVideos";
const String pageMarginPref = "pageMargin";
const String lineSpacingPref = "lineSpacing";
const String hideAiSearchNagPref = "hideAiSearchNag";
const String aiTermsOfServicePref = "aiTermsOfService";
const String quoteListPref = "quoteList";
const String restoreTabsPref = "restoreTabs";
const String savedTabsPref = "savedTabs";
const String foldedDictionariesPref = "foldedDictionaries";

// default pref values
const int defaultLocaleVal = 0;
const int defaultThemeIndex = 12;
const String defaultThemeName = '';
const int defaultAiMaxResults = 60;
const int defaultSponsoredTries = 10;

const bool defaultDarkThemeOn = false;
//ToDo something is not right with release and font size
const int defaultReaderFontSize = 14;
const double defaultUiFontSize = 14.0;
const int defaultDictionaryFontSize = 14;
const int defaultDatabaseVersion = 1;
const bool defaultIsDatabaseSaved = false;
const bool defaultShowAlternatePali = false;
const bool defaultShowPTSNumber = false;
const bool defaultShowThaiNumber = false;
const bool defaultShowVRINumber = false;
const String defaultScriptLanguage = 'ro';
const int defaultQueryModeIndex = 0;
const int defaultWordDistance = 10;
const bool defaultIsPeuOn = true;
const bool defaultIsDpdOn = true;
int defaultSelectedPageColor = 0;
const String defaultDatabaseDirPath = "";
const bool defaultSaveClickToClipboard = false;
const bool defaultmultiTabMode = false;
const double defaultAnimationSpeed = 400;
const int defaultTabsVisible = 3;
const bool defaultControlBarShow = true;
const bool defaultIsFuzzy = true;
const bool defaultNewTabAtEnd = false;
const bool defaultIsDpdGrammarOn = true;
const bool defaultAlwaysShowDpdSplitter = true;
const int defaultNumberBooksOpened = 0;
const int defaultNumberWordsLookedUp = 0;
const bool defaultOkToRate = true;
const bool defaultMultiHighlight = false;
const bool defaultExpandedBookList = false;
const String defaultMessage = "";
const String defaultMessageDate = "20230701";
const String defaultLastDateCheckedMessage = "20230701";
const String defaultVersionNumber = "2.3.4+53";
const int defaultBookViewMode = 0; // horizontal
const String defaultEmail = '';
const String defaultPassword = '';
const bool defaultIsSignedIn = false;
const String defaltLastSyncDate = '197001010000';
const bool defaultDisableVelthuis = false;
const bool defaultPersitentSearchFilter = false;
const bool defaultUseM3 = true;
const String defaultRomanFontName = "Gentium Plus";
const String defaultOldPassword = '';
const String defaultOldUsername = '';
// Hidden on phones and tablets, where the text is scrolled by touch and the
// bar takes room from it; shown on computers.
final bool defaultHideScrollbar = PlatformInfo.isMobile;
const bool defaultHideTtsControls = false;
const bool defaultHideIPA = true;
const bool defaultHideSanskrit = true;
const double defaultPanelWidth = 350;
const String defaultOpenRouterPromptKey = 'line_by_line';
const String defaultOpenRouterApiKey = "";
const double defaultWindowWidth = 1000.0;
const double defaultWindowHeight = 800.0;
const int defaultPaliTextColor = 0xFF000000; // Black
const int defaultTranslationColor = 0xFF1565C0; // Blue (Colors.blue[800])
// 0 = Pali Only, 1 = Pali & Translation, 2 = Translation Only
const TextDisplayMode defaultTextDisplayMode =
    TextDisplayMode.paliAndTranslation; // Default to Pali & Translation
const bool defaultIsPaliBold =
    false; // Defaulting to true to match current behavior
// The look's translations are italic; a reader may turn that off.
const bool defaultIsTranslationItalic = true;
const bool defaultSangahaFixed = false;
const bool defaultHideTranslationNag = false;
const bool defaultHideAiSearchNag = false;
const String defaultQuoteList = "verses";
const bool defaultRestoreTabs = false;
const bool defaultAiTermsOfService = false;

const String defaultOpenRouterPrompt = """
Translate the following Pāḷi into clean, readable HTML.
Translate sentence by sentence.
Use <b> for Pāḷi line and <br> to separate lines. Normal text for English. Do not translate common terms like Nibbāna, mettā, or dukkha.
Output only HTML. Do not explain.
""";
const String defaultAiHeavyModel = "";
const String defaultAiLightModel = "";
const String defaultOpenRouterHeavyModel = "";
const String defaultOpenRouterLightModel = "";

List<String> defaultSelectedMainCategoryFilters = [
  "mula",
  "annya",
  "attha",
  "tika"
];
List<String> defultSelectedSubCategoryFilters = [
  "_vi",
  "_di",
  "_ma",
  "_sa",
  "_an",
  "_ku",
  "_bi",
  "_pe"
];

class Prefs {
  // prevent object creation
  Prefs._();
  static late final SharedPreferences instance;

  static Future<SharedPreferences> init() async =>
      instance = await SharedPreferences.getInstance();

  // get and set the default member values if null
  static int get localeVal =>
      instance.getInt(localeValPref) ?? defaultLocaleVal;
  static set localeVal(int value) => instance.setInt(localeValPref, value);

  static int get themeIndex =>
      instance.getInt(themeIndexPref) ?? lacquerThemeIndex;

  /// The theme of a new install: Lacquer, the redesign's cream and brown.
  static int get lacquerThemeIndex {
    final i = myFlexSchemes.indexWhere((s) => s.name == MyThemes.lacquerName);
    return i < 0 ? defaultThemeIndex : i;
  }
  static set themeIndex(int value) => instance.setInt(themeIndexPref, value);

  static String get themeName =>
      instance.getString(themeNamePref) ?? defaultThemeName;
  static set themeName(String value) =>
      instance.setString(themeNamePref, value);

  static bool get darkThemeOn =>
      instance.getBool(darkThemeOnPref) ?? defaultDarkThemeOn;
  static set darkThemeOn(bool value) =>
      instance.setBool(darkThemeOnPref, value);

  static int get readerFontSize =>
      instance.getInt(readerFontSizePref) ?? defaultReaderFontSize;
  static set readerFontSize(int value) =>
      instance.setInt(readerFontSizePref, value);

  static double get uiFontSize =>
      instance.getDouble(uiFontSizePref) ?? defaultUiFontSize;
  static set uiFontSize(double value) =>
      instance.setDouble(uiFontSizePref, value);

  static int get dictionaryFontSize =>
      instance.getInt(dictionaryFontSizePref) ?? defaultDictionaryFontSize;
  static set dictionaryFontSize(int value) =>
      instance.setInt(dictionaryFontSizePref, value);

  static bool get aiTermsOfService =>
      instance.getBool(aiTermsOfServicePref) ?? defaultAiTermsOfService;
  static set aiTermsOfService(bool value) =>
      instance.setBool(aiTermsOfServicePref, value);

  static int get databaseVersion =>
      instance.getInt(databaseVersionPref) ?? defaultDatabaseVersion;
  static set databaseVersion(int value) =>
      instance.setInt(databaseVersionPref, value);

  static bool get isDatabaseSaved =>
      instance.getBool(isDatabaseSavedPref) ?? defaultIsDatabaseSaved;
  static set isDatabaseSaved(bool value) =>
      instance.setBool(isDatabaseSavedPref, value);

  static bool get isShowAlternatePali =>
      instance.getBool(isShowAlternatePaliPref) ?? defaultShowAlternatePali;
  static set isShowAlternatePali(bool value) =>
      instance.setBool(isShowAlternatePaliPref, value);

  static bool get isShowPtsNumber =>
      instance.getBool(isShowPtsNumberPref) ?? defaultShowPTSNumber;
  static set isShowPtsNumber(bool value) =>
      instance.setBool(isShowPtsNumberPref, value);

  static bool get isShowThaiNumber =>
      instance.getBool(isShowThaiNumberPref) ?? defaultShowThaiNumber;
  static set isShowThaiNumber(bool value) =>
      instance.setBool(isShowThaiNumberPref, value);

  static bool get isShowVriNumber =>
      instance.getBool(isShowVriNumberPref) ?? defaultShowVRINumber;
  static set isShowVriNumber(bool value) =>
      instance.setBool(isShowVriNumberPref, value);

  static String get currentScriptLanguage =>
      instance.getString(currentScriptLocaleCodePref) ?? defaultScriptLanguage;
  static set currentScriptLanguage(String value) =>
      instance.setString(currentScriptLocaleCodePref, value);

  static int get queryModeIndex =>
      instance.getInt(queryModePref) ?? defaultQueryModeIndex;
  static set queryModeIndex(int value) => instance.setInt(queryModePref, value);

  static int get wordDistance =>
      instance.getInt(wordDistancePref) ?? defaultWordDistance;
  static set wordDistance(int value) =>
      instance.setInt(wordDistancePref, value);

  static bool get isPeuOn => instance.getBool(isPeuPref) ?? defaultIsPeuOn;
  static set isPeuOn(bool value) => instance.setBool(isPeuPref, value);

  static bool get isDpdOn => instance.getBool(isDpdPref) ?? defaultIsDpdOn;
  static set isDpdOn(bool value) => instance.setBool(isDpdPref, value);

  static PageTheme get selectedPageTheme =>
      PageTheme.values[instance.getInt(selectedPageColorPref) ?? 0];

  static set selectedPageTheme(PageTheme theme) =>
      instance.setInt(selectedPageColorPref, theme.index);

  /// The paper of the page, by its place in [pagePapers]. The medium and
  /// the dark page each keep a choice of their own; on the dark page the
  /// first is no paper, the black page.
  static int get pagePaper {
    final i = instance.getInt(_pagePaperKey) ?? 0;
    return i < pagePapers.length ? i : 0;
  }

  static set pagePaper(int value) => instance.setInt(_pagePaperKey, value);

  static String get _pagePaperKey => selectedPageTheme == PageTheme.dark
      ? darkPagePaperPref
      : pagePaperPref;

  /// The paper the text is read on, or null on a page with none: the
  /// light page, and the dark page left black.
  static PagePaper? get paper => switch (selectedPageTheme) {
        PageTheme.light => null,
        PageTheme.medium => pagePapers[pagePaper],
        PageTheme.dark => pagePaper == 0 ? null : pagePapers[pagePaper],
      };

  /// Whether the text is read light on dark. Not so in the dark theme with
  /// a paper: the app around the page is dark, the page itself is not.
  static bool get pageIsDark => darkThemeOn && paper == null;

  static String get databaseDirPath =>
      instance.getString(databaseDirPathPref) ?? defaultDatabaseDirPath;
  static set databaseDirPath(String value) =>
      instance.setString(databaseDirPathPref, value);

  static bool get saveClickToClipboard =>
      instance.getBool(saveClickToClipboardPref) ?? defaultSaveClickToClipboard;
  static set saveClickToClipboard(bool value) =>
      instance.setBool(saveClickToClipboardPref, value);

  static bool get multiTabMode =>
      instance.getBool(multiTabModePref) ?? defaultmultiTabMode;
  static set multiTabMode(bool value) =>
      instance.setBool(multiTabModePref, value);

  static double get animationSpeed =>
      instance.getDouble(animationSpeedPref) ?? defaultAnimationSpeed;
  static set animationSpeed(double value) =>
      instance.setDouble(animationSpeedPref, value);

  static List<String> get selectedMainCategoryFilters =>
      instance.getStringList(selectedMainCategoryFiltersPref) ??
      defaultSelectedMainCategoryFilters;
  static set selectedMainCategoryFilters(List<String> value) =>
      instance.setStringList(selectedMainCategoryFiltersPref, value);

  static List<String> get selectedSubCategoryFilters =>
      instance.getStringList(selectedSubCategoryFiltersPref) ??
      defultSelectedSubCategoryFilters;
  static set selectedSubCategoryFilters(List<String> value) =>
      instance.setStringList(selectedSubCategoryFiltersPref, value);

  static int get tabsVisible =>
      instance.getInt(tabsVisiblePref) ?? defaultTabsVisible;
  static set tabsVisible(int value) => instance.setInt(tabsVisiblePref, value);

  static bool get controlBarShow =>
      instance.getBool(controlBarShowPref) ?? defaultControlBarShow;
  static set controlBarShow(bool value) =>
      instance.setBool(controlBarShowPref, value);

  static bool get isFuzzy => instance.getBool(isFuzzyPref) ?? defaultIsFuzzy;
  static set isFuzzy(bool value) => instance.setBool(isFuzzyPref, value);

  static bool get isNewTabAtEnd =>
      instance.getBool(newTabAtEnd) ?? defaultNewTabAtEnd;
  static set isNewTabAtEnd(bool value) => instance.setBool(newTabAtEnd, value);

  static bool get isDpdGrammarOn =>
      instance.getBool(isDpdGrammarOnPref) ?? defaultIsDpdGrammarOn;
  static set isDpdGrammarOn(bool value) =>
      instance.setBool(isDpdGrammarOnPref, value);

  static bool get alwaysShowDpdSplitter =>
      instance.getBool(alwaysShowDpdSplitterPref) ??
      defaultAlwaysShowDpdSplitter;
  static set alwaysShowDpdSplitter(bool value) =>
      instance.setBool(alwaysShowDpdSplitterPref, value);

  // Get and set the default member values if null
  static int get numberBooksOpened =>
      instance.getInt(numberBooksOpenedPref) ?? defaultNumberBooksOpened;

  static set numberBooksOpened(int value) =>
      instance.setInt(numberBooksOpenedPref, value);

  static int get numberWordsLookedUp =>
      instance.getInt(numberWordsLookedUpPref) ?? defaultNumberWordsLookedUp;

  static set numberWordsLookedUp(int value) =>
      instance.setInt(numberWordsLookedUpPref, value);

  static bool get okToRate => instance.getBool(okToRatePref) ?? defaultOkToRate;

  static set okToRate(bool value) => instance.setBool(okToRatePref, value);

  // Add getter and setter for singleHighlight
  static bool get multiHighlight =>
      instance.getBool(multiHighlightPref) ?? defaultMultiHighlight;
  static set multiHighlight(bool value) =>
      instance.setBool(multiHighlightPref, value);

  static bool get expandedBookList =>
      instance.getBool(expandedBookListPref) ?? defaultExpandedBookList;
  static set expandedBookList(bool value) =>
      instance.setBool(expandedBookListPref, value);

  /// How many words of text a search result shows around its hit, 15 to 50.
  static int get searchSnippetWords =>
      (instance.getInt(searchSnippetWordsPref) ?? 25).clamp(15, 50);
  static set searchSnippetWords(int value) =>
      instance.setInt(searchSnippetWordsPref, value.clamp(15, 50));

  /// Whether the library is shown as a compact tree rather than as cards.
  /// Kept only to start [bookListView] where the reader left it.
  static bool get bookListAsTree =>
      instance.getBool(bookListAsTreePref) ?? false;

  /// How the library lists the books: `cards`, `tree`, `baskets` (a tree by
  /// piṭaka, each with its Mūla, Aṭṭhakathā and Ṭīkā) or `layers` (the Mūla
  /// view: Mūla, Aṭṭhakathā, Ṭīkā and Añña). The last two have no tabs.
  static String get bookListView =>
      instance.getString(bookListViewPref) ??
      (bookListAsTree ? 'tree' : 'cards');
  static set bookListView(String value) =>
      instance.setString(bookListViewPref, value);

  /// The book and page the reader was last at; see ReadingPlace.
  static String get readingPlaceBook =>
      instance.getString(readingPlaceBookPref) ?? '';
  static set readingPlaceBook(String value) =>
      instance.setString(readingPlaceBookPref, value);
  static String get readingPlaceBookName =>
      instance.getString(readingPlaceBookNamePref) ?? '';
  static set readingPlaceBookName(String value) =>
      instance.setString(readingPlaceBookNamePref, value);
  static int get readingPlacePage => instance.getInt(readingPlacePagePref) ?? 1;
  static set readingPlacePage(int value) =>
      instance.setInt(readingPlacePagePref, value);

  static String get message =>
      instance.getString(messagePref) ?? defaultMessage;
  static set message(String value) => instance.setString(messagePref, value);

  static String get messageDate =>
      instance.getString(messageDatePref) ?? defaultMessageDate;
  static set messageDate(String value) =>
      instance.setString(messageDatePref, value);

  static String get lastDateCheckedMessage =>
      instance.getString(lastDateCheckedMessagePref) ??
      defaultLastDateCheckedMessage;
  static set lastDateCheckedMessage(String value) =>
      instance.setString(lastDateCheckedMessagePref, value);

  static String get versionNumber =>
      instance.getString(versionNumberPref) ?? defaultVersionNumber;
  static set versionNumber(String value) =>
      instance.setString(versionNumberPref, value);

  static String get email => instance.getString(emailPref) ?? defaultEmail;
  static set email(String value) => instance.setString(emailPref, value);

  static String get password =>
      instance.getString(passwordPref) ?? defaultPassword;
  static set password(String value) => instance.setString(passwordPref, value);

  static bool get isSignedIn =>
      instance.getBool(isSignedInPref) ?? defaultIsSignedIn;
  static set isSignedIn(bool value) => instance.setBool(isSignedInPref, value);

  static String get lastSyncDate =>
      instance.getString(lastSyncDatePref) ?? defaltLastSyncDate;
  static set lastSyncDate(String value) =>
      instance.setString(lastSyncDatePref, value);

  static bool get disableVelthuis =>
      instance.getBool(disableVelthuisPref) ?? defaultDisableVelthuis;
  static set disableVelthuis(bool value) =>
      instance.setBool(disableVelthuisPref, value);

  static bool get persitentSearchFilter =>
      instance.getBool(persitentSearchFilterPref) ??
      defaultPersitentSearchFilter;
  static set persitentSearchFilter(bool value) =>
      instance.setBool(persitentSearchFilterPref, value);

  static bool get useM3 => instance.getBool(useM3Pref) ?? defaultUseM3;
  static set useM3(bool value) => instance.setBool(useM3Pref, value);

  static String get romanFontName =>
      instance.getString(romanFontNamePref) ?? defaultRomanFontName;
  static set romanFontName(String value) =>
      instance.setString(romanFontNamePref, value);

  /// The files of a Roman font chosen from those on the device, loaded at
  /// start. Empty for one that comes with the app.
  static List<String> get romanFontFiles =>
      instance.getStringList(romanFontFilesPref) ?? const [];
  static set romanFontFiles(List<String> value) =>
      instance.setStringList(romanFontFilesPref, value);

  /// The font chosen for Pāḷi in a script other than Roman, by the script's
  /// name ("devanagari"), and its files when it is one of the device's own.
  /// Empty for the one that comes with the app.
  static String scriptFontName(String script) =>
      instance.getString('scriptFont_$script') ?? '';
  static List<String> scriptFontFiles(String script) =>
      instance.getStringList('scriptFontFiles_$script') ?? const [];
  static void setScriptFont(String script, String name, List<String> files) {
    instance.setString('scriptFont_$script', name);
    instance.setStringList('scriptFontFiles_$script', files);
  }

  /// The font chosen for a translation, by its language ("en"), and its
  /// files. Empty to draw it in the Pāḷi font, as it always was.
  static String translationFontName(String language) =>
      instance.getString('translationFont_$language') ?? '';
  static List<String> translationFontFiles(String language) =>
      instance.getStringList('translationFontFiles_$language') ?? const [];
  static void setTranslationFont(
      String language, String name, List<String> files) {
    instance.setString('translationFont_$language', name);
    instance.setStringList('translationFontFiles_$language', files);
  }

  /// The font for the app's menus and settings, and its files. Empty for
  /// the one that goes with the app's language.
  static String get appFontName => instance.getString('appFont') ?? '';
  static List<String> get appFontFiles =>
      instance.getStringList('appFontFiles') ?? const [];
  static void setAppFont(String name, List<String> files) {
    instance.setString('appFont', name);
    instance.setStringList('appFontFiles', files);
  }

  static String get oldPassword =>
      instance.getString(oldPasswordPref) ?? defaultOldPassword;
  static set oldPassword(String value) =>
      instance.setString(oldPasswordPref, value);

  static String get oldUsername =>
      instance.getString(oldUsernamePref) ?? defaultOldUsername;
  static set oldUsername(String value) =>
      instance.setString(oldUsernamePref, value);

  static bool get hideIPA => instance.getBool(hideIPAPref) ?? defaultHideIPA;
  static set hideIPA(bool value) => instance.setBool(hideIPAPref, value);

  static bool get hideSanskrit =>
      instance.getBool(hideSanskritPref) ?? defaultHideSanskrit;
  static set hideSanskrit(bool value) =>
      instance.setBool(hideSanskritPref, value);

  static bool get hideScrollbar =>
      instance.getBool(hideScrollbarPref) ?? defaultHideScrollbar;
  static set hideScrollbar(bool value) =>
      instance.setBool(hideScrollbarPref, value);

// openRouter ai stuff
// encrypted is hidden from other callers.
  static String get openRouterApiKey {
    final encrypted = instance.getString(openRouterApiKeyPref);
    if (encrypted == null || encrypted.isEmpty) return '';
    return SimpleEncryptor("ai_secret_key_2025").decryptText(encrypted);
  }

  static set openRouterApiKey(String value) {
    final encrypted = SimpleEncryptor("ai_secret_key_2025").encryptText(value);
    instance.setString(openRouterApiKeyPref, encrypted);
  }

  static String get openRouterPromptKey =>
      instance.getString(openRouterPromptKeyPref) ?? 'translate';
  static set openRouterPromptKey(String value) =>
      instance.setString(openRouterPromptKeyPref, value);

  static String get aiHeavyModel =>
      instance.getString(aiHeavyModelPref) ?? defaultAiHeavyModel;
  static set aiHeavyModel(String value) =>
      instance.setString(aiHeavyModelPref, value);

  static String get aiLightModel =>
      instance.getString(aiLightModelPref) ?? defaultAiLightModel;
  static set aiLightModel(String value) =>
      instance.setString(aiLightModelPref, value);

  static String get openRouterHeavyModel =>
      instance.getString(openRouterHeavyModelPref) ??
      defaultOpenRouterHeavyModel;
  static set openRouterHeavyModel(String value) =>
      instance.setString(openRouterHeavyModelPref, value);

  static String get openRouterLightModel =>
      instance.getString(openRouterLightModelPref) ??
      defaultOpenRouterLightModel;
  static set openRouterLightModel(String value) =>
      instance.setString(openRouterLightModelPref, value);

  static String get openRouterKey => openRouterApiKey;
  static set openRouterKey(String value) => openRouterApiKey = value;

  static String get openRouterPrompt =>
      instance.getString(openRouterPromptPref) ?? defaultOpenRouterPrompt;

  static set openRouterPrompt(String value) =>
      instance.setString(openRouterPromptPref, value);

  static bool get useCumAlgo => instance.getBool(useCumAlgoPref) ?? false;
  static set useCumAlgo(bool value) => instance.setBool(useCumAlgoPref, value);

  static int get aiProviderMode =>
      instance.getInt(aiProviderModePref) ?? 2; // Default to 2 (Sponsored)
  static set aiProviderMode(int value) =>
      instance.setInt(aiProviderModePref, value);

  static int get activeAiProviderMode {
    int mode = aiProviderMode;
    if (mode == 0 && geminiDirectApiKey.isEmpty) return 2;
    if (mode == 1 && openRouterKey.isEmpty) return 2;
    return mode;
  }

  static String get aiSponsoredHeavyModel =>
      instance.getString(aiSponsoredHeavyModelPref) ?? '';
  static set aiSponsoredHeavyModel(String value) =>
      instance.setString(aiSponsoredHeavyModelPref, value);

  static String get aiSponsoredInitialModel =>
      instance.getString(aiSponsoredInitialModelPref) ?? '';
  static set aiSponsoredInitialModel(String value) =>
      instance.setString(aiSponsoredInitialModelPref, value);

  static String get aiSponsoredLightModel =>
      instance.getString(aiSponsoredLightModelPref) ?? '';
  static set aiSponsoredLightModel(String value) =>
      instance.setString(aiSponsoredLightModelPref, value);

  static String get aiSponsoredProvider =>
      instance.getString(aiSponsoredProviderPref) ?? '';
  static set aiSponsoredProvider(String value) =>
      instance.setString(aiSponsoredProviderPref, value);

  static bool get aiSponsoredIsBlacklistedCountry =>
      instance.getBool(aiSponsoredIsBlacklistedCountryPref) ?? false;
  static set aiSponsoredIsBlacklistedCountry(bool value) =>
      instance.setBool(aiSponsoredIsBlacklistedCountryPref, value);

  static int get aiSponsoredTriesLeft {
    final now = DateTime.now();
    final dateStr = now.year.toString() +
        '-' +
        now.month.toString() +
        '-' +
        now.day.toString();
    if (aiSponsoredResetDate != dateStr) {
      aiSponsoredResetDate = dateStr;
      instance.setInt(aiSponsoredTriesLeftPref, defaultSponsoredTries);
      return defaultSponsoredTries;
    }
    return instance.getInt(aiSponsoredTriesLeftPref) ?? defaultSponsoredTries;
  }

  static set aiSponsoredTriesLeft(int value) =>
      instance.setInt(aiSponsoredTriesLeftPref, value);

  static String get aiSponsoredResetDate =>
      instance.getString(aiSponsoredResetDatePref) ?? '';
  static set aiSponsoredResetDate(String value) =>
      instance.setString(aiSponsoredResetDatePref, value);

  static String get geminiDirectApiKey =>
      instance.getString(geminiDirectApiKeyPref) ?? '';
  static set geminiDirectApiKey(String value) =>
      instance.setString(geminiDirectApiKeyPref, value);

  static int get aiMaxResults =>
      instance.getInt(aiMaxResultsPref) ?? defaultAiMaxResults;
  static set aiMaxResults(int value) =>
      instance.setInt(aiMaxResultsPref, value);

  // Window Size and Position
  static double get windowWidth =>
      instance.getDouble(windowWidthPref) ?? defaultWindowWidth;
  static set windowWidth(double value) =>
      instance.setDouble(windowWidthPref, value);

  static double get windowHeight =>
      instance.getDouble(windowHeightPref) ?? defaultWindowHeight;
  static set windowHeight(double value) =>
      instance.setDouble(windowHeightPref, value);

  static int get paliTextColor =>
      instance.getInt(paliTextColorPref) ?? defaultPaliTextColor;
  static set paliTextColor(int value) =>
      instance.setInt(paliTextColorPref, value);

  /// Languages shown beneath the Pali, in the order they should appear.
  ///
  /// Empty means "every installed language, in the order they were found",
  /// which is what a reader gets before ever opening the setting. Order is
  /// the reader's own, the way the dictionary list is ordered.
  /// Whether the reader has been offered a translation once already.
  /// Asking again after they said no would be nagging.
  static bool get languageChoiceMade =>
      instance.getBool(languageChoiceMadePref) ?? false;
  static set languageChoiceMade(bool value) =>
      instance.setBool(languageChoiceMadePref, value);

  /// Whether the reader has agreed to the terms of the ePitaka translations,
  /// which is asked before the first one is downloaded.
  static bool get translationTermsAccepted =>
      instance.getBool(translationTermsAcceptedPref) ?? false;
  static set translationTermsAccepted(bool value) =>
      instance.setBool(translationTermsAcceptedPref, value);

  /// The translations shown beneath the Pali, in display order.
  ///
  /// A subset of what is installed: a language can be on disk and switched
  /// off, so turning it off does not mean downloading it again later.
  ///
  /// Each language once, in its first place. A list holding one twice
  /// showed every translated line twice; read this way it is repaired on
  /// devices that already have it.
  static List<String> get activeLanguages =>
      _distinct(instance.getStringList(activeLanguagesPref) ?? const []);
  static set activeLanguages(List<String> value) =>
      instance.setStringList(activeLanguagesPref, _distinct(value));

  static List<String> _distinct(List<String> codes) => codes.toSet().toList();

  /// The languages read aloud: 'pali' and translation codes. Empty until
  /// the reader first chooses, which means everything shown.
  static List<String> get ttsLanguages =>
      instance.getStringList(ttsLanguagesPref) ?? const [];
  static set ttsLanguages(List<String> value) =>
      instance.setStringList(ttsLanguagesPref, value);

  /// Reading speed, 1 for the voice's normal pace.
  static double get ttsSpeed => instance.getDouble(ttsSpeedPref) ?? 1.0;
  static set ttsSpeed(double value) => instance.setDouble(ttsSpeedPref, value);

  /// Reading speed for the Pali, which has a voice of its own, faster or
  /// slower than the translations' voices.
  static double get ttsPaliSpeed => instance.getDouble(ttsPaliSpeedPref) ?? 1.0;
  static set ttsPaliSpeed(double value) =>
      instance.setDouble(ttsPaliSpeedPref, value);

  /// Which voice reads the Pali aloud: 'kn' (Kannada) or 'si' (Sinhala).
  static String get ttsPaliVoice =>
      instance.getString(ttsPaliVoicePref) ?? 'kn';
  static set ttsPaliVoice(String value) =>
      instance.setString(ttsPaliVoicePref, value);

  /// Every language the app has seen installed, whether shown or not.
  ///
  /// Without this there is no way to tell a language the reader switched off
  /// from one that has just appeared and has never been offered. The first
  /// must stay off; the second should be shown.
  static List<String> get knownLanguages =>
      _distinct(instance.getStringList(knownLanguagesPref) ?? const []);
  static set knownLanguages(List<String> value) =>
      instance.setStringList(knownLanguagesPref, _distinct(value));

  static int get translationColor =>
      instance.getInt(translationColorPref) ?? defaultTranslationColor;
  static set translationColor(int value) =>
      instance.setInt(translationColorPref, value);

  static TextDisplayMode get textDisplayMode {
    // Default to 1 (paliAndTranslation) if nothing is saved yet
    final int index = instance.getInt(textDisplayModePref) ?? 1;
    return TextDisplayMode.values[index];
  }

  static set textDisplayMode(TextDisplayMode mode) {
    // Save the integer index of the enum
    instance.setInt(textDisplayModePref, mode.index);
  }

  static bool get isPaliBold =>
      instance.getBool(isPaliBoldPref) ?? defaultIsPaliBold;

  static set isPaliBold(bool value) => instance.setBool(isPaliBoldPref, value);

  static bool get isTranslationItalic =>
      instance.getBool(isTranslationItalicPref) ?? defaultIsTranslationItalic;
  static set isTranslationItalic(bool value) =>
      instance.setBool(isTranslationItalicPref, value);

  /// The Pāḷi and the first translation shown in two columns, rather than
  /// the translation under each sentence.
  static bool get sideBySide => instance.getBool(sideBySidePref) ?? false;
  static set sideBySide(bool value) => instance.setBool(sideBySidePref, value);

  /// Commentary links drawn under each Pali sentence they belong to.
  static bool get xray => instance.getBool(xrayPref) ?? true;
  static set xray(bool value) => instance.setBool(xrayPref, value);

  /// Cmd+C (Ctrl+C off macOS) in the reader copies with formatting; off, it
  /// copies the text alone.
  static bool get copyFormatted => instance.getBool(copyFormattedPref) ?? true;
  static set copyFormatted(bool value) =>
      instance.setBool(copyFormattedPref, value);

  /// The one-time notice that X-ray is on has been shown.
  static bool get xrayNoticeShown =>
      instance.getBool(xrayNoticeShownPref) ?? false;
  static set xrayNoticeShown(bool value) =>
      instance.setBool(xrayNoticeShownPref, value);

  /// The one-time offer of a paper page, after the X-ray notice, has been
  /// shown.
  static bool get paperOfferShown =>
      instance.getBool(paperOfferShownPref) ?? false;
  static set paperOfferShown(bool value) =>
      instance.setBool(paperOfferShownPref, value);

  /// The one-time notice of the TPR Indic Roman fonts, after the paper
  /// offer, has been shown.
  static bool get fontNoticeShown =>
      instance.getBool(fontNoticeShownPref) ?? false;
  static set fontNoticeShown(bool value) =>
      instance.setBool(fontNoticeShownPref, value);

  static bool get sangahaFixed =>
      instance.getBool(sangahaFixedPref) ?? defaultSangahaFixed;
  static set sangahaFixed(bool value) =>
      instance.setBool(sangahaFixedPref, value);

  /// The day the latest build was last read from messages.json (yyyymmdd),
  /// and the build read: see UpdateCheck.
  static String get updateCheckedOn =>
      instance.getString(updateCheckedOnPref) ?? '';
  static set updateCheckedOn(String value) =>
      instance.setString(updateCheckedOnPref, value);
  static int get latestBuild => instance.getInt(latestBuildPref) ?? 0;
  static set latestBuild(int value) => instance.setInt(latestBuildPref, value);

  /// The latest build when the reader put the update button away: it stays
  /// away until a newer one is out.
  static int get updateDismissedBuild =>
      instance.getInt(updateDismissedBuildPref) ?? 0;
  static set updateDismissedBuild(int value) =>
      instance.setInt(updateDismissedBuildPref, value);

  /// The home-screen video named in messages.json (general.video), as last
  /// read; empty when there is none. See UpdateCheck.
  static String get homeVideoUrl => instance.getString(homeVideoUrlPref) ?? '';
  static set homeVideoUrl(String value) =>
      instance.setString(homeVideoUrlPref, value);
  static String get homeVideoTitle =>
      instance.getString(homeVideoTitlePref) ?? '';
  static set homeVideoTitle(String value) =>
      instance.setString(homeVideoTitlePref, value);

  /// The space at each side of the text on the page, in pixels, as set
  /// with the margins button beside the tabs. Listened to, so the open
  /// pages follow it at once. At least [minPageMargin], which leaves room
  /// for the read-aloud mark in the margin.
  static const double minPageMargin = 18;
  /// As wide as the redesign's, with the read-aloud mark well clear of the
  /// text.
  static const double defaultPageMargin = 34;
  static const double maxPageMargin = 120;
  static ValueNotifier<double>? _pageMargin;
  static ValueNotifier<double> get pageMargin => _pageMargin ??= ValueNotifier(
      (instance.getDouble(pageMarginPref) ?? defaultPageMargin)
          .clamp(minPageMargin, maxPageMargin))
    ..addListener(() =>
        instance.setDouble(pageMarginPref, _pageMargin!.value));

  /// The space between lines on the page, as a multiple of the text size;
  /// the redesign's 1.48 unless the reader changes it in Appearance.
  static const double minLineSpacing = 1.2;
  static const double maxLineSpacing = 2.5;
  static ValueNotifier<double>? _lineSpacing;
  static ValueNotifier<double> get lineSpacing => _lineSpacing ??=
      ValueNotifier((instance.getDouble(lineSpacingPref) ?? 1.48)
          .clamp(minLineSpacing, maxLineSpacing))
        ..addListener(() =>
            instance.setDouble(lineSpacingPref, _lineSpacing!.value));

  /// Every video in messages.json (general.videos), as a JSON list of
  /// {url, title}, newest first; empty until read. See UpdateCheck.videos.
  static String get homeVideos => instance.getString(homeVideosPref) ?? '';
  static set homeVideos(String value) =>
      instance.setString(homeVideosPref, value);

  /// The video URL the reader put in the bin: a new video brings it back.
  static String get homeVideoDismissed =>
      instance.getString(homeVideoDismissedPref) ?? '';
  static set homeVideoDismissed(String value) =>
      instance.setString(homeVideoDismissedPref, value);

  static bool get hideTranslationNag =>
      instance.getBool(hideTranslationNagPref) ?? defaultHideTranslationNag;
  static set hideTranslationNag(bool value) =>
      instance.setBool(hideTranslationNagPref, value);

  static bool get hideAiSearchNag =>
      instance.getBool(hideAiSearchNagPref) ?? defaultHideAiSearchNag;
  static set hideAiSearchNag(bool value) =>
      instance.setBool(hideAiSearchNagPref, value);

  // The home screen's quote: which list it comes from, and for each list
  // the quote (its day number) the reader is on and the date (yyyy-m-d) it
  // was last shown.
  static String get quoteList =>
      instance.getString(quoteListPref) ?? defaultQuoteList;
  static set quoteList(String value) =>
      instance.setString(quoteListPref, value);

  // Whether to offer, at startup, to reopen the books that were open, and
  // those books (JSON: their ids, names and pages, and the selected one).
  static bool get restoreTabs =>
      instance.getBool(restoreTabsPref) ?? defaultRestoreTabs;
  static set restoreTabs(bool value) =>
      instance.setBool(restoreTabsPref, value);

  // The dictionaries folded to their heading in the dictionary view, by
  // the name on the heading.
  static List<String> get foldedDictionaries =>
      instance.getStringList(foldedDictionariesPref) ?? const [];
  static set foldedDictionaries(List<String> value) =>
      instance.setStringList(foldedDictionariesPref, value);

  static String? get savedTabs => instance.getString(savedTabsPref);
  static set savedTabs(String? value) => value == null
      ? instance.remove(savedTabsPref)
      : instance.setString(savedTabsPref, value);

  static int? quoteDay(String list) => instance.getInt('quoteDay_$list');
  static void setQuoteDay(String list, int day) =>
      instance.setInt('quoteDay_$list', day);

  static String? quoteDate(String list) =>
      instance.getString('quoteDate_$list');
  static void setQuoteDate(String list, String date) =>
      instance.setString('quoteDate_$list', date);

  // We return nullable double? for X and Y.
  // If null, the window manager will know to center the window default.
  static double? get windowX => instance.getDouble(windowXPref);
  static set windowX(double? value) =>
      instance.setDouble(windowXPref, value ?? 0.0);

  static double? get windowY => instance.getDouble(windowYPref);
  static set windowY(double? value) =>
      instance.setDouble(windowYPref, value ?? 0.0);

  // ===========================================================================
  // Helpers

  static Color getChosenColor(BuildContext context) {
    switch (Prefs.selectedPageTheme) {
      case PageTheme.light:
        return Look.page(dark: false);
      case PageTheme.medium:
        return pagePapers[pagePaper].color ?? Look.parchment();
      case PageTheme.dark:
        return paper?.color ?? Look.page(dark: true);
    }
  }

  /// The page behind the text: [getChosenColor], with the paper's texture
  /// over it when the medium page has a textured paper.
  static BoxDecoration getPageDecoration(BuildContext context) {
    final asset = paper?.asset;
    return BoxDecoration(
      color: getChosenColor(context),
      image: asset == null
          ? null
          : DecorationImage(
              image: AssetImage(asset),
              repeat: ImageRepeat.repeat,
              alignment: Alignment.topLeft,
              // One pixel of the texture to one of the screen, so its grain
              // stays sharp.
              scale: MediaQuery.devicePixelRatioOf(context),
            ),
    );
  }

  static bool isUsageAttained() {
    return (numberBooksOpened > maxBooksOpened &&
            numberWordsLookedUp > maxWordsLookedUp) &&
        okToRate;
  }

  static int get bookViewModeIndex =>
      instance.getInt(keyBookViewModeIndex) ?? defaultBookViewMode;

  static set bookViewModeIndex(int value) =>
      instance.setInt(keyBookViewModeIndex, value);

  static double get panelWidth =>
      instance.getDouble(panelWidthKey) ?? defaultPanelWidth;
  static set panelWidth(double value) =>
      instance.setDouble(panelWidthKey, value);
  static Future<void> fetchSponsoredModelConfig() async {
    try {
      final cacheBuster = DateTime.now().millisecondsSinceEpoch;
      final url = Uri.parse(
          'https://cdn.jsdelivr.net/gh/bksubhuti/tipitaka-pali-reader@master/lib/data/ai_model_config.json?v=$cacheBuster');
      final response = await http.get(url, headers: {
        'Cache-Control': 'no-cache',
      }).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Fetch country code to handle sanctioned/blocked countries
        final countryCode = await CountryService.getCountryCode();
        final blockedCountries = {'MM', 'CN', 'RU', 'CU', 'IR', 'KP', 'SY'};
        final isBlocked = countryCode != null &&
            blockedCountries.contains(countryCode.toUpperCase());

        if (isBlocked) {
          aiSponsoredIsBlacklistedCountry = true;
          // Use Blacklist config if available, otherwise fallback to default
          if (data['heavyBlacklist'] != null) {
            aiSponsoredHeavyModel = data['heavyBlacklist'];
          } else if (data['heavy'] != null) {
            aiSponsoredHeavyModel = data['heavy'];
          }

          if (data['lightBlacklist'] != null) {
            aiSponsoredLightModel = data['lightBlacklist'];
          } else if (data['light'] != null) {
            aiSponsoredLightModel = data['light'];
          }

          if (data['initialModelBlacklist'] != null) {
            aiSponsoredInitialModel = data['initialModelBlacklist'];
          } else if (data['initialModel'] != null) {
            aiSponsoredInitialModel = data['initialModel'];
          }

          if (data['providerBlacklist'] != null) {
            aiSponsoredProvider = data['providerBlacklist'];
          } else if (data['provider'] != null) {
            aiSponsoredProvider = data['provider'];
          }
        } else {
          aiSponsoredIsBlacklistedCountry = false;
          // Use Allow config if available, otherwise fallback to default
          if (data['heavyAllow'] != null) {
            aiSponsoredHeavyModel = data['heavyAllow'];
          } else if (data['heavy'] != null) {
            aiSponsoredHeavyModel = data['heavy'];
          }

          if (data['lightAllow'] != null) {
            aiSponsoredLightModel = data['lightAllow'];
          } else if (data['light'] != null) {
            aiSponsoredLightModel = data['light'];
          }

          if (data['initialModelAllow'] != null) {
            aiSponsoredInitialModel = data['initialModelAllow'];
          } else if (data['initialModel'] != null) {
            aiSponsoredInitialModel = data['initialModel'];
          }

          if (data['providerAllow'] != null) {
            aiSponsoredProvider = data['providerAllow'];
          } else if (data['provider'] != null) {
            aiSponsoredProvider = data['provider'];
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch sponsored model config: $e');
    }
  }
}
