import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../injectable.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/edit_playthrough_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/coop_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/tile_positioned_rank_ribbon.dart';
import '../../widgets/player/player_image.dart';
import '../../widgets/playthrough/duration_dialog.dart';
import '../community/community_widgets.dart';
import '../edit_playthrough/edit_playthrough_page.dart';
import 'player_statistics_view_model.dart';

/// Opens the [play] itself when it's on this phone, where it can be changed. Otherwise shows what
/// is known about it.
Future<void> openPlay(
  BuildContext context,
  PlayerStatisticsViewModel viewModel,
  PlayerPlay play, {
  required String goBackPageRoute,
}) async {
  final communityStore = getIt.isRegistered<CommunityStore>() ? getIt<CommunityStore>() : null;
  final playthroughId = viewModel.isElsewhere
      ? _importedId(play.playthrough.id) ??
          viewModel.recordedPlayId(play.playthrough.id, communityStore?.me?.id)
      : play.playthrough.id;
  final boardGameId = viewModel.isElsewhere
      ? _boardGameIdOnThisPhone(playthroughId)
      : play.boardGame?.id;
  if (playthroughId != null && boardGameId != null) {
    await Navigator.pushNamed(
      context,
      EditPlaythroughPage.pageRoute,
      arguments: EditPlaythroughPageArguments(
        playthroughId: playthroughId,
        boardGameId: boardGameId,
        goBackPageRoute: goBackPageRoute,
      ),
    );
    return;
  }

  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: PlayDetailsPage.pageRoute),
      builder: (_) => PlayDetailsPage(
        viewModel: viewModel,
        play: play,
        communityStore: communityStore,
      ),
    ),
  );
}

/// The id of the copy that the user has made of a shared play.
String? _importedId(String sharedId) => getIt.isRegistered<PlayerExtrasStore>()
    ? getIt<PlayerExtrasStore>()
        .importedPlays
        .entries
        .where((entry) => entry.value == sharedId)
        .firstOrNull
        ?.key
    : null;

/// Null when the play, or its game, has been deleted since.
String? _boardGameIdOnThisPhone(String? playthroughId) {
  if (playthroughId == null || !getIt.isRegistered<PlaythroughsStore>()) {
    return null;
  }

  final boardGameId = getIt<PlaythroughsStore>()
      .finishedPlaythroughs
      .where((playthrough) => playthrough.id == playthroughId)
      .firstOrNull
      ?.boardGameId;
  return getIt<BoardGamesStore>().allBoardGamesMap.containsKey(boardGameId) ? boardGameId : null;
}

/// A play that was recorded on another phone, so it can only be read.
class PlayDetailsPage extends StatelessWidget {
  const PlayDetailsPage({
    required this.viewModel,
    required this.play,
    this.communityStore,
    super.key,
  });

  static const String pageRoute = '/playDetails';
  static const double _durationFontSize = 28;

  final PlayerStatisticsViewModel viewModel;
  final PlayerPlay play;

  /// Has the photos of the members.
  final CommunityStore? communityStore;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            play.boardGame?.name ?? AppText.playerPlaysRemovedGame,
            style: AppTheme.titleTextStyle,
          ),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) => ListView(
                padding: const EdgeInsets.all(Dimensions.standardSpacing),
                children: [
                  _header(),
                  const SizedBox(height: Dimensions.doubleStandardSpacing),
                  Text(
                    isCoopGame(play.boardGame)
                        ? AppText.editPlaythroughNoScoreResultHeaderTitle
                        : AppText.editPlaythroughScoresHeaderTitle,
                    style: AppTheme.titleTextStyle,
                  ),
                  const SizedBox(height: Dimensions.standardSpacing),
                  for (final score in viewModel.scoresOf(play)) _score(score),
                  if (viewModel.expansionNames(play.playthrough.id) case final expansions
                      when expansions.isNotEmpty) ...[
                    Text(AppText.expansionsPageTitle, style: AppTheme.titleTextStyle),
                    const SizedBox(height: Dimensions.standardSpacing),
                    Text(expansions.join('\n'), style: AppTheme.theme.textTheme.bodyLarge),
                    const SizedBox(height: Dimensions.doubleStandardSpacing),
                  ],
                  if (play.playthrough.notes case final notes? when notes.isNotEmpty) ...[
                    Text(AppText.editPlaythroughNotesHeaderTitle, style: AppTheme.titleTextStyle),
                    const SizedBox(height: Dimensions.standardSpacing),
                    for (final note in notes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Dimensions.standardSpacing),
                        child: Text(note.text, style: AppTheme.theme.textTheme.bodyLarge),
                      ),
                    const SizedBox(height: Dimensions.standardSpacing),
                  ],
                  if (_recorderName case final name?)
                    Text(
                      sprintf(AppText.playDetailsRecordedByFormat, [name]),
                      style: AppTheme.theme.textTheme.titleMedium,
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  String? get _recorderName {
    final recorderId = viewModel.recorderIdOf(play.playthrough.id);
    return recorderId == null
        ? null
        : communityStore?.user(recorderId)?.name ?? viewModel.player(recorderId)?.name;
  }

  Widget _header() {
    final startDate = play.playthrough.startDate.toLocal();
    final duration = play.playthrough.endDate?.difference(play.playthrough.startDate);
    return Column(
      children: [
        Text(
          DateFormat('EEEE d MMMM y').format(startDate),
          textAlign: TextAlign.center,
          style: AppTheme.theme.textTheme.bodyLarge,
        ),
        // Without a clock it's zero
        if (duration != null && duration > Duration.zero) ...[
          const SizedBox(height: Dimensions.standardSpacing),
          Text(
            AppText.editPlaythroughDurationHeaderTitle,
            style: AppTheme.theme.textTheme.titleMedium,
          ),
          Text(
            formatPlayDuration(duration),
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: _durationFontSize,
              fontWeight: FontWeight.bold,
              color: AppColors.accentColor,
            ),
          ),
        ],
      ],
    );
  }

  Widget _score(PlayScore score) {
    final isCoop = isCoopGame(play.boardGame);
    final isWin = score.result?.isWin;
    return Padding(
      padding: const EdgeInsets.only(bottom: Dimensions.doubleStandardSpacing),
      child: Row(
        spacing: Dimensions.doubleStandardSpacing,
        children: [
          SizedBox.fromSize(
            size: Dimensions.smallPlayerAvatarSize,
            child: Stack(
              children: [
                Positioned.fill(child: _photo(score.player)),
                if (!isCoop && score.result?.place != null)
                  PositionedTileRankRibbon(rank: score.result!.place!),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  score.player?.name ?? AppText.playDetailsOtherPlayer,
                  style: AppTheme.theme.textTheme.bodyLarge,
                ),
                if (score.isFirst)
                  Text(AppText.playDetailsWentFirst, style: AppTheme.theme.textTheme.titleMedium),
              ],
            ),
          ),
          if (isCoop)
            Row(
              spacing: Dimensions.standardSpacing,
              children: [
                const CoopIcon(),
                Text(
                  isWin == null
                      ? '-'
                      : isWin
                          ? AppText.editPlaythroughNoScoreResultWinText
                          : AppText.editPlaythroughNoScoreResultLossText,
                  style: AppTheme.theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: (isWin ?? false) ? AppColors.greenColor : AppColors.redColor,
                  ),
                ),
              ],
            )
          else
            Column(
              children: [
                Text(
                  score.points ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: Dimensions.doubleExtraLargeFontSize,
                  ),
                ),
                Text(
                  AppText.editPlaythroughScorePoints,
                  style: AppTheme.theme.textTheme.bodyMedium,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _photo(Player? player) {
    final user = player == null ? null : communityStore?.user(player.id);
    if (user != null) {
      return Center(
        child: CommunityUserAvatar(user: user, size: Dimensions.smallPlayerAvatarSize.width),
      );
    }

    return player?.avatarImageUri == null
        ? const Center(child: AppIcon(AppIcons.players, color: AppColors.secondaryTextColor))
        : PlayerImage(
            player: player,
            avatarImageSize: Dimensions.smallPlayerAvatarSize,
          );
  }
}
