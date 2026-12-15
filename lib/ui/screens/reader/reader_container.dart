import '../../widgets/aa_icon_path.dart';
import '../../widgets/appearance_panel.dart';
import 'package:tipitaka_pali/ui/screens/home/tipitaka_page.dart';
import 'package:tipitaka_pali/providers/navigation_provider.dart';
import 'package:tipitaka_pali/data/flex_theme_data.dart';
import '../../widgets/update_button.dart';
import '../../widgets/home_video_button.dart';
import 'package:tipitaka_pali/ui/widgets/tpr_research_card.dart';
import 'widgets/quote_of_day.dart';
import 'widgets/home_shortcuts.dart';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:ms_material_color/ms_material_color.dart';
import 'package:provider/provider.dart';
import 'package:tabbed_view/tabbed_view.dart';
import 'package:tipitaka_pali/services/database/database_helper.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tipitaka_pali/l10n/app_localizations.dart';
import 'package:tipitaka_pali/ui/screens/settings/download_view.dart';
import 'package:tipitaka_pali/routes.dart';
import 'package:tipitaka_pali/ui/screens/reader/mobile_reader_container.dart';
import 'package:tipitaka_pali/utils/font_utils.dart';

import '../../../business_logic/models/book.dart';
import '../../../services/provider/script_language_provider.dart';
import '../../../services/provider/theme_change_notifier.dart';
import '../../../utils/pali_script.dart';
import '../../../utils/platform_info.dart';
import '../home/openning_books_provider.dart';
import '../home/search_page/search_page.dart';
import 'reader.dart';
import 'package:tipitaka_pali/data/page_papers.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/ui/widgets/paper_background.dart';

class ReaderContainer extends StatefulWidget {
  const ReaderContainer({super.key});

  @override
  State<ReaderContainer> createState() => _ReaderContainerState();
}

class _ReaderContainerState extends State<ReaderContainer> {
  final Map<String, bool> tabsVisibility = {};
  TabbedViewController? _tabController;
  final Map<String, TabData> _tabDataCache = {};

  // With the sentence data, translations are language files chosen in
  // Settings › Translations; the old English extension is not offered.
  /// Whether to leave out the old "Install English Translations" button.
  ///
  /// The database is opened first. Asked before it was, the sentence data
  /// read as absent, since it is attached as the database opens, and the
  /// button stayed on the home screen of a reader with English installed.
  Future<bool> _hasTranslationExtension() async {
    await DatabaseHelper().database;
    return DatabaseHelper.sentenceDataAvailable ||
        await DatabaseHelper.hasTranslations();
  }

  /// The home screen, as a small house tab before the books' tabs, as on
  /// a phone: the quote and shortcuts stay a click away with books open.
  /// Opening or selecting a book leaves it.
  bool _home = false;
  int _bookCount = 0;
  late final TabData _homeTab = TabData(
      text: '',
      closable: false,
      // Light on the band, in the theme's colour when chosen, as the tabs'
      // names are.
      leading: (context, status) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(Icons.home_outlined,
                size: 20,
                color: status == TabStatus.selected
                    ? Look.heading(dark: Prefs.pageIsDark)
                    : Look.barAccent()),
          ));
  /// The + after the last tab, as in a browser: it opens the library, for
  /// a book to open in a tab of its own. Never selected.
  late final TabData _newTab = TabData(
      text: '',
      closable: false,
      leading: (context, status) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Tooltip(
                message: AppLocalizations.of(context)!.openBook,
                child: Icon(Icons.add, size: 22, color: Look.barAccent())),
          ));
  /// The New tab the + opens, before it: the Tipiṭaka in wide columns, for
  /// a book to open. [_picker] while it is there, [_onPicker] while it is
  /// the tab shown. A book opened from it takes its place.
  bool _picker = false;
  bool _onPicker = false;
  late final TabData _pickerTab =
      TabData(text: AppLocalizations.of(context)!.newTab, closable: true);

  Widget _pickerView() => PaperBackground(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1400),
                child: TipitakaPage(
                    onOpened: () => setState(() => _picker = _onPicker = false))),
          ),
        ),
      );

  late final OpenningBooksProvider _openBooks =
      context.read<OpenningBooksProvider>();

  void _leaveHome() {
    if (!mounted || !(_home || _onPicker)) return;
    setState(() {
      _home = false;
      if (_onPicker) _picker = _onPicker = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _openBooks.selectionChanges.addListener(_leaveHome);
  }

  @override
  void dispose() {
    _openBooks.selectionChanges.removeListener(_leaveHome);
    super.dispose();
  }

  Widget readerAt(int i, List<Map<String, dynamic>> books) {
    final current = books[i];
    final book = current['book'] as Book;
    final currentPage = current['current_page'] as int?;
    final textToHighlight = current['text_to_highlight'] as String?;
    final queryMode = current['query_mode'] as QueryMode?;

    var reader = Reader(
      book: book,
      initialPage: currentPage,
      textToHighlight: textToHighlight,
      queryMode: queryMode,
      bookViewMode: BookViewMode.horizontal, // horizontal for desktop
      bookUuid: current['uuid'],
    );
    return reader;
  }

  @override
  Widget build(BuildContext context) {
    final multiWindowMode = Prefs.multiTabMode &&
        (PlatformInfo.isDesktop || Mobile.isTablet(context));

    // TODO: There are two states, empty state and data state
    // only rebuild when states are not equal.
    // when previous and new state is same,
    // add new books to tabbed view by TabbedViewController
    final openedBookProvider = context.watch<OpenningBooksProvider>();
    final books = openedBookProvider.books;
    // A book opened: it is shown, not the home screen.
    // With none open, the home tab is the only one, and selected.
    if (books.isEmpty) {
      _home = !_onPicker;
    } else if (books.length > _bookCount) {
      _home = false;
      if (_onPicker) _picker = _onPicker = false;
    }
    _bookCount = books.length;

    books.asMap().forEach((index, entry) {
      final uuid = entry['uuid'];
      // Newly opened tab always becomes visible and hides the last visible book
      final isActiveTab =
          Prefs.isNewTabAtEnd ? index == books.length - 1 : index == 0;

      if (isActiveTab && !tabsVisibility.containsKey(uuid)) {
        tabsVisibility[uuid] = true;

        if (books.length > Prefs.tabsVisible) {
          final booksArr =
              Prefs.isNewTabAtEnd ? books.reversed.toList() : books;
          for (var i = books.length - 1; i > 1; i--) {
            final revUuid = booksArr[i]['uuid'];
            if (tabsVisibility.containsKey(revUuid) &&
                tabsVisibility[revUuid] == true) {
              tabsVisibility[revUuid] = false;
              break;
            }
          }
        }
      }
    });

    // Multi-view turned on with books already open, or the last pane
    // hidden: the selected book is shown, rather than an empty area.
    if (multiWindowMode &&
        books.isNotEmpty &&
        !books.any((b) => tabsVisibility[b['uuid']] == true)) {
      final selected =
          openedBookProvider.selectedBookIndex.clamp(0, books.length - 1);
      tabsVisibility[books[selected]['uuid']] = true;
    }

    final tabs = books.asMap().entries.map((entry) {
      final index = entry.key;
      final book = entry.value['book'] as Book;
      final uuid = entry.value['uuid'];

      final isVisible = (tabsVisibility[uuid] ?? false) == true;
      final titleText = PaliScript.getScriptOf(
          script: context.watch<ScriptLanguageProvider>().currentScript,
          romanText: book.name);

      if (_tabDataCache.containsKey(uuid)) {
        final existingTab = _tabDataCache[uuid]!;
        existingTab.text = titleText;
        existingTab.content =
            multiWindowMode ? Container() : readerAt(index, books);
        existingTab.buttons = [
          if (multiWindowMode)
            TabButton(
                icon: IconProvider.data(
                    isVisible ? Icons.visibility : Icons.visibility_off),
                onPressed: () => {
                      setState(() {
                        tabsVisibility[uuid] = !isVisible;
                      })
                    }),
        ];
        return existingTab;
      }

      final newTab = TabData(
          text: titleText,
          content: multiWindowMode ? Container() : readerAt(index, books),
          buttons: [
            if (multiWindowMode)
              TabButton(
                  icon: IconProvider.data(
                      isVisible ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => {
                        setState(() {
                          tabsVisibility[uuid] = !isVisible;
                        })
                      }),
          ],
          keepAlive: true);
      _tabDataCache[uuid] = newTab;
      return newTab;
    }).toList();

    final primaryColor = Theme.of(context).colorScheme.primary;
    final surface = Theme.of(context).colorScheme.surfaceTint;
    final materialColor = MsMaterialColor(primaryColor.value);
    final TabbedViewThemeData themeData =
        TabbedViewThemeData.minimalist(colorSet: materialColor);
    Radius radius = const Radius.circular(8.0);
    BorderRadiusGeometry? borderRadius =
        BorderRadius.only(topLeft: radius, topRight: radius);
    themeData.tabsArea
      ..border = const Border(bottom: BorderSide(color: Colors.grey))
      ..initialGap = 0
      ..buttonsAreaDecoration = null
      ..hoverButtonBackground =
          BoxDecoration(color: primaryColor.withValues(alpha: 0.2))
      ..normalButtonColor = Theme.of(context).colorScheme.onSurface
      ..hoverButtonColor = primaryColor;

    themeData.tab
      ..margin = const EdgeInsets.only(top: 2)
      // A tab is the book's name, so in the Pāḷi font for the script shown.
      ..textStyle = TextStyle(
          color: Theme.of(context).colorScheme.onBackground,
          fontFamily: FontUtils.getfontName(
              script: context.read<ScriptLanguageProvider>().currentScript))
      ..padding = const EdgeInsets.fromLTRB(10, 4, 4, 4)
      ..buttonsOffset = 18
      ..normalButtonColor = Theme.of(context).colorScheme.onSurface
      ..hoverButtonColor = primaryColor
      ..decoration = BoxDecoration(
          shape: BoxShape.rectangle,
          color: Theme.of(context).colorScheme.background,
          border: Border.all(color: Colors.grey),
          borderRadius: borderRadius)
      ..selectedStatus.normalButtonColor = primaryColor
      ..selectedStatus.decoration = BoxDecoration(
          shape: BoxShape.rectangle,
          color: primaryColor.withValues(alpha: 0.6),
          border: Border.all(color: Colors.transparent),
          borderRadius: borderRadius)
      ..highlightedStatus.decoration = BoxDecoration(
          color: surface.withValues(alpha: 0.3),
          border: Border.all(color: Colors.transparent),
          borderRadius: borderRadius);

    // Tabs as in VS Code, in every theme: a line along the bottom of the tab
    // strip, broken under the selected tab, which is the page's own colour
    // so that it opens onto the page. Dark used to keep the line under the
    // whole strip and a box round every tab, so the selected tab had a line
    // under it too.
    {
      final dark = Prefs.darkThemeOn;
      final line = dark ? Colors.grey.shade700 : Colors.grey;
      // On the medium page the strip is a shade of the page's own colour or
      // paper, not the light grey of the light page, which showed as a
      // white band above it.
      final medium = Prefs.selectedPageTheme == PageTheme.medium;
      final page = Prefs.getChosenColor(context);
      final tabTint = medium ? pagePapers[Prefs.pagePaper].edgeTop : null;
      Color shade(double amount) =>
          Color.alphaBlend(Colors.black.withValues(alpha: amount), page);
      themeData.tabsArea
        ..border = null
        ..color = medium
            ? shade(0.05)
            : dark
                ? Colors.grey.shade900
                : const Color(0xFFf4f4f4)
        ..middleGap = 0
        ..initialGap = 0
        ..gapBottomBorder = BorderSide(color: line);

      themeData.tab
        ..margin = EdgeInsets.zero
        ..padding = const EdgeInsets.fromLTRB(8, 4, 8, 4)
        ..buttonsOffset = 4
        ..disabledButtonColor = Colors.grey
        ..normalButtonColor = Theme.of(context).colorScheme.onSurface
        ..hoverButtonColor = primaryColor
        ..decoration = BoxDecoration(
            shape: BoxShape.rectangle,
            border: Border(
              left: const BorderSide(color: Colors.transparent),
              right: const BorderSide(color: Colors.transparent),
              top: const BorderSide(color: Colors.transparent),
              bottom: BorderSide(color: line),
            ))
        ..selectedStatus.normalButtonColor = primaryColor
        ..selectedStatus.decoration = BoxDecoration(
          shape: BoxShape.rectangle,
          color: tabTint == null ? page : Color.alphaBlend(tabTint, page),
          // The paper's texture too, so the tab is of a piece with the page,
          // and as dark as the page's darkened top edge.
          image: _tabTexture(Prefs.getPageDecoration(context).image, tabTint),
          border: Border(
            left: BorderSide(color: line),
            right: BorderSide(color: line),
            top: BorderSide(color: line),
            bottom: const BorderSide(color: Colors.transparent),
          ),
        )
        ..selectedStatus.fontColor = primaryColor
        ..highlightedStatus.decoration = BoxDecoration(
          color: medium
              ? shade(0.10)
              : dark
                  ? Colors.grey.shade800
                  : const Color(0xFFdadada),
          border: Border(
            left: const BorderSide(color: Colors.transparent),
            right: const BorderSide(color: Colors.transparent),
            top: const BorderSide(color: Colors.transparent),
            bottom: BorderSide(color: line),
          ),
        );

      themeData.contentArea.decoration = BoxDecoration(
          shape: BoxShape.rectangle,
          border: Border(
              left: BorderSide(color: line),
              bottom: const BorderSide(color: Colors.transparent),
              right: const BorderSide(color: Colors.transparent),
              top: const BorderSide(color: Colors.transparent)));
    }

    // The look: a band in the theme's colour, with the selected tab in the
    // page's paper and rounded at the top, opening onto the page; the
    // others light on the band.
    {
      final dark = Prefs.darkThemeOn;
      final page = Prefs.getChosenColor(context);
      final strip = Look.strip(dark: dark);
      final onPage = Look.heading(dark: Prefs.pageIsDark);
      const radius = BorderRadius.vertical(top: Radius.circular(10));
      themeData.tabsArea
        ..color = strip
        ..border = null
        ..gapBottomBorder = BorderSide.none
        ..initialGap = 6
        ..middleGap = 2;
      themeData.tab
        // A tenth larger than the tabs were, as in the redesign.
        ..textStyle = (themeData.tab.textStyle ?? const TextStyle()).copyWith(
          color: Look.barAccent(),
          fontSize: 15.5,
        )
        ..padding = const EdgeInsets.fromLTRB(13, 7, 9, 7)
        ..margin = const EdgeInsets.only(top: 4)
        ..normalButtonColor = Look.barAccent()
        ..hoverButtonColor = Look.onBar()
        ..decoration = const BoxDecoration(borderRadius: radius)
        ..selectedStatus.fontColor = onPage
        ..selectedStatus.normalButtonColor = onPage
        ..selectedStatus.decoration = BoxDecoration(
          color: page,
          borderRadius: radius,
        )
        ..highlightedStatus.decoration = BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: radius,
        );
      themeData.contentArea.decoration = BoxDecoration(color: page);
    }

    // With books side by side, the selected tab is the pane clicked in last.
    // Its tab carries the same line along the top as that pane, so the two
    // can be matched at a glance (#201).
    if (multiWindowMode) {
      themeData.tab.selectedStatus.innerTopBorder =
          BorderSide(color: primaryColor, width: 3);
    }

    // cannot watch two notifiers simultaneity in a single widget
    // so warp in consumer for watching theme change
    _homeTab.content = multiWindowMode ? Container() : _homeView();
    _pickerTab.content = multiWindowMode ? Container() : _pickerView();
    final tabsArea = getTabArea(themeData, multiWindowMode,
        [_homeTab, ...tabs, if (_picker) _pickerTab, _newTab], books);
    if (multiWindowMode) {
      return Stack(
        children: [
          tabsArea,
          if (_home)
            Padding(
                padding: const EdgeInsets.fromLTRB(1, 31, 1, 1),
                child: _homeView())
          else if (_onPicker)
            Padding(
                padding: const EdgeInsets.fromLTRB(1, 31, 1, 1),
                child: _pickerView())
          else
            getColumns(books),
        ],
      );
    } else {
      return tabsArea;
    }
  }

  Widget _homeView() {
    return PaperBackground(
      // Scrolls when a long quote and the notices under it are taller
      // than the window, as in the default window size; centred when they
      // fit.
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // A newer build in the store: a small button above the quote.
                  const UpdateButton(),
                  // The video named in messages.json, until put in the bin.
                  const HomeVideoButton(),
                  // TPR Research on the web, until put in the bin.
                  const TprResearchCard(),
                  // Today's quote is a card: a tap opens the book where it is
                  // from.
                  const QuoteOfDayCard(),
                  // Where the reader last was, and the last of Recent.
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: HomeShortcuts(),
                  ),
                  FutureBuilder<bool>(
                    future: _hasTranslationExtension(),
                    builder: (context, snapshot) {
                      if (snapshot.hasData &&
                          !snapshot.data! &&
                          !Prefs.hideTranslationNag) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 24.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.g_translate),
                                label: Text(AppLocalizations.of(context)!
                                    .installEnglishTranslations),
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (BuildContext dialogContext) {
                                      return AlertDialog(
                                        title: Text(
                                            AppLocalizations.of(context)!
                                                .installEnglishTranslations),
                                        content: Text(AppLocalizations.of(
                                                context)!
                                            .installTranslationInstructions),
                                        actions: [
                                          TextButton(
                                            onPressed: () {
                                              Navigator.of(dialogContext).pop();
                                              NestedNavigationHelper
                                                  .openDownloadView(
                                                context,
                                                autoInstallEnglish: true,
                                              );
                                              // Refresh welcome screen when returning
                                              Future.delayed(
                                                  const Duration(
                                                      milliseconds: 500), () {
                                                if (mounted) {
                                                  setState(() {});
                                                }
                                              });
                                            },
                                            child: Text(
                                                AppLocalizations.of(context)!
                                                    .ok),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                },
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Dismiss',
                                onPressed: () {
                                  setState(() {
                                    Prefs.hideTranslationNag = true;
                                  });
                                },
                              ),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  if (Prefs.geminiDirectApiKey.isEmpty &&
                      !Prefs.hideAiSearchNag)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ElevatedButton.icon(
                            icon: const Icon(Icons.video_library),
                            label: Text(AppLocalizations.of(context)!
                                .learnAboutAiSearch),
                            onPressed: () {
                              launchUrl(
                                Uri.parse(
                                    'https://www.youtube.com/watch?v=tJXhPFZO6Xs'),
                                mode: LaunchMode.externalApplication,
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Dismiss',
                            onPressed: () {
                              setState(() {
                                Prefs.hideAiSearchNag = true;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static DecorationImage? _tabTexture(DecorationImage? image, Color? tint) {
    if (image == null || tint == null) return image;
    return DecorationImage(
      image: image.image,
      repeat: image.repeat,
      alignment: image.alignment,
      scale: image.scale,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcATop),
    );
  }

  void _closeAllTabs() {
    setState(() {
      tabsVisibility.clear();
      _tabDataCache.clear();
    });
    context.read<OpenningBooksProvider>().removeAll();
  }

  /// Closes the book at [tabIndex], counted among the books; its tab is
  /// one on, after the home tab.
  closeTab(int tabIndex, TabbedViewController controller) {
    final openedBookProvider = context.read<OpenningBooksProvider>();
    final books = openedBookProvider.books;
    int toSelect = 0;
    int selected = openedBookProvider.selectedBookIndex;

    if (tabIndex <= selected) {
      toSelect = max(0, min(books.length - 2, selected));
    } else {
      toSelect = selected;
    }

    if (!Prefs.isNewTabAtEnd) {
      toSelect = 0;
    }

    controller.removeTab(tabIndex + 1,
        selectedIndex: _home || books.length < 2 ? 0 : toSelect + 1);

    if (tabIndex < books.length) {
      final uuid = books[tabIndex]['uuid'];
      tabsVisibility.remove(uuid);
      _tabDataCache.remove(uuid);
    }

    openedBookProvider.remove(index: tabIndex);
  }

  Widget getTabArea(themeData, multiWindowMode, tabs, books) {
    if (_tabController == null) {
      _tabController = TabbedViewController(tabs);
    } else {
      _tabController!.setTabs(tabs);
    }
    // The New tab is just before the +, the last tab.
    final pickerIndex = _picker ? tabs.length - 2 : -1;
    _tabController!.selectedIndex = _home
        ? 0
        : _onPicker
            ? pickerIndex
            : context.read<OpenningBooksProvider>().selectedBookIndex + 1;
    return Consumer<ThemeChangeNotifier>(
      builder: ((context, themeChangeNotifier, child) {
        // tabbed view uses custom theme and provide TabbedViewTheme.
        // need to watch theme change and rebuild TabbedViewTheme with new one

        // The page's colour behind the tabs: the library leaves a one-point
        // gap between the tab strip and the page, which showed as a white
        // line on the medium page.
        // Tinted as the selected tab is, where the paper darkens its edges.
        final page = Prefs.getChosenColor(context);
        final tint = Prefs.selectedPageTheme == PageTheme.medium
            ? pagePapers[Prefs.pagePaper].edgeTop
            : null;
        return ColoredBox(
          color: tint == null ? page : Color.alphaBlend(tint, page),
          child: TabbedViewTheme(
            data: themeData,
            child: TabbedView(
                selectToEnableButtons: false,
                controller: _tabController!,
                tabsAreaButtonsBuilder: (context, tabsCount) {
                  // The home tab and the +: no books open.
                  if (tabsCount <= 2) return [];
                  return [
                    // Appearance (typeface, size, margins, page), left of
                    // the bin.
                    TabButton(
                      icon: IconProvider.path(aaIconPath),
                      // Letters fill less of their box than an icon does.
                      iconSize: 26.0,
                      color: Look.barAccent(),
                      hoverColor: Look.onBar(),
                      toolTip: 'Appearance',
                      onPressed: () => showAppearancePanel(context, fromTop: true),
                    ),
                    TabButton(
                      icon: IconProvider.data(Icons.delete_sweep),
                      iconSize: 22.0,
                      color: Look.barAccent(),
                      hoverColor: Look.onBar(),
                      toolTip: AppLocalizations.of(context)!.closeAll,
                      onPressed: _closeAllTabs,
                    ),
                  ];
                },
                onTabSelection: (selectedIndex) {
                  if (selectedIndex == null) return;
                  if (selectedIndex == pickerIndex) {
                    setState(() {
                      _home = false;
                      _onPicker = true;
                    });
                    return;
                  }
                  if (selectedIndex == 0) {
                    setState(() {
                      _home = true;
                      _onPicker = false;
                    });
                    return;
                  }
                  if (_onPicker) setState(() => _onPicker = false);
                  context
                      .read<OpenningBooksProvider>()
                      .updateSelectedBookIndex(selectedIndex - 1);
                  // With books side by side, the panes come back.
                  _leaveHome();
                },
                tabCloseInterceptor: (int tabIndex) {
                  if (tabIndex == pickerIndex) {
                    setState(() {
                      _picker = _onPicker = false;
                      if (books.isEmpty) _home = true;
                    });
                    return false;
                  }
                  if (tabIndex > 0) closeTab(tabIndex - 1, _tabController!);
                  return false;
                },
                draggableTabBuilder:
                    (int tabIndex, TabData tab, Widget tabWidget) {
                  // The + opens the library, and is not selected or moved.
                  if (identical(tab, _newTab)) {
                    final mr = tabWidget as MouseRegion;
                    final gd = mr.child as GestureDetector;
                    return Draggable<int>(
                        maxSimultaneousDrags: 0,
                        feedback: const SizedBox.shrink(),
                        child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            onHover: mr.onHover,
                            onExit: mr.onExit,
                            child: GestureDetector(
                                // A New tab, with the Tipiṭaka to choose
                                // from; the one there already if open.
                                onTap: () => setState(() {
                                  _home = false;
                                  _picker = _onPicker = true;
                                }),
                                child: gd.child)));
                  }
                  // The home tab stays first, the New tab last before the
                  // +; neither is moved.
                  if (tabIndex == 0 || identical(tab, _pickerTab)) {
                    return Draggable<int>(
                        maxSimultaneousDrags: 0,
                        feedback: const SizedBox.shrink(),
                        child: tabWidget);
                  }
                  // tabWidget actually is a MouseRegion in the tabbed_view
                  // library. The following code is only used to make tabs
                  // selectable on "tap down" instead of "on tap" (which is
                  // "on tap down" + "on tap up").
                  //
                  final mr = tabWidget as MouseRegion;
                  final gd = mr.child as GestureDetector;

                  GestureDetector gestureDetector = GestureDetector(
                      onTertiaryTapUp: (details) {
                        closeTab(tabIndex - 1, _tabController!);
                      },
                      onTap: () => gd.onTap?.call(),
                      child: gd.child);

                  MouseRegion mouseRegion = MouseRegion(
                      cursor: mr.cursor,
                      onHover: mr.onHover,
                      onExit: mr.onExit,
                      child: gestureDetector);

                  return Draggable<int>(
                      feedback: Material(
                          child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(border: Border.all()),
                              child: Text(tab.text))),
                      data: tabIndex,
                      dragAnchorStrategy: (Draggable<Object> draggable,
                          BuildContext context, Offset position) {
                        return Offset.zero;
                      },
                      child: DragTarget(
                        builder: (
                          BuildContext context,
                          List<dynamic> accepted,
                          List<dynamic> rejected,
                        ) {
                          return mouseRegion;
                        },
                        onAccept: (int index) {
                          debugPrint('Will move $tabIndex to $index');
                          context.read<OpenningBooksProvider>().swap(
                              tabIndex - 1, index - 1,
                              selected: tabIndex - 1);
                        },
                      ));
                }),
          ),
        );
      }),
    );
  }

  void _selectPane(int index) {
    final books = context.read<OpenningBooksProvider>();
    if (books.selectedBookIndex == index) return;
    books.updateSelectedBookIndex(index, forceNotify: true);
  }

  Widget getColumns(List<Map<String, dynamic>> books) {
    final selected = context.read<OpenningBooksProvider>().selectedBookIndex;
    final shown = books.where((b) => tabsVisibility[b['uuid']] ?? false);
    final marked = shown.length > 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(1, 31, 1, 1),
      child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: Iterable.generate(books.length)
              .map((i) {
                final uuid = books[i]['uuid'];
                final isVisible = tabsVisibility[uuid] ?? false;
                if (isVisible) {
                  // Key the pane by book so that showing or hiding another
                  // window re-uses this reader instead of matching it by
                  // position against a different book, which rebuilt it and
                  // lost its place in the text.
                  //
                  // Clicking in a pane selects its tab, so the tab shows the
                  // book being read and Ctrl+F searches it (#201). With more
                  // than one pane showing, that one is marked along its top.
                  return Expanded(
                      key: ValueKey(uuid),
                      child: Listener(
                        onPointerDown: (_) => _selectPane(i),
                        child: DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                width: 3,
                                color: marked && i == selected
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                          child: readerAt(i, books),
                        ),
                      ));
                } else {
                  return null;
                }
              })
              .where((element) => element != null)
              .cast<Widget>()
              .toList()),
    );
  }
}
