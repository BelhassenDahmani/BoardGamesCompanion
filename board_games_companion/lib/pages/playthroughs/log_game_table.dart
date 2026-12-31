import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../stores/community_pictures_store.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/playthrough/expansions_sheet.dart';
import '../community/seats_view.dart';

/// The game on its table, which fills up with whoever plays.
class LogGameTable extends StatelessWidget {
  const LogGameTable({
    required this.boardGame,
    required this.players,
    required this.myPlayerId,
    required this.onPickPlayers,
    required this.onCreatePlayer,
    required this.numberOfExpansions,
    required this.onPickExpansions,
    super.key,
  });

  static const double _tableHeight = 250;
  static const double _photoOpacity = 0.22;
  static const int _defaultSeats = 4;

  /// More chairs than that are only shown when somebody sits on them.
  static const int _maxSeats = 10;

  final BoardGameDetails? boardGame;
  final List<Player> players;
  final String? myPlayerId;
  final VoidCallback onPickPlayers;
  final VoidCallback onCreatePlayer;
  final int numberOfExpansions;

  /// Null when the game has no expansions.
  final VoidCallback? onPickExpansions;

  @override
  Widget build(BuildContext context) {
    final maxPlayers = boardGame?.maxPlayers ?? 0;
    final seats = max(
      players.length,
      min(_maxSeats, maxPlayers == 0 ? _defaultSeats : maxPlayers),
    );
    final gameId = boardGame?.id ?? '';
    final imageUrl = boardGame?.imageUrl ?? boardGame?.thumbnailUrl;
    return Stack(
      children: [
        Positioned.fill(
          child: ClipRect(
            child: Opacity(
              opacity: _photoOpacity,
              child: FittedBox(
                fit: BoxFit.cover,
                child: GamePhoto(id: gameId, imageUrl: imageUrl, size: _tableHeight),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (_, constraints) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onPickPlayers,
                  child: SeatsView(
                    size: Size(min(constraints.maxWidth, _tableHeight * 1.6), _tableHeight),
                    seats: seats,
                    players: [
                      for (final player in players)
                        CommunityUser(id: player.id, username: player.name ?? ''),
                    ],
                    playersWithPhoto: {
                      for (final player in players)
                        if (accountPhotoOf(player) != null ||
                            (player.avatarImageUri.isNotEmpty &&
                                player.avatarImageUri != Constants.defaultAvatartAssetsPath))
                          player.id: player,
                    },
                    myId: myPlayerId,
                    gameId: gameId,
                    imageUrl: imageUrl,
                    hasNames: true,
                    onFreeSeatTap: onPickPlayers,
                  ),
                ),
              ),
              const SizedBox(height: Dimensions.standardSpacing),
              Text(
                players.isEmpty
                    ? AppText.logGameTableHint
                    : sprintf(AppText.logGameSeatsFormat, [players.length, seats]),
                style: AppTheme.theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.defaultTextColor,
                ),
              ),
              const SizedBox(height: Dimensions.standardSpacing),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Dimensions.standardSpacing,
                runSpacing: Dimensions.standardSpacing,
                children: [
                  if (players.isNotEmpty)
                    InkWell(
                      onTap: onPickPlayers,
                      child: StatsFilterChip(
                        label: AppText.logGameChangePlayers,
                        icon: AppIcons.players,
                      ),
                    ),
                  InkWell(
                    onTap: onCreatePlayer,
                    child: StatsFilterChip(
                      label: AppText.logGameNewPlayer,
                      icon: AppIcons.add,
                    ),
                  ),
                  if (onPickExpansions != null)
                    InkWell(
                      onTap: onPickExpansions,
                      child: StatsFilterChip(
                        label: expansionsLabel(numberOfExpansions),
                        icon: AppIcons.expansions,
                        isActive: numberOfExpansions > 0,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
