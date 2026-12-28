import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_media.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import 'add_photos_page.dart';
import 'community_photo_view.dart';
import 'community_widgets.dart';
import 'photo_viewer_page.dart';

enum _PhotosSort { newest, oldest, game }

/// All photos of a community.
class PhotosTab extends StatefulWidget {
  const PhotosTab({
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
  State<PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<PhotosTab> with CommunityActions {
  static const double _maxPhotoWidth = 180;
  static const int _photoCacheWidth = 400;
  static const int _allYears = 0;
  static final DateFormat _monthFormat = DateFormat('MMMM');

  late final _searchController = TextEditingController(text: widget.initialSearch);
  String _gameName = '';
  String _memberId = '';
  String _uploaderId = '';
  int _year = _allYears;
  int _month = 0;
  _PhotosSort _sort = _PhotosSort.newest;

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
      await run(() => widget.mediaStore.loadPhotos(widget.communityId));
    }
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final allPhotos = widget.mediaStore.photosOf(widget.communityId);
          final photos = _filter(allPhotos ?? const []);
          return CommunityScrollView(
            isBusy: isBusy,
            onRefresh: () => _refresh(),
            sliver: _grid(photos),
            children: [
              Padding(
                padding: const EdgeInsets.only(top: Dimensions.standardSpacing),
                child: Center(
                  child: ElevatedIconButton(
                    title: AppText.photosAdd,
                    icon: const DefaultIcon(AppIcons.camera),
                    onPressed: () => openAddPhotosPage(
                      context,
                      store: widget.store,
                      mediaStore: widget.mediaStore,
                      draft: PhotosDraft(communityId: widget.communityId),
                    ),
                  ),
                ),
              ),
              if (_isOwner) _storage(),
              BgcSearchField(
                controller: _searchController,
                hintText: AppText.photosSearchHint,
                onChanged: (_) => setState(() {}),
              ),
              _filters(allPhotos ?? const []),
              Padding(
                padding: const EdgeInsets.all(Dimensions.standardSpacing),
                child: Text(
                  photos.isEmpty
                      ? (isBusy ? '' : AppText.photosEmpty)
                      : '${AppText.communityPhotos}: ${photos.length}',
                  style: AppTheme.theme.textTheme.displaySmall,
                ),
              ),
            ],
          );
        },
      );

  bool get _isOwner =>
      widget.store.me != null &&
      widget.store.community(widget.communityId)?.ownerId == widget.store.me!.id;

  List<CommunityUser> get _members =>
      widget.store.details(widget.communityId)?.members ?? const [];

  Widget _storage() {
    final usedSize = widget.mediaStore.usedSize;
    if (usedSize == null) {
      return const SizedBox.shrink();
    }

    const megabyte = 1000 * 1000;
    return Padding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            sprintf(AppText.photosStorageFormat, [
              (usedSize / megabyte).ceil(),
              CommunityMediaStore.totalSize ~/ megabyte,
            ]),
            style: AppTheme.theme.textTheme.titleMedium,
          ),
          const SizedBox(height: Dimensions.halfStandardSpacing),
          LinearProgressIndicator(
            value: usedSize / CommunityMediaStore.totalSize,
            color: AppColors.accentColor,
            backgroundColor: AppColors.lineColor,
          ),
        ],
      ),
    );
  }

  List<CommunityPhoto> _filter(List<CommunityPhoto> allPhotos) {
    final namesById = {for (final member in _members) member.id: member.name};
    final photos = allPhotos
        .where((photo) =>
            (_gameName.isEmpty || photo.gameName == _gameName) &&
            (_memberId.isEmpty || photo.playerIds.contains(_memberId)) &&
            (_uploaderId.isEmpty || photo.user.id == _uploaderId) &&
            (_year == _allYears || photo.takenAt.year == _year) &&
            (_month == 0 || photo.takenAt.month == _month) &&
            matchesSearchQuery(
              [
                photo.gameName,
                photo.caption,
                photo.user.name,
                ...photo.playerIds.map((id) => namesById[id] ?? ''),
              ].join(' '),
              _searchController.text,
            ))
        .toList();
    int byDate(CommunityPhoto photo, CommunityPhoto otherPhoto) =>
        otherPhoto.takenAt.compareTo(photo.takenAt);
    return photos
      ..sort((photo, otherPhoto) => switch (_sort) {
            _PhotosSort.newest => byDate(photo, otherPhoto),
            _PhotosSort.oldest => byDate(otherPhoto, photo),
            _PhotosSort.game => switch (
                  photo.gameName.toLowerCase().compareTo(otherPhoto.gameName.toLowerCase())) {
                0 => byDate(photo, otherPhoto),
                final comparison => comparison,
              },
          });
  }

  Widget _filters(List<CommunityPhoto> photos) {
    final gameNames = photos
        .map((photo) => photo.gameName)
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort((name, otherName) => name.toLowerCase().compareTo(otherName.toLowerCase()));
    final years = photos.map((photo) => photo.takenAt.year).toSet().toList()
      ..sort((year, otherYear) => otherYear.compareTo(year));
    final uploaders = {for (final photo in photos) photo.user.id: photo.user.name};
    final players = {
      for (final member in _members)
        if (photos.any((photo) => photo.playerIds.contains(member.id))) member.id: member.name,
    };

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
          value: _memberId,
          label: players[_memberId] ?? AppText.communityAnyPlayers,
          isActive: _memberId.isNotEmpty,
          options: {'': AppText.communityAnyPlayers, ...players},
          onSelected: (id) => setState(() => _memberId = id),
        ),
        StatsFilterMenu<String>(
          value: _uploaderId,
          label: _uploaderId.isEmpty
              ? AppText.photosAddedByAnyone
              : sprintf(AppText.photosByFormat, [uploaders[_uploaderId] ?? '?']),
          isActive: _uploaderId.isNotEmpty,
          options: {'': AppText.photosAddedByAnyone, ...uploaders},
          onSelected: (id) => setState(() => _uploaderId = id),
        ),
        StatsFilterMenu<int>(
          value: _year,
          label: _yearLabel(_year),
          isActive: _year != _allYears,
          options: {
            for (final year in [_allYears, ...years]) year: _yearLabel(year),
          },
          onSelected: (year) => setState(() => _year = year),
        ),
        StatsFilterMenu<int>(
          value: _month,
          label: _monthLabel(_month),
          isActive: _month != 0,
          options: {
            for (var month = 0; month <= DateTime.monthsPerYear; month++)
              month: _monthLabel(month),
          },
          onSelected: (month) => setState(() => _month = month),
        ),
        StatsFilterMenu<_PhotosSort>(
          value: _sort,
          label: _sortLabel(_sort),
          options: {for (final sort in _PhotosSort.values) sort: _sortLabel(sort)},
          onSelected: (sort) => setState(() => _sort = sort),
        ),
      ],
    );
  }

  Widget _grid(List<CommunityPhoto> photos) => SliverPadding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: _maxPhotoWidth,
            crossAxisSpacing: Dimensions.halfStandardSpacing,
            mainAxisSpacing: Dimensions.halfStandardSpacing,
          ),
          itemCount: photos.length,
          itemBuilder: (context, index) => InkWell(
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: PhotoViewerPage.pageRoute),
                builder: (_) => PhotoViewerPage(
                  store: widget.store,
                  mediaStore: widget.mediaStore,
                  photos: photos,
                  initialIndex: index,
                ),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
              child: CommunityPhotoView(
                key: ValueKey(photos[index].id),
                mediaStore: widget.mediaStore,
                photo: photos[index],
                cacheWidth: _photoCacheWidth,
              ),
            ),
          ),
        ),
      );

  String _yearLabel(int year) => year == _allYears ? AppText.photosAnyYear : '$year';

  String _monthLabel(int month) =>
      month == 0 ? AppText.photosAnyMonth : _monthFormat.format(DateTime(2000, month));

  String _sortLabel(_PhotosSort sort) => switch (sort) {
        _PhotosSort.newest => AppText.mediaSortNewest,
        _PhotosSort.oldest => AppText.mediaSortOldest,
        _PhotosSort.game => AppText.mediaSortGame,
      };
}
