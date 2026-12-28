import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_media.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import 'add_guide_page.dart';
import 'community_widgets.dart';
import 'guide_row.dart';

enum _GuidesSort { newest, oldest, game, title }

/// All guides that the members of a community have shared.
class GuidesTab extends StatefulWidget {
  const GuidesTab({
    required this.store,
    required this.mediaStore,
    required this.communityId,
    this.initialSearch = '',
    super.key,
  });

  final CommunityStore store;
  final CommunityMediaStore mediaStore;
  final String communityId;
  final String initialSearch;

  @override
  State<GuidesTab> createState() => _GuidesTabState();
}

class _GuidesTabState extends State<GuidesTab> with CommunityActions {
  /// No language is a choice of its own.
  static const String _anyLanguage = '*';

  late final _searchController = TextEditingController(text: widget.initialSearch);
  String _gameName = '';
  String _authorId = '';
  String _language = _anyLanguage;
  _GuidesSort _sort = _GuidesSort.newest;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) {
      await run(() => widget.mediaStore.loadGuides(widget.communityId));
    }
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final allGuides = widget.mediaStore.guidesOf(widget.communityId) ?? const [];
          final guides = _filter(allGuides);
          return CommunityScrollView(
            isBusy: isBusy,
            onRefresh: () => _refresh(),
            sliver: SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
              sliver: SliverList.builder(
                itemCount: guides.length,
                itemBuilder: (_, index) => GuideRow(
                  guide: guides[index],
                  hasGameName: true,
                  onDelete: canDeleteGuide(widget.store, guides[index])
                      ? () => _delete(guides[index])
                      : null,
                ),
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(top: Dimensions.standardSpacing),
                child: Center(
                  child: ElevatedIconButton(
                    title: AppText.guidesAdd,
                    icon: const DefaultIcon(AppIcons.plays),
                    onPressed: () => openAddGuidePage(
                      context,
                      store: widget.store,
                      mediaStore: widget.mediaStore,
                      communityId: widget.communityId,
                    ),
                  ),
                ),
              ),
              BgcSearchField(
                controller: _searchController,
                hintText: AppText.guidesSearchHint,
                onChanged: (_) => setState(() {}),
              ),
              _filters(allGuides),
              Padding(
                padding: const EdgeInsets.all(Dimensions.standardSpacing),
                child: Text(
                  guides.isEmpty
                      ? (isBusy ? '' : AppText.guidesEmpty)
                      : '${AppText.communityGuides}: ${guides.length}',
                  style: AppTheme.theme.textTheme.displaySmall,
                ),
              ),
            ],
          );
        },
      );

  List<GameGuide> _filter(List<GameGuide> allGuides) {
    int byText(String text, String otherText) =>
        text.toLowerCase().compareTo(otherText.toLowerCase());
    return allGuides
        .where((guide) =>
            (_gameName.isEmpty || guide.gameName == _gameName) &&
            (_authorId.isEmpty || guide.user?.id == _authorId) &&
            (_language == _anyLanguage || guide.language == _language) &&
            matchesSearchQuery(
              '${guide.gameName} ${guide.title} ${guide.user?.name ?? ''}',
              _searchController.text,
            ))
        .toList()
      ..sort((guide, otherGuide) => switch (_sort) {
            _GuidesSort.newest => otherGuide.createdAt.compareTo(guide.createdAt),
            _GuidesSort.oldest => guide.createdAt.compareTo(otherGuide.createdAt),
            _GuidesSort.game => byText(
                '${guide.gameName} ${guide.title}',
                '${otherGuide.gameName} ${otherGuide.title}',
              ),
            _GuidesSort.title => byText(guide.title, otherGuide.title),
          });
  }

  Widget _filters(List<GameGuide> guides) {
    final gameNames = guides.map((guide) => guide.gameName).toSet().toList()
      ..sort((name, otherName) => name.toLowerCase().compareTo(otherName.toLowerCase()));
    final authors = {
      for (final guide in guides)
        if (guide.user != null) guide.user!.id: guide.user!.name,
    };
    final languages = guides.map((guide) => guide.language).toSet().toList()..sort();

    return CommunityFilters(
      children: [
        StatsFilterMenu<String>(
          value: _gameName,
          label: _gameName.isEmpty ? AppText.photosAnyGame : _gameName,
          isActive: _gameName.isNotEmpty,
          options: {'': AppText.photosAnyGame, for (final name in gameNames) name: name},
          onSelected: (name) => setState(() => _gameName = name),
        ),
        StatsFilterMenu<String>(
          value: _authorId,
          label: authors[_authorId] ?? AppText.guidesAnyAuthor,
          isActive: _authorId.isNotEmpty,
          options: {'': AppText.guidesAnyAuthor, ...authors},
          onSelected: (id) => setState(() => _authorId = id),
        ),
        StatsFilterMenu<String>(
          value: _language,
          label: _languageLabel(_language),
          isActive: _language != _anyLanguage,
          options: {
            for (final language in [_anyLanguage, ...languages])
              language: _languageLabel(language),
          },
          onSelected: (language) => setState(() => _language = language),
        ),
        StatsFilterMenu<_GuidesSort>(
          value: _sort,
          label: _sortLabel(_sort),
          options: {for (final sort in _GuidesSort.values) sort: _sortLabel(sort)},
          onSelected: (sort) => setState(() => _sort = sort),
        ),
      ],
    );
  }

  String _languageLabel(String language) => language == _anyLanguage
      ? AppText.guidesAnyLanguage
      : guideLanguages[language] ?? language;

  String _sortLabel(_GuidesSort sort) => switch (sort) {
        _GuidesSort.newest => AppText.mediaSortNewest,
        _GuidesSort.oldest => AppText.mediaSortOldest,
        _GuidesSort.game => AppText.mediaSortGame,
        _GuidesSort.title => AppText.guidesSortTitle,
      };

  Future<void> _delete(GameGuide guide) async {
    if (await confirm(AppText.delete, guide.title) && mounted) {
      await run(() => widget.mediaStore.deleteGuide(guide));
    }
  }
}

/// The author and the owner of the community may delete a guide.
bool canDeleteGuide(CommunityStore store, GameGuide guide) {
  if (guide.isPrivate) {
    return true;
  }

  final myId = store.me?.id;
  return myId != null &&
      (guide.user?.id == myId || store.community(guide.communityId!)?.ownerId == myId);
}
