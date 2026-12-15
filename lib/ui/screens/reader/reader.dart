import 'package:tipitaka_pali/data/flex_theme_data.dart';
import 'dart:convert';

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:slidable_bar/slidable_bar.dart';
import 'package:streaming_shared_preferences/streaming_shared_preferences.dart';
import 'package:tipitaka_pali/services/database/database_helper.dart';
import 'package:tipitaka_pali/data/page_papers.dart';
import 'package:tipitaka_pali/services/prefs.dart';
import 'package:tipitaka_pali/ui/widgets/paper_background.dart';
import 'package:tipitaka_pali/services/repositories/page_content_repo.dart';
import 'package:tipitaka_pali/services/repositories/composite_page_content_repo.dart';
import 'package:tipitaka_pali/services/provider/theme_change_notifier.dart';
import 'package:tipitaka_pali/services/rx_prefs.dart';
import 'package:tipitaka_pali/ui/screens/reader/mobile_reader_container.dart';
import 'package:tipitaka_pali/ui/screens/reader/widgets/interactive_html_text.dart';
import 'package:tipitaka_pali/ui/screens/reader/widgets/search_widget.dart';
import 'package:tipitaka_pali/ui/screens/reader/widgets/tts_controls.dart';
import 'package:http/http.dart' as http;
import 'package:tipitaka_pali/l10n/app_localizations.dart';

import '../../../app.dart';
import '../../../business_logic/models/book.dart';
import '../../../business_logic/view_models/search_page_view_model.dart';
import '../../../providers/navigation_provider.dart';
import '../../../services/database/database_helper.dart';
import '../../../services/provider/script_language_provider.dart';
import '../../../services/repositories/book_repo.dart';
import '../../../services/repositories/bookmark_repo.dart';
import '../../../services/repositories/page_content_repo.dart';
import '../../../services/repositories/heading_trail_repo.dart';
import '../../../services/rich_clipboard.dart';
import '../../../utils/formatted_copy.dart';
import '../../../utils/pali_script.dart';
import '../../../utils/pali_script_converter.dart';
import '../../../utils/search_highlight.dart';
import '../../../utils/platform_info.dart';
import '../../../env/env.dart';
import '../../dialogs/dictionary_dialog.dart';
import '../dictionary/controller/dictionary_controller.dart';
import '../home/search_page/search_page.dart';
import 'controller/reader_view_controller.dart';
import '../../widgets/copy_formatted_menu.dart';
import 'widgets/pinch_font_size.dart';
import 'widgets/horizontal_book_view.dart';
import 'widgets/reader_tool_bar.dart';
import 'widgets/vertical_book_view.dart';

class Reader extends StatelessWidget {
  final Book book;
  final int? initialPage;
  final String? textToHighlight;
  final QueryMode? queryMode;
  final BookViewMode bookViewMode;
  final String bookUuid;

  const Reader({
    super.key,
    required this.book,
    this.initialPage,
    this.textToHighlight,
    this.queryMode,
    required this.bookViewMode,
    required this.bookUuid,
  });

  @override
  Widget build(BuildContext context) {
    myLogger.i('calling Reader build method');
    return ChangeNotifierProvider<ReaderViewController>(
      key: Key(bookUuid),
      create: (context) => ReaderViewController(
          context: context,
          bookRepository: BookDatabaseRepository(DatabaseHelper()),
          bookmarkRepository: BookmarkDatabaseRepository(DatabaseHelper()),
          pageContentRepository: _pageContentRepository(),
          book: book,
          initialPage: initialPage,
          textToHighlight: textToHighlight,
          queryMode: queryMode,
          bookUuid: bookUuid)
        ..loadDocument(),
      child: ReaderView(
        bookViewMode: bookViewMode,
      ),
    );
  }
}

class ReaderView extends StatelessWidget implements Searchable {
  final BookViewMode bookViewMode;
  ReaderView({super.key, required this.bookViewMode});
  final _sc = SlidableBarController(initialStatus: Prefs.controlBarShow);

  /// Height of the control bar at the bottom, without its pull tab.
  /// The control bar's height: the page slider and the buttons under it,
  /// or the buttons alone when the slider is hidden.
  static double _controlBarSize(bool hideScrollbar) => hideScrollbar ? 56 : 100;

  @override
  void onSearchRequested(BuildContext context) {
    debugPrint('on search requested');
    final rc = Provider.of<ReaderViewController>(context, listen: false);
    rc.showSearchWidget(true, searchText: "");
  }

  @override
  Widget build(BuildContext context) {
    // Ctrl+F is handled app-wide by the reader controller, so it reaches the
    // selected tab wherever the focus is.
    return _getReader(context);
  }

  Widget _getReader(BuildContext context) {
    final isLoaded = context.select<ReaderViewController, bool>(
        (controller) => controller.isloadingFinished);
    // Rebuild when the pages are composed again, after a translation is
    // switched on or off, so the list draws the new pages in place.
    context.select<ReaderViewController, int>(
        (controller) => controller.pagesVersion);

    if (!isLoaded) {
      return const Material(
        child: Center(
          child: Text('. . .'),
        ),
      );
    }

    return Scaffold(
      body: Consumer<ThemeChangeNotifier>(
        builder: (context, themeChangeNotifier, child) {
          return PreferenceBuilder<bool>(
            preference: context
                .read<StreamingSharedPreferences>()
                .getBool(hideScrollbarPref, defaultValue: defaultHideScrollbar),
            builder: (context, hideScrollbar) {
              final barSize = _controlBarSize(hideScrollbar);
              return PaperBackground(
                child: SlidableBar(
                  slidableController: _sc,
                  side: Side.bottom,
                  barContent: const ReaderToolbar(),
                  size: barSize,
                  clicker: SlidableClicker(controller: _sc),
                  frontColor: Look.barAccent(),
                  backgroundColor: Theme.of(context).canvasColor,
                  clickerSize: 32,
                  clickerPosition: 0.98,
                  child: PinchFontSize(
                      // Pinch to resize the text: two fingers on a phone,
                      // tablet or touch screen, or a trackpad's pinch on a
                      // computer, as well as Ctrl or Cmd and + or −.
                      child: Stack(
                        children: [
                          // Main content, kept clear of the control bar while it is
                          // open. The bar is drawn over the reader, so without this the
                          // last lines and the end of the scrollbar went behind it.
                          StreamBuilder<bool>(
                            stream: _sc.statusStream,
                            initialData: _sc.currentStatus,
                            builder: (context, barOpen) => AnimatedPadding(
                              duration: const Duration(milliseconds: 300),
                              padding: EdgeInsets.only(
                                  bottom: barOpen.data! ? barSize : 0),
                              child: Column(
                                children: [
                                  if (context
                                      .watch<ReaderViewController>()
                                      .showSearch)
                                    SearchWidget(
                                      word: context
                                          .watch<ReaderViewController>()
                                          .searchText
                                          .value,
                                    ),
                                  Expanded(
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        // While the keyboard is up, the reader keeps a
                                        // usable height and scrolls rather than being
                                        // squeezed. Otherwise it fills exactly the room it
                                        // has: a fixed 80% of the screen ran past that room
                                        // on short windows and pushed the scrollbar under
                                        // the control bar.
                                        final keyboardUp =
                                            MediaQuery.of(context)
                                                    .viewInsets
                                                    .bottom >
                                                0;
                                        return SingleChildScrollView(
                                          padding: EdgeInsets.only(
                                              bottom: keyboardUp ? 24 : 0),
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                                minHeight:
                                                    constraints.maxHeight),
                                            child: IntrinsicHeight(
                                              child: SizedBox(
                                                height: keyboardUp
                                                    ? MediaQuery.of(context)
                                                            .size
                                                            .height *
                                                        0.8
                                                    : constraints.maxHeight,
                                                child: bookViewMode ==
                                                        BookViewMode.horizontal
                                                    ? VerticalBookView(
                                                        onSearchedSelectedText:
                                                            (text) =>
                                                                _onSearchSelectedText(
                                                                    text,
                                                                    context),
                                                        onSharedSelectedText:
                                                            _onShareSelectedText,
                                                        onClickedWord: (word) =>
                                                            _onClickedWord(
                                                                word, context),
                                                        onSearchedInCurrentBook:
                                                            (text) =>
                                                                _onClickedSearchInCurrent(
                                                                    context,
                                                                    text),
                                                        onAiContextRightClick:
                                                            (text) =>
                                                                _onAiContextRightClick(
                                                                    text,
                                                                    context),
                                                        onCopyLink: (text) =>
                                                            _onCopyLink(
                                                                text, context),
                                                        onShareLink: (text) =>
                                                            _onShareLink(
                                                                text, context),
                                                        onCopyFormatted:
                                                            (text) =>
                                                                _onCopyFormatted(
                                                                    text,
                                                                    context),
                                                        onCopyPlain: (text) =>
                                                            _onCopyPlain(
                                                                text, context),
                                                        onSelectionChanged:
                                                            (text) {
                                                          Provider.of<ReaderViewController>(
                                                                  context,
                                                                  listen: false)
                                                              .selection = text;
                                                        },
                                                      )
                                                    : HorizontalBookView(
                                                        onSearchedSelectedText:
                                                            (text) =>
                                                                _onSearchSelectedText(
                                                                    text,
                                                                    context),
                                                        onSharedSelectedText:
                                                            _onShareSelectedText,
                                                        onClickedWord: (word) =>
                                                            _onClickedWord(
                                                                word, context),
                                                        onSearchedInCurrentBook:
                                                            (text) =>
                                                                _onClickedSearchInCurrent(
                                                                    context,
                                                                    text),
                                                        onAiContextRightClick:
                                                            (text) =>
                                                                _onAiContextRightClick(
                                                                    text,
                                                                    context),
                                                        onCopyLink: (text) =>
                                                            _onCopyLink(
                                                                text, context),
                                                        onShareLink: (text) =>
                                                            _onShareLink(
                                                                text, context),
                                                        onCopyFormatted:
                                                            (text) =>
                                                                _onCopyFormatted(
                                                                    text,
                                                                    context),
                                                        onCopyPlain: (text) =>
                                                            _onCopyPlain(
                                                                text, context),
                                                        onSelectionChanged:
                                                            (text) {
                                                          Provider.of<ReaderViewController>(
                                                                  context,
                                                                  listen: false)
                                                              .selection = text;
                                                        },
                                                      ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Read aloud, in the lower right, clear of the control bar's
                          // pull tab, and going down with the bar when it is lowered.
                          // On desktop it is in the control bar instead.
                          if (!PlatformInfo.isDesktop)
                            PreferenceBuilder<bool>(
                              preference: context
                                  .read<StreamingSharedPreferences>()
                                  .getBool(hideTtsControlsPref,
                                      defaultValue: defaultHideTtsControls),
                              builder: (context, hide) => hide
                                  ? const SizedBox.shrink()
                                  : StreamBuilder<bool>(
                                      stream: _sc.statusStream,
                                      initialData: _sc.currentStatus,
                                      builder: (context, barOpen) =>
                                          AnimatedPositioned(
                                        duration:
                                            const Duration(milliseconds: 300),
                                        right: 12,
                                        bottom:
                                            barOpen.data! ? barSize + 40 : 44,
                                        child: const TtsControls(),
                                      ),
                                    ),
                            ),

                          // Translation Overlay
                          _buildTranslationOverlay(context),

                          // Translation Loading Overlay
                          _buildTranslationLoadingOverlay(context),
                        ],
                      )),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTranslationOverlay(BuildContext context) {
    final themeNotifier = context.watch<ThemeChangeNotifier>();
    final borderColor =
        themeNotifier.themeData.colorScheme.inverseSurface.getShadeColor();
    final mediumTheme = themeNotifier.themeData.colorScheme.surfaceVariant;
    final backgroundColor = switch (Prefs.selectedPageTheme) {
      PageTheme.light => Look.page(dark: false),
      PageTheme.medium => pagePapers[Prefs.pagePaper].color ?? Look.parchment(),
      PageTheme.dark =>
          Prefs.paper?.color ?? Look.page(dark: true),
    };

    return ValueListenableBuilder<String?>(
      valueListenable: context.read<ReaderViewController>().aiTranslationHtml,
      builder: (context, html, _) {
        final showTranslation = html != null && html.isNotEmpty;

        return AnimatedPositioned(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
          top: showTranslation ? 80 : -400,
          left: 12,
          right: 12,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: showTranslation ? 1.0 : 0.0,
            child: Material(
              elevation: 12,
              shadowColor: Colors.black.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.6,
                ),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      backgroundColor,
                      backgroundColor.withOpacity(0.95),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header with drag handle
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Theme.of(context).dividerColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Content
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  size: 20,
                                  color: Theme.of(context).primaryColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'AI: ${AppLocalizations.of(context)!.explainGrammar}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () => context
                                      .read<ReaderViewController>()
                                      .aiTranslationHtml
                                      .value = null,
                                  tooltip: AppLocalizations.of(context)!.hide,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              Prefs.aiHeavyModel,
                              style: TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color
                                    ?.withOpacity(0.7),
                              ),
                            ),
                            const SizedBox(height: 12),
                            InteractiveHtmlText(
                              html: html ?? '',
                              onWordTap: (word) =>
                                  _onClickedWord(word, context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTranslationLoadingOverlay(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: context.read<ReaderViewController>().isTranslating,
      builder: (context, isLoading, _) {
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          top: isLoading ? MediaQuery.of(context).size.height * 0.4 : -200,
          left: 0,
          right: 0,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: isLoading ? 1.0 : 0.0,
            child: Center(
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  constraints: BoxConstraints(
                    // Flexible constraints
                    minWidth: 150,
                    maxWidth: MediaQuery.of(context).size.width * 0.6,
                  ),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Theme.of(context).primaryColor.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Theme.of(context).primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'AI: ${AppLocalizations.of(context)!.explainGrammar}',
                        style: TextStyle(
                          fontStyle: FontStyle.italic,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _onSearchSelectedText(String text, BuildContext context) {
    // removing punctuations etc.
    // convert to roman if display script is not roman
    var word = PaliScript.getRomanScriptFrom(
        script: context.read<ScriptLanguageProvider>().currentScript,
        text: text);
    word = word.replaceAll(RegExp(r'[^a-zA-ZāīūṅñṭḍṇḷṃĀĪŪṄÑṬḌHṆḶṂ ]'), '');
    // convert ot lower case
    word = word.toLowerCase();

    if (PlatformInfo.isDesktop || Mobile.isTablet(context)) {
      // displaying dictionary in the side navigation view
      if (!context.read<NavigationProvider>().isNavigationPaneOpened) {
        context.read<NavigationProvider>().toggleNavigationPane();
      }
      context.read<NavigationProvider>().moveToSearchPage();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SearchPage()),
      );
    }
    // delay a little milliseconds to wait for SearchPage Initialization

    Future.delayed(
      const Duration(milliseconds: 50),
      () => globalSearchWord.value = word,
    );
  }

  void _onShareSelectedText(String text) {
    Share.share(text, subject: 'Pāḷi text from TPR');
  }

  String _generateDeepLink(String selectedText, BuildContext context) {
    final rc = Provider.of<ReaderViewController>(context, listen: false);
    return _deepLink(rc, selectedText, rc.currentPage.value);
  }

  /// A link that opens [rc]'s book at [pageNumber] with [selectedText]
  /// marked.
  String _deepLink(
      ReaderViewController rc, String selectedText, int pageNumber) {
    String safeEncode(String? text) {
      if (text == null || text.trim().isEmpty) return '';
      return base64Encode(utf8.encode(text));
    }

    final Uri uri = Uri(
      scheme: 'https',
      host: 'tpr.pali.tools',
      path: '/open',
      queryParameters: {
        'book_id': rc.book.id,
        'page_number': pageNumber.toString(),
        'name': rc.book.name,
        'note': '',
        'selected_text': safeEncode(selectedText),
      },
    );

    return uri.toString();
  }

  /// [text], selected in the reader, laid out in [format] from the blocks
  /// drawn. With a [source], it goes under the text as a link that opens
  /// the book at the page. Null when the text cannot be placed on the page.
  ({String text, int pageNumber, ShownBlock block})? _formatSelection(
      String text, CopyFormat format, ReaderViewController rc,
      {String? source}) {
    // The link marks the passage when it is opened by its first words; the
    // whole of a long one would make a link too long to paste.
    final opening = text.trim().split(RegExp(r'\s+')).take(6).join(' ');
    return FormattedCopy.format(
      text,
      rc.shownBlocksInOrder(),
      format,
      hiddenClasses: SearchHighlight.hiddenIn(Prefs.textDisplayMode),
      paliBold: Prefs.isPaliBold,
      source: source,
      link: (page) => _deepLink(rc, opening, page),
    );
  }

  /// Where a passage copied from [start] comes from: the headings it is
  /// under, the book's first, and its SuttaCentral reference. Just the
  /// book's name for a book without headings.
  Future<String> _sourceOf(
      ReaderViewController rc, Script script, ShownBlock start) async {
    // Converting lowers the case of Roman text, which the headings keep:
    // "Paṭṭhānapāḷi", not "paṭṭhānapāḷi".
    String inScript(String roman) => script == Script.roman
        ? roman
        : PaliScript.getScriptOf(script: script, romanText: roman);
    final paraId = start.paraId;
    final trail = paraId == null
        ? null
        : await HeadingTrailRepository(DatabaseHelper())
            .of(rc.book.id, start.pageNumber, paraId);
    if (trail == null) {
      return PaliScript.getScriptOf(script: script, romanText: rc.book.name);
    }
    // The nikāya's own letters, "(DN)", are left in Roman.
    final titles = trail.titles.map((t) => t.replaceAllMapped(
        RegExp(r'\([A-Z]+\)|[^(]+'),
        (m) => m[0]!.startsWith('(') ? m[0]! : inScript(m[0]!)));
    final citation = trail.citation;
    return '${titles.join(' › ')}${citation == null ? '' : ' ($citation)'}';
  }

  /// Copy in the reader: the selected text with its formatting. As HTML,
  /// for a document or an email to paste formatted, and as Markdown, for a
  /// forum or notes that take only text. Text that cannot be placed on the
  /// page is copied as it is.
  Future<void> _onCopyFormatted(String text, BuildContext context) async {
    if (text.trim().isEmpty) return;
    final rc = Provider.of<ReaderViewController>(context, listen: false);
    final script = context.read<ScriptLanguageProvider>().currentScript;
    final start = _formatSelection(text, CopyFormat.plain, rc);
    if (start == null) {
      await Clipboard.setData(ClipboardData(text: text));
      return;
    }
    final source = await _sourceOf(rc, script, start.block);
    final markdown =
        _formatSelection(text, CopyFormat.markdown, rc, source: source);
    final html = _formatSelection(text, CopyFormat.html, rc, source: source);
    if (markdown == null || html == null) {
      await Clipboard.setData(ClipboardData(text: text));
    } else {
      await RichClipboard.copy(html: html.text, text: markdown.text);
    }
  }

  /// "Copy Plain Text": the text alone, in its lines and paragraphs, as the
  /// reader shows them, without the page numbers drawn between pages.
  void _onCopyPlain(String text, BuildContext context) {
    if (text.trim().isEmpty) return;
    final rc = Provider.of<ReaderViewController>(context, listen: false);
    final plain = _formatSelection(text, CopyFormat.plain, rc)?.text;
    Clipboard.setData(ClipboardData(text: plain ?? text));
  }

  void _onCopyLink(String selectedText, BuildContext context) {
    final link = _generateDeepLink(selectedText, context);
    Clipboard.setData(ClipboardData(text: link));
    if (context.mounted) {
      final afterCopy = AfterCopyPlacement.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.linkCopied),
          duration: const Duration(seconds: 2),
          behavior: afterCopy.behavior,
          dismissDirection: afterCopy.dismissDirection,
          margin: afterCopy.margin,
        ),
      );
    }
  }

  void _onShareLink(String selectedText, BuildContext context) {
    final link = _generateDeepLink(selectedText, context);
    Share.share(link, subject: 'Pāḷi text from TPR');
  }

  Future<void> _onClickedWord(String word, BuildContext context) async {
    // removing punctuations etc.
    // convert to roman if display script is not roman
    word = PaliScript.getRomanScriptFrom(
        script: context.read<ScriptLanguageProvider>().currentScript,
        text: word);
    word = word.replaceAll(RegExp(r'[^a-zA-ZāīūṅñṭḍṇḷṃĀĪŪṄÑṬḌHṆḶṂ]'), '');
    // convert ot lower case
    word = word.toLowerCase();

    await DictionaryPopup.show(context, word);
  }

  void _onClickedSearchInCurrent(BuildContext context, String text) {
    context.read<ReaderViewController>().showSearchWidget(
          true,
          searchText: text,
        );
  }

  Future<void> _onAiContextRightClick(String text, BuildContext context) async {
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No text selected.'),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    context.read<ReaderViewController>().isTranslating.value = true;
    try {
      // Trim and check for 1000-character limit
      String truncatedText = text.trim();
      String truncationNote = '';

      if (truncatedText.length > 1000) {
        truncatedText = truncatedText.substring(0, 1000);
        truncationNote = '''
<div style="color: orange; font-style: italic; margin-bottom: 8px;"> 
Note: Only the first 1000 characters were sent. 
</div> // 
''';
      }

      // The one AI action in the reader: explain the grammar. Translations
      // come from the translation packages; this is what they don't give.
      final prompt = AppLocalizations.of(context)!.explainGrammarPrompt;
      final Map<String, dynamic> result = Prefs.activeAiProviderMode == 0
          ? await _translateWithGemini(truncatedText, prompt)
          : await _translateWithOpenRouter(context, truncatedText, prompt);

      final htmlOutput = result['text'] ?? '';

      final fullHtml = '$truncationNote$htmlOutput';

      if (context.mounted) {
        context.read<ReaderViewController>().aiTranslationHtml.value = fullHtml;
      }
    } finally {
      if (context.mounted) {
        context.read<ReaderViewController>().isTranslating.value = false;
      }
    }
  }

  Future<Map<String, dynamic>> _translateWithOpenRouter(
      BuildContext context, String inputText, String instruction) async {
    String apiKey = '';
    String endpoint = 'https://openrouter.ai/api/v1/chat/completions';
    String modelName = '';

    if (Prefs.activeAiProviderMode == 1) {
      apiKey = Prefs.openRouterApiKey;
      modelName = Prefs.openRouterHeavyModel;
    } else if (Prefs.activeAiProviderMode == 2) {
      apiKey = Env.openRouterApiKey;
      await Prefs.fetchSponsoredModelConfig();
      if (Prefs.aiSponsoredProvider.isNotEmpty) {
        endpoint = Prefs.aiSponsoredProvider.contains('deepseek')
            ? 'https://api.deepseek.com/chat/completions'
            : 'https://${Prefs.aiSponsoredProvider}/api/v1/chat/completions';
      }
      modelName = Prefs.aiSponsoredHeavyModel.isNotEmpty
          ? Prefs.aiSponsoredHeavyModel
          : 'deepseek/deepseek-v4-pro';
    }

    final prompt = '${instruction.trim()}\n\nText:\n\n$inputText';

    final requestBody = {
      "model": modelName,
      "messages": [
        {
          "role": "user",
          "content": prompt,
        }
      ]
    };

    try {
      final response = await http.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
          'HTTP-Referer': 'https://americanmonk.org',
          'X-Title': 'Tipitaka Pali Reader',
        },
        body: utf8.encode(jsonEncode(requestBody)),
      );

      final decoded = utf8.decode(response.bodyBytes);
      final data = jsonDecode(decoded);

      // Check if the response has an "error" object
      if (data.containsKey('error')) {
        final errorMessage = data['error']?['message'] ?? 'An error occurred.';
        return {
          'text':
              '<div style="color: red; font-weight: bold;">$errorMessage</div>',
          'finishReason': 'error',
        };
      }

      final content = data['choices']?[0]['message']['content']
              ?.replaceAll(RegExp(r'^```html|```$'), '')
              .trim() ??
          '';

      final finishReason = data['choices']?[0]['finish_reason'] ?? 'unknown';

      return {
        'text': content.isNotEmpty
            ? content
            : '<div style="color: red; font-weight: bold;">No translation returned.</div>',
        'finishReason': finishReason,
      };
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Exception: $e'),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return {
        'text':
            '<div style="color: red; font-weight: bold;">Exception: $e</div>',
        'finishReason': 'exception',
      };
    }
  }

  Future<Map<String, dynamic>> _translateWithGemini(
      String inputText, String instruction) async {
    final apiKey = Prefs.geminiDirectApiKey;
    final model = Prefs.aiHeavyModel;

    final endpoint =
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';

    final requestBody = {
      "contents": [
        {
          "parts": [
            {"text": instruction.trim()},
            {"text": inputText}
          ]
        }
      ]
    };

    try {
      final response = await http.post(
        Uri.parse('$endpoint?key=$apiKey'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestBody),
      );

      final data = jsonDecode(response.body);

      if (data.containsKey('error')) {
        final errorMessage = data['error']['message'] ?? 'Gemini API Error';
        return {
          'text':
              '<div style="color: red; font-weight: bold;">$errorMessage</div>',
          'finishReason': 'error',
        };
      }

      final parts = data['candidates']?[0]['content']['parts'];
      final responseText = parts?.map((e) => e['text']).join('\n') ?? '';

      return {
        'text': responseText.isNotEmpty
            ? responseText
            : '<div style="color: red; font-weight: bold;">No Gemini response.</div>',
        'finishReason': 'success',
      };
    } catch (e) {
      return {
        'text':
            '<div style="color: red; font-weight: bold;">Gemini exception: $e</div>',
        'finishReason': 'exception',
      };
    }
  }
}

abstract class Searchable {
  void onSearchRequested(BuildContext context);
}

class SearchIntent extends Intent {
  const SearchIntent();
}

class SearchAction extends Action<SearchIntent> {
  SearchAction(this.searchable, this.context);

  final Searchable searchable;
  final BuildContext context;

  @override
  void invoke(covariant SearchIntent intent) =>
      searchable.onSearchRequested(context);
}

class SlidableClicker extends StatefulWidget {
  const SlidableClicker({super.key, required this.controller});

  final SlidableBarController controller;

  @override
  State<SlidableClicker> createState() => _SlidableClickerState();
}

class _SlidableClickerState extends State<SlidableClicker> {
  toggle() {
    setState(() {
      Prefs.controlBarShow = !Prefs.controlBarShow;
      (Prefs.controlBarShow)
          ? widget.controller.show()
          : widget.controller.hide();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
        child: Material(
            type: MaterialType.transparency,
            child: InkWell(
          onTap: toggle,
          child: Ink(
            width: 42,
            height: 30,
            decoration: BoxDecoration(
              // The dark band of the tabs above, as a small tab of its own.
              color: Look.strip(dark: Prefs.darkThemeOn),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Icon(
              Prefs.controlBarShow
                  ? Icons.keyboard_arrow_down
                  : Icons.keyboard_arrow_up,
              color: Look.barAccent(),
            ),
          ),
        )));
  }
}

/// Pages come from ePitaka's sentences when that data is attached, and from
/// the `pages` table otherwise. Everything above this line is unchanged
/// either way: the reader still receives one HTML string per page.
///
/// With sentences attached the two are used together rather than one instead
/// of the other, because ePitaka does not carry imported or extension books.
PageContentRepository _pageContentRepository() {
  if (DatabaseHelper.sentenceDataAvailable) {
    return CompositePageContentRepository(DatabaseHelper());
  }
  return PageContentDatabaseRepository(DatabaseHelper());
}

/// The dictionary that opens on a tapped word: in the side panel, a side
/// sheet or a bottom sheet, as the device and the way it is held allow.
///
/// Turned while it is open, from upright to sideways or back, it is shown
/// again the other way, on the word it was showing: a bottom sheet stayed
/// on a phone turned sideways, too short to read, and a tablet's moved to
/// its other layout without it.
class DictionaryPopup {
  DictionaryPopup._();

  /// The side or bottom sheet while it is open.
  static Route? _route;

  /// Counts the times it is shown, so that one closed for the device being
  /// turned does not, as it finishes closing, forget the one shown again.
  static int _shown = 0;

  static Future<void> show(BuildContext context, String word) async {
    _route = null;
    final shown = ++_shown;
    // displaying dictionary in the side navigation view; on a phone held
    // sideways, in the side sheet, a bottom sheet having too little height.
    final sideways =
        MediaQuery.of(context).orientation == Orientation.landscape;
    if (PlatformInfo.isDesktop || Mobile.isTablet(context) || sideways) {
      // Not while the pane is held on a translation install; the side sheet
      // below shows the word instead. Nor on a phone, whose panel is in ☰.
      if ((PlatformInfo.isDesktop || Mobile.isTablet(context)) &&
          context.read<NavigationProvider>().isNavigationPaneOpened &&
          !NavigationProvider.paneLocked.value) {
        context.read<NavigationProvider>().moveToDictionaryPage();
        // delay a little milliseconds to wait for DictionaryPage initialization;
        // one built later than that still takes the word when it starts
        await Future.delayed(
            const Duration(milliseconds: 50), () => lookUpWord(word));
        return;
      }

      // displaying dictionary in side sheet dialog
      final sideSheetWidth = context
          .read<StreamingSharedPreferences>()
          .getDouble(panelSizeKey, defaultValue: defaultPanelSize)
          .getValue();

      await showGeneralDialog(
        context: context,
        barrierLabel: 'TOC',
        barrierDismissible: true,
        transitionDuration:
            Duration(milliseconds: Prefs.animationSpeed.round()),
        transitionBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween(begin: const Offset(-1, 0), end: const Offset(0, 0))
                .animate(
              CurvedAnimation(parent: animation, curve: Curves.linear),
            ),
            child: child,
          );
        },
        pageBuilder: (context, animation, secondaryAnimation) {
          _route = ModalRoute.of(context);
          return SafeArea(
              // Clear of a camera hole at the side, held sideways.
              top: false,
              bottom: false,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 8.0, horizontal: 8.0),
                    width: sideSheetWidth,
                    height: MediaQuery.of(context).size.height - 80,
                    decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.background,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        )),
                    child: DictionaryDialog(word: word),
                  ),
                ),
              ));
        },
      );
    } else {
      // displaying dictionary using bottom sheet dialog
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(16),
          ),
        ),
        builder: (context) {
          _route = ModalRoute.of(context);
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            minChildSize: 0.3,
            maxChildSize: 0.95,
            snap: true,
            snapSizes: const [0.6, 0.8, 0.95],
            builder: (context, scrollController) => DictionaryDialog(
              scrollController: scrollController,
              word: word,
            ),
          );
        },
      );
    }
    if (shown == _shown) _route = null;
  }

  /// Called when the device is turned: the open sheet is closed and the
  /// dictionary shown again, the way the device is now held.
  static void onTurned(BuildContext context) {
    final route = _route;
    final word = lastLookedUpWord;
    if (route == null || !route.isActive || word == null) return;
    _route = null;
    route.navigator?.removeRoute(route);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) show(context, word);
    });
  }
}
