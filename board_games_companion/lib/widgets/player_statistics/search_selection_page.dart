import 'package:flutter/material.dart';

import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../common/bgc_search_field.dart';
import '../common/page_container.dart';
import 'player_statistics_row.dart';

/// Lets the user search for and pick one of the [items]. Pops with the picked item.
class SearchSelectionPage<T> extends StatefulWidget {
  const SearchSelectionPage({
    required this.title,
    required this.searchHint,
    required this.items,
    required this.nameOf,
    this.leadingOf,
    super.key,
  });

  static const String gamesPageRoute = '/selectGame';
  static const String playersPageRoute = '/selectPlayer';

  final String title;
  final String searchHint;
  final List<T> items;
  final String Function(T item) nameOf;
  final Widget Function(T item)? leadingOf;

  @override
  State<SearchSelectionPage<T>> createState() => _SearchSelectionPageState<T>();
}

class _SearchSelectionPageState<T> extends State<SearchSelectionPage<T>> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items
        .where((item) => matchesSearchQuery(widget.nameOf(item), _searchController.text))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.title, style: AppTheme.titleTextStyle)),
      body: SafeArea(
        child: PageContainer(
          child: Column(
            children: [
              BgcSearchField(
                controller: _searchController,
                hintText: widget.searchHint,
                onChanged: (_) => setState(() {}),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                  itemCount: items.length,
                  itemBuilder: (_, index) => PlayerStatisticsRow(
                    title: widget.nameOf(items[index]),
                    leading: widget.leadingOf?.call(items[index]),
                    onTap: () => Navigator.pop(context, items[index]),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
