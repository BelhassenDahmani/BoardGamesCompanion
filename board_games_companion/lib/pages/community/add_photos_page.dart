import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../services/community_client.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/seats_calculator.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';

/// What is already known about the photos.
class PhotosDraft {
  const PhotosDraft({
    this.communityId,
    this.gameId,
    this.gameName = '',
    this.takenAt,
    this.playerIds = const {},
  });

  /// The user picks one when null.
  final String? communityId;
  final String? gameId;
  final String gameName;
  final DateTime? takenAt;
  final Set<String> playerIds;
}

Future<void> openAddPhotosPage(
  BuildContext context, {
  required CommunityStore store,
  required CommunityMediaStore mediaStore,
  required PhotosDraft draft,
}) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: AddPhotosPage.pageRoute),
        builder: (_) => AddPhotosPage(store: store, mediaStore: mediaStore, draft: draft),
      ),
    );

/// Adds photos of a play to a community.
class AddPhotosPage extends StatefulWidget {
  const AddPhotosPage({
    required this.store,
    required this.mediaStore,
    required this.draft,
    this.imagePicker,
    super.key,
  });

  static const String pageRoute = '/addPhotos';

  final CommunityStore store;
  final CommunityMediaStore mediaStore;
  final PhotosDraft draft;
  final ImagePicker? imagePicker;

  @override
  State<AddPhotosPage> createState() => _AddPhotosPageState();
}

class _AddPhotosPageState extends State<AddPhotosPage> with CommunityActions {
  static const int _maxPhotos = 20;
  static const double _previewSize = 110;

  /// Around 200 KB per photo, which leaves room for thousands of them.
  static const double _maxPixels = 1600;
  static const int _quality = 70;

  static final DateFormat _dateFormat = DateFormat('EEEE d MMMM y');

  late final _imagePicker = widget.imagePicker ?? ImagePicker();
  late final _gameController = TextEditingController(text: widget.draft.gameName);
  final _captionController = TextEditingController();
  final List<XFile> _files = [];
  late String? _communityId = widget.draft.communityId;
  late String? _gameId = widget.draft.gameId;
  late String _pickedName = widget.draft.gameName;
  late DateTime _takenAt = widget.draft.takenAt ?? DateTime.now();
  late final Set<String> _playerIds = {...widget.draft.playerIds};
  int _numberOfUploaded = 0;
  bool _isUploading = false;

  CommunityStore get _store => widget.store;

  CommunityDetails? get _details =>
      _communityId == null ? null : _store.details(_communityId!);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _gameController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }

    await run(() async {
      if (!_store.isLoaded) {
        await _store.refresh();
      }
      if (_store.communities.length == 1) {
        _communityId ??= _store.communities.single.id;
      }
      final communityId = _communityId;
      if (communityId != null && _store.details(communityId) == null) {
        await _store.loadCommunity(communityId);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(AppText.photosAdd, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) => ListView(
                children: [
                  if (isBusy)
                    LinearProgressIndicator(
                      value: _isUploading ? _numberOfUploaded / _files.length : null,
                      color: AppColors.accentColor,
                      backgroundColor: AppColors.lineColor,
                    ),
                  _photos(),
                  if (widget.draft.communityId == null && _store.communities.length != 1)
                    _communities(),
                  _description(),
                  if (_details != null) _players(_details!.members),
                  Padding(
                    padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
                    child: Center(
                      child: ElevatedIconButton(
                        title: _isUploading
                            ? sprintf(
                                AppText.photosUploadingFormat,
                                [_numberOfUploaded + 1, _files.length],
                              )
                            : AppText.photosUpload,
                        icon: const DefaultIcon(AppIcons.missingOnBgg),
                        onPressed: isBusy || _files.isEmpty || _communityId == null
                            ? null
                            : () => _upload(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _photos() => StatisticsCard(
        title: AppText.communityPhotos,
        count: _files.length,
        children: [
          Text(AppText.photosNotice, style: AppTheme.theme.textTheme.titleMedium),
          const SizedBox(height: Dimensions.standardSpacing),
          if (_files.isNotEmpty)
            SizedBox(
              height: _previewSize,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _files.length,
                separatorBuilder: (_, __) => const SizedBox(width: Dimensions.standardSpacing),
                itemBuilder: (_, index) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
                      child: Image.file(
                        File(_files[index].path),
                        width: _previewSize,
                        height: _previewSize,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 0,
                      child: IconButton.filledTonal(
                        icon: const AppIcon(AppIcons.close),
                        tooltip: AppText.delete,
                        visualDensity: VisualDensity.compact,
                        onPressed:
                            isBusy ? null : () => setState(() => _files.removeAt(index)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.photos),
            title: AppText.photosFromGallery,
            onTap: isBusy ? null : () => _pick(ImageSource.gallery),
          ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.camera),
            title: AppText.photosFromCamera,
            hasSeparator: false,
            onTap: isBusy ? null : () => _pick(ImageSource.camera),
          ),
        ],
      );

  Widget _communities() => StatisticsCard(
        title: AppText.photosWhichCommunity,
        children: [
          if (_store.communities.isEmpty && !isBusy) const Text(AppText.photosNoCommunity),
          for (final community in _store.communities)
            PlayerStatisticsRow(
              leading: AppIcon(
                community.id == _communityId
                    ? AppIcons.picked
                    : AppIcons.notPicked,
              ),
              title: community.name,
              onTap: () {
                setState(() => _communityId = community.id);
                _load();
              },
            ),
        ],
      );

  Widget _description() => StatisticsCard(
        title: AppText.photosAbout,
        children: [
          CommunityTextField(controller: _gameController, label: AppText.tableGame),
          if (_details?.games.isNotEmpty ?? false)
            PlayerStatisticsRow(
              title: AppText.tablePickGame,
              leading: const AppIcon(AppIcons.search),
              onTap: () => _pickGame(),
            ),
          PlayerStatisticsRow(
            title: AppText.tableDate,
            value: _dateFormat.format(_takenAt),
            hasSeparator: false,
            onTap: () => _pickDate(),
          ),
          CommunityTextField(
            controller: _captionController,
            label: AppText.photosCaption,
            maxLines: 2,
          ),
        ],
      );

  Widget _players(List<CommunityUser> members) => StatisticsCard(
        title: AppText.photosWho,
        count: members.where((member) => _playerIds.contains(member.id)).length,
        children: [
          Wrap(
            spacing: Dimensions.standardSpacing,
            runSpacing: Dimensions.standardSpacing,
            children: [
              for (final member in members)
                CommunityToggle(
                  label: member.name,
                  isActive: _playerIds.contains(member.id),
                  onChanged: (isIn) => setState(
                    () => isIn ? _playerIds.add(member.id) : _playerIds.remove(member.id),
                  ),
                ),
              if (members.length > 1)
                InkWell(
                  onTap: () => setState(
                    () => _playerIds.addAll(members.map((member) => member.id)),
                  ),
                  child: const StatsFilterChip(label: AppText.reviewEveryone, icon: AppIcons.allPlayers),
                ),
            ],
          ),
        ],
      );

  Future<void> _pick(ImageSource source) async {
    try {
      final files = source == ImageSource.camera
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
        setState(() => _files.addAll(files.take(_maxPhotos - _files.length)));
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text(AppText.photosErrorAccess)));
      }
    }
  }

  Future<void> _pickGame() async {
    final game = await pickCommunityGame(context, _details!.games);
    if (game != null && mounted) {
      setState(() {
        _gameController.text = game.name;
        _pickedName = game.name;
        _gameId = game.id;
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _takenAt,
      firstDate: DateTime(1990),
      lastDate: now.isAfter(_takenAt) ? now : _takenAt,
    );
    if (date != null && mounted) {
      setState(() => _takenAt = date);
    }
  }

  Future<void> _upload() async {
    final communityId = _communityId!;
    final gameName = _gameController.text.trim();
    final gameId = gameName == _pickedName
        ? _gameId
        : findCommunityGame(gameName, _details?.games ?? const [])?.id;
    setState(() {
      _isUploading = true;
      _numberOfUploaded = 0;
    });
    final isDone = await run(() async {
      // The ones that made it are gone from the list, so trying again doesn't send them twice
      final files = [..._files];
      for (final file in files) {
        await widget.mediaStore.addPhoto(
          communityId: communityId,
          bytes: await file.readAsBytes(),
          gameId: gameId,
          gameName: gameName,
          caption: _captionController.text.trim(),
          takenAt: _takenAt,
          playerIds: _playerIds,
        );
        if (mounted) {
          setState(() => _numberOfUploaded++);
        }
      }
      await _reload(communityId);
    });
    if (!mounted) {
      return;
    }

    if (isDone) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _files.removeRange(0, _numberOfUploaded);
      _numberOfUploaded = 0;
      _isUploading = false;
    });
  }

  /// The photos are there, even when the list can't be loaded right now.
  Future<void> _reload(String communityId) async {
    try {
      await widget.mediaStore.loadPhotos(communityId);
    } on CommunityException {
      return;
    }
  }
}
