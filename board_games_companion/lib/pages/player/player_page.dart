import 'package:board_games_companion/pages/player/player_visual_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/animation_tags.dart';
import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_language.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../stores/community_plays_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/custom_icon_button.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/ripple_effect.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/elevated_container.dart';
import '../../widgets/player/player_image.dart';
import '../../widgets/player/player_profile_statistics_section.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player/player_statistics_tabs.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../stores/player_extras_store.dart';
import '../base_page_state.dart';
import '../bgg_sync/bgg_import_page.dart';
import '../collections/friend_collection_tab.dart';
import '../home/home_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'player_view_model.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({
    required this.viewModel,
    required this.statisticsViewModel,
    required this.extrasStore,
    this.playsStore,
    super.key,
  });

  static const String pageRoute = '/player';

  final PlayerViewModel viewModel;
  final PlayerStatisticsViewModel statisticsViewModel;
  final PlayerExtrasStore extrasStore;
  final CommunityPlaysStore? playsStore;

  @override
  PlayerPageState createState() => PlayerPageState();
}

class PlayerPageState extends BasePageState<PlayerPage> with SingleTickerProviderStateMixin {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final bggNameController = TextEditingController();
  final nameFocusNode = FocusNode();
  final imagePicker = ImagePicker();
  final statisticsScope = ValueNotifier<PlayerStatisticsScope?>(null);
  late final tabController =
      TabController(length: _tabsBeforeStatistics + PlayerStatisticsPart.values.length, vsync: this);

  /// The user finds their own games elsewhere.
  late final bool _hasCollection =
      widget.viewModel.playerWorkingCopy?.id != widget.extrasStore.myPlayerId;

  int get _tabsBeforeStatistics => _hasCollection ? 2 : 1;

  @override
  void initState() {
    super.initState();
    // The buttons belong to the first tab
    tabController.addListener(() => setState(() {}));

    nameController.text = widget.viewModel.playerWorkingCopy?.name ?? '';
    nameController.addListener(() {
      widget.viewModel.updatePlayerWorkingCopy(
        widget.viewModel.playerWorkingCopy!.copyWith(name: nameController.text),
      );
    });

    bggNameController.text = widget.viewModel.playerWorkingCopy?.bggName ?? '';
    bggNameController.addListener(() {
      widget.viewModel.updatePlayerWorkingCopy(
        widget.viewModel.playerWorkingCopy!.copyWith(bggName: bggNameController.text.trim()),
      );
    });
  }

  @override
  void dispose() {
    tabController.dispose();
    statisticsScope.dispose();
    nameController.dispose();
    bggNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async => _handleWillPop(context, didPop: didPop),
        child: Scaffold(
          appBar: AppBar(
            title: Observer(
              builder: (_) {
                final player = widget.viewModel.playerWorkingCopy;
                return PlayerTitle.of(
                  [if (widget.viewModel.playerHasName && player != null) player],
                  title: widget.viewModel.playerHasName
                      ? widget.viewModel.playerName!
                      : AppText.newPlayerPageTitle,
                );
              },
            ),
          ),
          body: SafeArea(
            child: PageContainer(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Observer(
                      builder: (_) {
                        return switch (widget.viewModel.visualState) {
                          Deleted() => const _DeletedPlayerBanner(),
                          _ => const SizedBox.shrink()
                        };
                      },
                    ),
                    Observer(
                      builder: (_) => switch (widget.viewModel.visualState) {
                        // There is nothing to tell about somebody new
                        Create() => const SizedBox.shrink(),
                        _ => SectionTabBar(
                            controller: tabController,
                            titles: [
                              AppText.playerTabProfile,
                              if (_hasCollection) AppText.collectionTab,
                              for (final part in PlayerStatisticsPart.values) part.title,
                            ],
                          ),
                      },
                    ),
                    Expanded(
                      child: Observer(
                        builder: (_) => TabBarView(
                          controller: tabController,
                          physics: switch (widget.viewModel.visualState) {
                            Create() => const NeverScrollableScrollPhysics(),
                            _ => null,
                          },
                          children: [
                            KeptTab(child: SingleChildScrollView(child: _details())),
                            if (_hasCollection)
                              KeptTab(
                                child: FriendCollectionTab.ofPlayer(
                                  widget.viewModel.playerWorkingCopy!,
                                ),
                              ),
                            for (final part in PlayerStatisticsPart.values)
                              KeptTab(
                                child: SingleChildScrollView(
                                  child: PlayerStatisticsTabs(
                                    viewModel: widget.statisticsViewModel,
                                    player: widget.viewModel.playerWorkingCopy!,
                                    playsStore: widget.playsStore,
                                    part: part,
                                    scope: statisticsScope,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (tabController.index == 0)
                      Padding(
                        padding: const EdgeInsets.all(Dimensions.standardSpacing),
                        child: Observer(
                          builder: (_) {
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                switch (widget.viewModel.visualState) {
                                  Create() => ElevatedIconButton(
                                      title: AppText.playerPageCreatePlayerButtonText,
                                      icon: const DefaultIcon(AppIcons.edit),
                                      onPressed: () => _createOrUpdatePlayer(context),
                                    ),
                                  Edit() || Restored() => Row(
                                      children: [
                                        ElevatedIconButton(
                                          title: AppText.delete,
                                          icon: const DefaultIcon(AppIcons.delete),
                                          color: AppColors.redColor,
                                          onPressed: () => _showDeletePlayerDialog(context),
                                        ),
                                        const SizedBox(width: Dimensions.standardSpacing),
                                        ElevatedIconButton(
                                          title: AppText.playerPageUpdatePlayerButtonText,
                                          icon: const DefaultIcon(AppIcons.edit),
                                          onPressed: () => _createOrUpdatePlayer(context),
                                        ),
                                      ],
                                    ),
                                  Deleted() => ElevatedIconButton(
                                      title: AppText.restore,
                                      icon: const DefaultIcon(AppIcons.restore),
                                      color: AppColors.greenColor,
                                      onPressed: () => _restorePlayer(context),
                                    ),
                                  _ => const SizedBox.shrink()
                                },
                              ],
                            );
                            // // TODO Move the restore out of the action button
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _details() => Padding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Observer(
                builder: (_) => _PlayerAvatar(
                  playerWorkingCopy: widget.viewModel.playerWorkingCopy!,
                  onPickImage: switch (widget.viewModel.visualState) {
                    Deleted() => null,
                    _ => (imageSource) async =>
                        _handlePickingAndSavingAvatar(imageSource),
                  },
                ),
              ),
              Observer(
                builder: (_) {
                  return TextFormField(
                    decoration: InputDecoration(
                      labelText: AppText.playerPagePlayerNameTitle,
                      labelStyle: AppTheme.defaultTextFieldLabelStyle,
                    ),
                    style: AppTheme.defaultTextFieldStyle,
                    validator: (value) => _validatePlayerName(value),
                    controller: nameController,
                    focusNode: nameFocusNode,
                    readOnly: widget.viewModel.visualState.isDeleted,
                  );
                },
              ),
              const SizedBox(height: Dimensions.standardSpacing),
              Observer(
                builder: (_) => TextFormField(
                  decoration: InputDecoration(
                    labelText: AppText.playerPagePlayerBggNameTitle,
                    labelStyle: AppTheme.defaultTextFieldLabelStyle,
                  ),
                  style: AppTheme.defaultTextFieldStyle,
                  controller: bggNameController,
                  autocorrect: false,
                  readOnly: widget.viewModel.visualState.isDeleted,
                ),
              ),
              const SizedBox(height: Dimensions.standardSpacing),
              Observer(
                builder: (_) => switch (widget.viewModel.visualState) {
                  Create() || Deleted() => const SizedBox.shrink(),
                  _ => _PlayerActions(
                      viewModel: widget.viewModel,
                      extrasStore: widget.extrasStore,
                    ),
                },
              ),
            ],
          ),
        );

  String? _validatePlayerName(String? value) {
    if (value!.isEmpty) {
      return AppText.playerPageNavigateAway;
    }

    return null;
  }

  Future<void> _handlePickingAndSavingAvatar(ImageSource imageSource) async {
    final avatarFile = await imagePicker.pickImage(source: imageSource);
    if (avatarFile?.path.isEmpty ?? true) {
      return;
    }

    widget.viewModel.updatePlayerWorkingCopy(
      widget.viewModel.playerWorkingCopy!.copyWith(
        avatarFileToSave: avatarFile,
        // MK Temporarily assign direct path to the file, until user saves the changes for the player and saves the image into the Documents storage.
        avatarImageUri: avatarFile!.path,
      ),
    );
  }

  Future<void> _handleWillPop(BuildContext context, {required bool didPop}) async {
    if (didPop) {
      return;
    }

    if (!widget.viewModel.hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }

    await showDialog<AlertDialog>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(AppText.playerPageGoBackUnsavedChangesTitle),
          content: Text(AppText.playerPageNavigateAway),
          elevation: Dimensions.defaultElevation,
          actions: <Widget>[
            TextButton(
              child: Text(AppText.cancel),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              style: TextButton.styleFrom(backgroundColor: AppColors.redColor),
              onPressed: () => Navigator.of(context).popUntil(
                ModalRoute.withName(HomePage.pageRoute),
              ),
              child: Text(
                AppText.playerPageNavigateAway,
                style: TextStyle(color: AppColors.defaultTextColor),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createOrUpdatePlayer(BuildContext context) async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    widget.viewModel.playerWorkingCopy =
        widget.viewModel.playerWorkingCopy!.copyWith(name: nameController.text);

    final operationSucceeded =
        await widget.viewModel.createPlayer(widget.viewModel.playerWorkingCopy!);
    if (!operationSucceeded || !context.mounted) {
      return;
    }

    _showPlayerUpdatedSnackbar(
      context,
      widget.viewModel.playerWorkingCopy!,
      isEditMode: widget.viewModel.visualState.isEditMode,
    );
    nameFocusNode.unfocus();
  }

  Future<void> _showDeletePlayerDialog(BuildContext context) async {
    await showDialog<AlertDialog>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            sprintf(
              AppText.playerPageGoBackUnsavedChangesTitle,
              [widget.viewModel.playerWorkingCopy!.name],
            ),
          ),
          content: Text(AppText.playerPageDeleteConfirmationContent),
          elevation: Dimensions.defaultElevation,
          actions: <Widget>[
            TextButton(
              child: Text(AppText.cancel),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              style: TextButton.styleFrom(backgroundColor: AppColors.redColor),
              onPressed: () async {
                await widget.viewModel.deletePlayer();
                if (!context.mounted) {
                  return;
                }

                Navigator.popUntil(context, ModalRoute.withName(HomePage.pageRoute));
              },
              child: Text(
                AppText.delete,
                style: TextStyle(color: AppColors.defaultTextColor),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showPlayerUpdatedSnackbar(
    BuildContext context,
    Player playerToAddOrUpdate, {
    required bool isEditMode,
  }) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: tr('Player ', 'Joueur ')),
                TextSpan(
                  text: '${playerToAddOrUpdate.name} ',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextSpan(text: isEditMode ? tr('is saved', 'enregistré') : tr('is created', 'créé')),
              ],
            ),
          ),
          action: SnackBarAction(
            label: AppText.goBack,
            onPressed: () {
              if (!context.mounted) {
                return;
              }

              Navigator.of(context).pop();
            },
          ),
        ),
      );

  Future<void> _restorePlayer(BuildContext context) async {
    final operationSucceeded = await widget.viewModel.restorePlayer();
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(
          operationSucceeded
              ? AppText.playerPagePlayerRestoreSuccessfully
              : AppText.playerPagePlayerRestoreFailure,
        ),
        backgroundColor: operationSucceeded ? AppColors.greenColor : AppColors.redColor,
      ),
    );
  }
}

class _PlayerActions extends StatelessWidget {
  const _PlayerActions({
    required this.viewModel,
    required this.extrasStore,
  });

  final PlayerViewModel viewModel;
  final PlayerExtrasStore extrasStore;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final player = viewModel.playerWorkingCopy!;
          final isMe = extrasStore.myPlayerId == player.id;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: Dimensions.standardSpacing,
                runSpacing: Dimensions.standardSpacing,
                children: [
                  InkWell(
                    onTap: () => extrasStore.setMyPlayerId(isMe ? null : player.id),
                    child: StatsFilterChip(
                      label: isMe ? AppText.playerThisIsYou : AppText.playerThisIsMe,
                      isActive: isMe,
                      icon: isMe ? AppIcons.checked : AppIcons.unchecked,
                    ),
                  ),
                  if (viewModel.isBggUser && !viewModel.hasUnsavedChanges)
                    InkWell(
                      onTap: () => Navigator.pushNamed(
                        context,
                        BggImportPage.pageRoute,
                        arguments: BggImportPageArguments(player: player),
                      ),
                      child: StatsFilterChip(
                        label: AppText.playerImportFromBgg,
                        icon: AppIcons.download,
                      ),
                    ),
                ],
              ),
              if (viewModel.isBggUser && viewModel.hasUnsavedChanges)
                Text(
                  AppText.playerImportSaveFirst,
                  style: AppTheme.theme.textTheme.titleMedium,
                ),
            ],
          );
        },
      );
}

class _DeletedPlayerBanner extends StatelessWidget {
  const _DeletedPlayerBanner();

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 40,
              child: Container(
                color: AppColors.redColor,
                child: Center(
                  child: Text(AppText.playerPagePlayerDeletedBanner),
                ),
              ),
            ),
          ),
        ],
      );
}

class _PlayerAvatar extends StatelessWidget {
  const _PlayerAvatar({
    required this.playerWorkingCopy,
    required this.onPickImage,
  });

  final Player playerWorkingCopy;
  final void Function(ImageSource imageSource)? onPickImage;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 220,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 190,
              child: ElevatedContainer(
                elevation: AppStyles.defaultElevation,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
                  child: Hero(
                    tag: '${AnimationTags.playerImageHeroTag}${playerWorkingCopy.id}',
                    child: PlayerImage(imageUri: playerWorkingCopy.avatarImageUri),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Dimensions.halfStandardSpacing),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // TODO RippleEffect needs to be replaced by a proper button, to allow for disabled state
                  RippleEffect(
                    onTap: () => onPickImage != null ? onPickImage!(ImageSource.gallery) : null,
                    child: Padding(
                      padding: EdgeInsets.all(Dimensions.halfStandardSpacing),
                      child: Row(
                        children: [
                          CustomIconButton(
                            AppIcon(
                              AppIcons.photos,
                              color: AppColors.defaultTextColor,
                            ),
                          ),
                          SizedBox(width: Dimensions.standardSpacing),
                          Text(AppText.playerPagePickPhoto),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Dimensions.standardSpacing),
                  RippleEffect(
                    onTap: () => onPickImage != null ? onPickImage!(ImageSource.camera) : null,
                    child: Padding(
                      padding: EdgeInsets.all(Dimensions.halfStandardSpacing),
                      child: Row(
                        children: [
                          CustomIconButton(
                            AppIcon(AppIcons.camera, color: AppColors.defaultTextColor),
                          ),
                          SizedBox(width: Dimensions.standardSpacing),
                          Text(AppText.playerPageTakePhoto),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
