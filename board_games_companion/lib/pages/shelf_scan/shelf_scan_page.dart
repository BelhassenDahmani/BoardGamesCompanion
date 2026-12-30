import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sprintf/sprintf.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../common/enums/collection_type.dart';
import '../../extensions/string_extensions.dart';
import '../../models/api/board_game_type.dart';
import '../../models/api/search/board_game_search_dto.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/shelf_scan.dart';
import '../../services/shelf_comparer.dart';
import '../../services/shelf_reader.dart';
import '../../stores/game_owners_store.dart';
import '../../utilities/launcher_helper.dart';
import '../../utilities/screen_keeper.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../community/community_widgets.dart';

enum _Sort { name, year, unsureFirst }

/// Finds the games on photos of a shelf that aren't in the collection yet.
class ShelfScanPage extends StatefulWidget {
  const ShelfScanPage({
    required this.reader,
    required this.comparer,
    required this.ownersStore,
    this.imagePicker,
    super.key,
  });

  static const String pageRoute = '/shelfScan';

  final ShelfReader reader;
  final ShelfComparer comparer;
  final GameOwnersStore ownersStore;
  final ImagePicker? imagePicker;

  @override
  State<ShelfScanPage> createState() => _ShelfScanPageState();
}

class _ShelfScanPageState extends State<ShelfScanPage> {
  static const String _keyUrl = 'https://aistudio.google.com/apikey';
  static const int _maxPhotos = 10;

  /// The last choice, when the right game isn't among the ones that were found.
  static BoardGameSearchResultDto get _otherName =>
      BoardGameSearchResultDto(id: '', name: AppText.shelfOtherName);
  static const double _previewSize = 110;

  /// Small print has to stay readable.
  static const double _maxPixels = 4096;
  static const int _quality = 90;

  late final _imagePicker = widget.imagePicker ?? ImagePicker();
  final _keyController = TextEditingController();
  final _searchController = TextEditingController();
  final List<XFile> _photos = [];

  final Map<String, ShelfMatch> _missing = {};
  final Set<String> _pickedIds = {};
  final Map<String, ShelfTitle> _unknown = {};
  final Set<String> _ownedNames = {};
  bool _hasResults = false;

  /// Everything that was read, to compare it with the games of somebody else.
  final List<ShelfTitle> _titles = [];
  bool _isOfFriend = false;

  /// Whose games they are, null when they are the user's or nobody was picked.
  GameOwner? _friend;
  bool _isOnlyUnsure = false;
  _Sort _sort = _Sort.name;

  /// What is going on, null when nothing is.
  String? _status;
  double? _progress;

  /// How the last scan ended, stays until the next one.
  ({String title, String text})? _outcome;

  bool get _isBusy => _status != null;

  @override
  void dispose() {
    _keyController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_isBusy,
        child: Scaffold(
          appBar: AppBar(
            title: Text(AppText.shelfPageTitle, style: AppTheme.titleTextStyle),
          ),
          body: SafeArea(
            child: PageContainer(
              child: Observer(
                builder: (_) => Column(
                  children: [
                    if (_isBusy)
                      LinearProgressIndicator(
                        value: _progress,
                        color: AppColors.accentColor,
                        backgroundColor: AppColors.lineColor,
                      ),
                    Expanded(
                      child: ListView(
                        children: [
                          if (_isBusy && widget.reader.hasKey)
                            _padded(AppText.shelfStayHere),
                          if (_outcome != null) _outcomeCard(),
                          if (!widget.reader.hasKey) _key() else ...[
                            _pictures(),
                            if (_hasResults) ..._results(),
                            if (!_isBusy) _keyRemoval(),
                          ],
                        ],
                      ),
                    ),
                    if (_hasResults && _missing.isNotEmpty) _addButton(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _padded(String text) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Text(text, textAlign: TextAlign.center),
      );

  Widget _outcomeCard() => StatisticsCard(
        title: _outcome!.title,
        children: [Text(_outcome!.text)],
      );

  // ------------------------------------------------------------------ key

  Widget _key() => StatisticsCard(
        title: AppText.shelfKeyTitle,
        children: [
          Text(AppText.shelfKeyBody),
          const SizedBox(height: Dimensions.standardSpacing),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.openOutside),
            title: AppText.shelfKeyGet,
            subtitle: AppText.shelfKeyGetHint,
            onTap: () => LauncherHelper.launchUri(
              context,
              _keyUrl,
              launchMode: LaunchMode.externalApplication,
            ),
          ),
          CommunityTextField(
            controller: _keyController,
            label: AppText.shelfKeyLabel,
            isPassword: true,
          ),
          const SizedBox(height: Dimensions.standardSpacing),
          Center(
            child: ElevatedIconButton(
              title: _status ?? AppText.communitySave,
              icon: const DefaultIcon(AppIcons.save),
              onPressed: _isBusy ? null : () => _saveKey(),
            ),
          ),
          const SizedBox(height: Dimensions.standardSpacing),
          Text(AppText.shelfPrivacy, style: AppTheme.theme.textTheme.titleMedium),
        ],
      );

  Future<void> _saveKey() async {
    if (_keyController.text.trim().isEmpty) {
      return;
    }

    await _run(AppText.shelfKeyChecking, () async {
      await widget.reader.saveKey(_keyController.text);
      _keyController.clear();
    });
  }

  Widget _keyRemoval() => Center(
        child: CommunityTextButton(
          title: AppText.shelfKeyRemove,
          color: AppColors.secondaryTextColor,
          onPressed: () => widget.reader.saveKey(''),
        ),
      );

  // ------------------------------------------------------------------ photos

  Widget _pictures() => StatisticsCard(
        title: AppText.shelfPhotos,
        count: _photos.isEmpty ? null : _photos.length,
        children: [
          ..._whose(),
          Text(
            '${AppText.shelfPhotosHint}\n\n${AppText.shelfPrivacy}',
            style: AppTheme.theme.textTheme.titleMedium,
          ),
          const SizedBox(height: Dimensions.standardSpacing),
          if (_photos.isNotEmpty)
            SizedBox(
              height: _previewSize,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: Dimensions.standardSpacing),
                itemBuilder: (_, index) => _preview(index),
              ),
            ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.camera),
            title: AppText.photosFromCamera,
            onTap: _isBusy ? null : () => _pick(ImageSource.camera),
          ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.photos),
            title: AppText.photosFromGallery,
            hasSeparator: false,
            onTap: _isBusy ? null : () => _pick(ImageSource.gallery),
          ),
          if (_photos.isNotEmpty || _isBusy)
            Center(
              child: ElevatedIconButton(
                title: _status ?? AppText.shelfRead,
                icon: const DefaultIcon(AppIcons.scan),
                onPressed: _isBusy ? null : () => _read(),
              ),
            ),
        ],
      );

  List<Widget> _whose() => [
        Text(AppText.shelfWhose, style: AppTheme.theme.textTheme.bodyLarge),
        const SizedBox(height: Dimensions.standardSpacing),
        Wrap(
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: [
            _choice(
              AppText.shelfMine,
              AppIcons.gameShelf,
              isActive: !_isOfFriend,
              onTap: () => _changeOwner(isOfFriend: false),
            ),
            _choice(
              AppText.shelfFriends,
              AppIcons.friendsGames,
              isActive: _isOfFriend,
              onTap: () => _pickFriend(),
            ),
            if (_isOfFriend)
              _choice(
                _friend?.name ?? AppText.shelfPickFriend,
                AppIcons.edit,
                isActive: _friend != null,
                onTap: () => _pickFriend(),
              ),
          ],
        ),
        const SizedBox(height: Dimensions.standardSpacing),
      ];

  Widget _choice(
    String label,
    IconData icon, {
    required bool isActive,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: _isBusy ? null : onTap,
        child: StatsFilterChip(label: label, icon: icon, isActive: isActive),
      );

  Future<void> _pickFriend() async {
    final friend = await Navigator.push<GameOwner>(
      context,
      MaterialPageRoute<GameOwner>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<GameOwner>(
          title: AppText.shelfPickFriend,
          searchHint: AppText.playerPageSearchHintText,
          items: widget.ownersStore.people,
          nameOf: (owner) => owner.name,
        ),
      ),
    );
    if (mounted) {
      // The owner can still be said later in Friends Games
      await _changeOwner(isOfFriend: true, friend: friend ?? _friend);
    }
  }

  /// What is missing depends on whose games they are. The photos don't have to be read again.
  Future<void> _changeOwner({required bool isOfFriend, GameOwner? friend}) async {
    if (isOfFriend == _isOfFriend && friend == _friend) {
      return;
    }

    setState(() {
      _isOfFriend = isOfFriend;
      _friend = friend;
      _missing.clear();
      _pickedIds.clear();
      _unknown.clear();
      _ownedNames.clear();
    });
    if (_titles.isNotEmpty) {
      await _run(AppText.shelfReading, () => _compare(_titles.toList()));
    }
  }

  bool _isThere(BoardGameDetails game) {
    if (!_isOfFriend) {
      return game.isOwned ?? false;
    }

    return (game.isFriends ?? false) &&
        (_friend == null || widget.ownersStore.ownersOf(game).contains(_friend));
  }

  String get _place => switch ((_isOfFriend, _friend)) {
        (false, _) => AppText.shelfPlaceMine,
        (true, null) => AppText.shelfPlaceFriends,
        (true, final friend?) => sprintf(AppText.shelfPlaceFriendFormat, [friend.name]),
      };

  Widget _preview(int index) => Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
            child: Image.file(
              File(_photos[index].path),
              width: _previewSize,
              height: _previewSize,
              cacheWidth: (_previewSize * MediaQuery.devicePixelRatioOf(context)).round(),
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            right: 0,
            child: IconButton.filledTonal(
              icon: const AppIcon(AppIcons.close),
              tooltip: AppText.delete,
              visualDensity: VisualDensity.compact,
              onPressed: _isBusy ? null : () => setState(() => _photos.removeAt(index)),
            ),
          ),
        ],
      );

  Future<void> _pick(ImageSource source) async {
    try {
      final photos = source == ImageSource.camera
          ? [
              await _imagePicker.pickImage(
                source: source,
                maxWidth: _maxPixels,
                maxHeight: _maxPixels,
                imageQuality: _quality,
              ),
            ].nonNulls.toList()
          : await _imagePicker.pickMultiImage(
              maxWidth: _maxPixels,
              maxHeight: _maxPixels,
              imageQuality: _quality,
            );
      if (mounted) {
        setState(() => _photos.addAll(photos.take(_maxPhotos - _photos.length)));
      }
    } on PlatformException {
      _show(AppText.photosErrorAccess);
    }
  }

  /// The results of several photos are added up, a photo that was read is put away.
  Future<void> _read() => _run(AppText.shelfReading, () async {
        final titles = <ShelfTitle>[];
        final total = _photos.length;
        ShelfReaderException? problem;
        while (_photos.isNotEmpty) {
          _setStatus(
            sprintf(AppText.shelfReadingFormat, [total - _photos.length + 1, total]),
            null,
          );
          try {
            titles.addAll(await widget.reader.read(await _photos.first.readAsBytes()));
          } on ShelfReaderException catch (e) {
            // What was read before isn't lost
            problem = e;
            break;
          }
          if (!mounted) {
            return;
          }
          setState(() => _photos.removeAt(0));
        }
        if (titles.isNotEmpty) {
          _titles.addAll(titles);
          await _compare(titles);
        } else if (problem == null) {
          _setOutcome(AppText.shelfFailedTitle, AppText.shelfNothing);
        }
        if (problem != null) {
          throw problem;
        }
      });

  Future<void> _compare(List<ShelfTitle> titles) async {
    final comparison = await widget.comparer.compare(
      titles,
      isThere: _isThere,
      onProgress: (done, total) => _setStatus(
        sprintf(AppText.shelfLookingUpFormat, [done + 1, total]),
        done / total,
      ),
    );
    if (!mounted) {
      return;
    }

    setState(() {
      _hasResults = true;
      for (final match in comparison.missing) {
        if (!_missing.containsKey(match.game!.id)) {
          _missing[match.game!.id] = match;
          // The user looks at the other ones first
          if (match.title.isSure) {
            _pickedIds.add(match.game!.id);
          }
        }
      }
      for (final title in comparison.unknown) {
        _unknown[title.name] = title;
      }
      _ownedNames.addAll(comparison.ownedNames);
    });
    _setOutcome(
      AppText.shelfDoneTitle,
      [
        sprintf(AppText.shelfSummaryFormat, [
          comparison.missing.length + comparison.unknown.length + comparison.ownedNames.length,
          comparison.missing.length + comparison.unknown.length,
          comparison.ownedNames.length,
        ]),
        if (comparison.problem != null) comparison.problem!,
      ].join('\n'),
    );
  }

  // ------------------------------------------------------------------ results

  List<Widget> _results() {
    bool isFound(String name) => matchesSearchQuery(name, _searchController.text);
    final matches = _missing.values
        .where((match) =>
            (!_isOnlyUnsure || !match.title.isSure) &&
            isFound('${match.name} ${match.title.name}'))
        .toList()
      ..sort(_compareMatches);
    final unknown = _unknown.keys.where(isFound).toList()..sort();
    final ownedNames = _ownedNames.where(isFound).toList()
      ..sort((name, otherName) => name.toLowerCase().compareTo(otherName.toLowerCase()));
    final areAllPicked = matches.every((match) => _pickedIds.contains(match.game!.id));

    return [
      BgcSearchField(
        controller: _searchController,
        hintText: AppText.playerGamesSearchHint,
        onChanged: (_) => setState(() {}),
      ),
      CommunityFilters(
        children: [
          CommunityToggle(
            label: AppText.shelfOnlyUnsure,
            isActive: _isOnlyUnsure,
            onChanged: (isActive) => setState(() => _isOnlyUnsure = isActive),
          ),
          StatsFilterMenu<_Sort>(
            value: _sort,
            label: _sortLabel(_sort),
            options: {for (final sort in _Sort.values) sort: _sortLabel(sort)},
            onSelected: (sort) => setState(() => _sort = sort),
          ),
        ],
      ),
      StatisticsCard(
        title: sprintf(AppText.shelfMissingFormat, [_place]),
        count: _missing.length,
        children: [
          if (_missing.isEmpty)
            Text(AppText.shelfNothingMissing)
          else
            Text(AppText.shelfMissingHint, style: AppTheme.theme.textTheme.titleMedium),
          if (matches.length > 1)
            Align(
              alignment: Alignment.centerRight,
              child: CommunityTextButton(
                title: areAllPicked ? AppText.shelfPickNone : AppText.shelfPickAll,
                onPressed: () => setState(() {
                  final ids = matches.map((match) => match.game!.id);
                  areAllPicked ? _pickedIds.removeAll(ids) : _pickedIds.addAll(ids);
                }),
              ),
            ),
          for (final match in matches) _match(match),
        ],
      ),
      if (unknown.isNotEmpty)
        StatisticsCard(
          title: AppText.shelfUnknown,
          count: _unknown.length,
          children: [
            Text(AppText.shelfUnknownHint, style: AppTheme.theme.textTheme.titleMedium),
            for (final name in unknown)
              PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.help),
                title: name,
                onTap: _isBusy ? null : () => _correct(name, () => _unknown.remove(name)),
              ),
          ],
        ),
      if (ownedNames.isNotEmpty)
        StatisticsCard(
          title: sprintf(AppText.shelfOwnedFormat, [_place]),
          count: _ownedNames.length,
          children: [
            for (final name in ownedNames)
              PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.check, color: AppColors.greenColor),
                title: name,
              ),
          ],
        ),
    ];
  }

  Widget _match(ShelfMatch match) {
    final game = match.game!;
    return Row(
      children: [
        Checkbox(
          value: _pickedIds.contains(game.id),
          activeColor: AppColors.accentColor,
          checkColor: AppColors.onAccentColor,
          onChanged: _isBusy
              ? null
              : (isPicked) => setState(
                    () => isPicked! ? _pickedIds.add(game.id) : _pickedIds.remove(game.id),
                  ),
        ),
        Expanded(
          child: PlayerStatisticsRow(
            leading: GamePhoto(id: game.id, imageUrl: game.thumbnailUrl ?? game.imageUrl),
            title: game.name,
            subtitle: [
              _describe(game),
              if (!match.title.isSure) sprintf(AppText.shelfUnsureFormat, [match.title.name]),
            ].where((text) => text.isNotEmpty).join('\n'),
            onTap: _isBusy ? null : () => _change(match),
          ),
        ),
      ],
    );
  }

  String _describe(BoardGameSearchResultDto game) => [
        if (game.yearPublished != null) '${game.yearPublished}',
        if (game.type == BoardGameType.expansion) AppText.shelfExpansion,
      ].join(', ');

  int _compareMatches(ShelfMatch match, ShelfMatch otherMatch) {
    final comparison = switch (_sort) {
      _Sort.name => 0,
      _Sort.year =>
        (otherMatch.game?.yearPublished ?? 0).compareTo(match.game?.yearPublished ?? 0),
      _Sort.unsureFirst =>
        (match.title.isSure ? 1 : 0).compareTo(otherMatch.title.isSure ? 1 : 0),
    };
    return comparison != 0
        ? comparison
        : match.name.toLowerCase().compareTo(otherMatch.name.toLowerCase());
  }

  String _sortLabel(_Sort sort) => switch (sort) {
        _Sort.name => AppText.playerGamesSortByName,
        _Sort.year => AppText.shelfSortYear,
        _Sort.unsureFirst => AppText.shelfSortUnsure,
      };

  /// Lets the user pick another game with a similar name, or type the right one.
  Future<void> _change(ShelfMatch match) async {
    final other = await Navigator.push<BoardGameSearchResultDto>(
      context,
      MaterialPageRoute<BoardGameSearchResultDto>(
        settings: const RouteSettings(name: SearchSelectionPage.gamesPageRoute),
        builder: (_) => SearchSelectionPage<BoardGameSearchResultDto>(
          title: match.title.name,
          searchHint: AppText.playerGamesSearchHint,
          items: [...match.candidates, _otherName],
          nameOf: (game) => game.name,
          detailsOf: (game) => _describe(game),
          leadingOf: (game) => game.id.isEmpty
              ? const AppIcon(AppIcons.edit)
              : GamePhoto(id: game.id, imageUrl: game.thumbnailUrl ?? game.imageUrl),
        ),
      ),
    );
    if (other == null || !mounted) {
      return;
    }

    if (other.id.isEmpty) {
      await _correct(match.title.name, () {
        _missing.remove(match.game!.id);
        _pickedIds.remove(match.game!.id);
      });
    } else {
      _replace(match, other);
    }
  }

  void _replace(ShelfMatch match, BoardGameSearchResultDto game) => setState(() {
        _missing.remove(match.game!.id);
        _pickedIds.remove(match.game!.id);
        final knownGame = widget.comparer.gameOf(game.id);
        if (knownGame != null && _isThere(knownGame)) {
          _ownedNames.add(game.name);
        } else {
          _missing[game.id] = ShelfMatch(
            title: ShelfTitle(name: match.title.name),
            candidates: match.candidates,
            game: game,
          );
          _pickedIds.add(game.id);
        }
      });

  Future<void> _correct(String name, VoidCallback onCorrected) async {
    final correctName = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(name: name),
    );
    if (correctName == null || correctName.trim().isEmpty || !mounted) {
      return;
    }

    setState(onCorrected);
    final title = ShelfTitle(name: correctName.trim());
    _titles
      ..removeWhere((title) => title.name == name)
      ..add(title);
    await _run(AppText.shelfReading, () => _compare([title]));
  }

  Widget _addButton() {
    final games = [
      for (final match in _missing.values)
        if (_pickedIds.contains(match.game!.id)) match.game!,
    ];
    return Padding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      child: ElevatedIconButton(
        title: _status ??
            (games.length == 1
                ? AppText.shelfAddOne
                : sprintf(AppText.shelfAddFormat, [games.length])),
        icon: const DefaultIcon(AppIcons.addToGames),
        onPressed: _isBusy || games.isEmpty ? null : () => _add(games),
      ),
    );
  }

  Future<void> _add(List<BoardGameSearchResultDto> games) => _run(AppText.shelfAdding, () async {
        final friend = _friend;
        await widget.comparer.add(
          games,
          collection: _isOfFriend ? CollectionType.friends : CollectionType.owned,
          onProgress: (done, total) => _setStatus(AppText.shelfAdding, done / total),
        );
        if (_isOfFriend && friend != null) {
          for (final game in games) {
            if (widget.comparer.gameOf(game.id) case final boardGame?) {
              await widget.ownersStore.addOwner(boardGame, friend);
            }
          }
        }
        if (!mounted) {
          return;
        }

        setState(() {
          for (final game in games) {
            _missing.remove(game.id);
            _pickedIds.remove(game.id);
            _ownedNames.add(game.name);
          }
        });
        _show(sprintf(AppText.shelfAddedFormat, [_place, games.length]));
      });

  // ------------------------------------------------------------------ helpers

  Future<void> _run(String status, Future<void> Function() action) async {
    if (_isBusy) {
      return;
    }

    _setStatus(status, null);
    setState(() => _outcome = null);
    await keepScreenOn(isOn: true);
    try {
      await action();
    } on ShelfReaderException catch (e) {
      _setOutcome(AppText.shelfFailedTitle, e.message);
    } on Object catch (e) {
      _setOutcome(AppText.shelfFailedTitle, '${AppText.shelfErrorUnexpected}: $e');
    } finally {
      await keepScreenOn(isOn: false);
      _setStatus(null, null);
    }
  }

  void _setStatus(String? status, double? progress) {
    if (mounted) {
      setState(() {
        _status = status;
        _progress = progress;
      });
    }
  }

  void _setOutcome(String title, String text) {
    if (mounted) {
      setState(() => _outcome = (title: title, text: text));
    }
  }

  void _show(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(message),
      ));
    }
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.name});

  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(AppText.shelfCorrect),
        content: CommunityTextField(controller: _controller, label: AppText.shelfCorrectLabel),
        actions: [
          CommunityTextButton(
            title: AppText.cancel,
            onPressed: () => Navigator.pop(context),
          ),
          CommunityTextButton(
            title: AppText.ok,
            onPressed: () => Navigator.pop(context, _controller.text),
          ),
        ],
      );
}
