import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../business_logic/models/search_result.dart';
import '../../../../services/search_service.dart';
import '../../../../utils/platform_info.dart';
import '../../home/openning_books_provider.dart';
import '../../home/search_page/search_page.dart';
import '../../reader/mobile_reader_container.dart';
import 'search_filter_provider.dart';
import 'search_result_state.dart';

class SearchResultController extends ChangeNotifier {
  SearchResultController(
      {required this.searchWord,
      this.translationWord,
      this.translationOnly = false,
      required this.queryMode,
      required this.wordDistance,
      required this.filterController});
  final String searchWord;

  /// The words as typed, for the translations, when [searchWord] has been
  /// turned into Roman Pali.
  final String? translationWord;

  /// Search only the translations: [searchWord] is in a translation's
  /// language, not Pali.
  final bool translationOnly;
  final QueryMode queryMode;
  final int wordDistance;
  final SearchFilterController filterController;
  // final SearchFilterNotifier searchFilterNotifier;
  List<SearchResult> _allResults = [];
  List<SearchResult> _filterdResults = [];
  SearchResultState _state = const SearchResultState.loading();
  SearchResultState get state => _state;
  bool _isInitialized = false;

  // String get readerRoute => null;

  void init() async {
    var startTime = DateTime.now();
    _allResults = await SearchService.getResultsByFTS(
        searchWord.toLowerCase(), queryMode, wordDistance,
        isTranslationSearch: translationOnly,
        translationWord: translationWord?.toLowerCase());
    _isInitialized = true;
    debugPrint('total load time: ${DateTime.now().difference(startTime)}');
    if (_allResults.isEmpty) {
      _state = const SearchResultState.noData();
      notifyListeners();
      return;
    }
    // Set up post search books
    filterController.updatePostSearchBooks(_allResults);
    // filtering results
    _filterdResults = _doFilter(filterController);
    // updating state
    _state = SearchResultState.loaded(_filterdResults, getBookCount());
    notifyListeners();
  }

  void onChangeFilter(SearchFilterController filterController) {
    if (_isInitialized) {
      // change state to loading while filtering
      _state = const SearchResultState.loading();
      notifyListeners();
      // filtering
      _filterdResults = _doFilter(filterController);
      // update state
      _state = SearchResultState.loaded(_filterdResults, getBookCount());
      notifyListeners();
    }
  }

  List<SearchResult> _doFilter(SearchFilterController filterController) {
    final selectedMainCategoryFilters =
        filterController.selectedMainCategoryFilters;
    final selectedSubCategoryFilters =
        filterController.selectedSubCategoryFilters;

    final List<SearchResult> firstFilterdList = [];
    final List<SearchResult> secondFilterdList = [];

    // Filter main category: We use .any() to check the filters
    // while walking through _allResults in its perfect original order.
    if (selectedMainCategoryFilters.isNotEmpty) {
      firstFilterdList.addAll(_allResults.where((searchResult) {
        return selectedMainCategoryFilters
            .any((element) => searchResult.book.id.contains(element));
      }));
    } else {
      firstFilterdList.addAll(_allResults);
    }

    // Filter sub category: We do the same here, maintaining the
    // sequence we just built in firstFilterdList.
    // A book whose id names none of the sub-categories (most of the Añña:
    // annya_le…, annya_va…, annya_ni…) is not in any of them, so the filter
    // does not apply to it. It used to drop every such result: a phrase in
    // the Anudīpanī was found and then shown as "Cannot find".
    final subCategories = filterController.subCategoryFilters.keys;
    if (selectedSubCategoryFilters.isNotEmpty) {
      secondFilterdList.addAll(firstFilterdList.where((searchResult) {
        final id = searchResult.book.id;
        if (!subCategories.any(id.contains)) return true;
        return selectedSubCategoryFilters.any(id.contains);
      }));
    } else {
      secondFilterdList.addAll(firstFilterdList);
    }

    // Filter by post-search selected books
    final List<SearchResult> thirdFilterdList = [];
    if (filterController.postSearchBooks.isNotEmpty) {
      thirdFilterdList.addAll(secondFilterdList.where((searchResult) {
        return filterController.selectedPostSearchBookIds
            .contains(searchResult.book.id);
      }));
    } else {
      thirdFilterdList.addAll(secondFilterdList);
    }

    // Return the list exactly as-is. No .sort() needed!
    return thirdFilterdList;
  }

  int getBookCount() {
    final books = <String>{};
    for (var element in _filterdResults) {
      books.add(element.book.id);
    }
    return books.length;
  }

  void openBook(SearchResult result, BuildContext context) {
    final openningBookProvider = context.read<OpenningBooksProvider>();
    openningBookProvider.add(
      book: result.book,
      currentPage: result.pageNumber,
      // A translation found by the words as typed is marked by them too.
      textToHighlight: result.isTranslation && translationWord != null
          ? translationWord
          : searchWord,
      queryMode: queryMode,
    );

    if (Mobile.isPhone(context)) {
      // Navigator.pushNamed(context, readerRoute,
      //     arguments: {'book': bookItem.book});
      MobileReaderContainer.show(context);
    }
  }
}
