import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_store.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import 'game_table_page.dart';
import 'seats_view.dart';

final DateFormat _dateFormat = DateFormat('EEE d MMM, HH:mm');

String formatTableDate(DateTime date) => _dateFormat.format(date);

class GameTableRow extends StatelessWidget {
  const GameTableRow({
    required this.table,
    required this.store,
    this.hasCommunityName = false,
    super.key,
  });

  static const Size _seatsSize = Size(116, 96);

  final GameTable table;
  final CommunityStore store;
  final bool hasCommunityName;

  @override
  Widget build(BuildContext context) => PlayerStatisticsRow(
        leading: Opacity(
          opacity: table.isCancelled ? 0.4 : 1,
          child: SeatsView(
            size: _seatsSize,
            seats: table.seats,
            players: table.withStatus(TablePlayerStatus.joined),
            hostId: table.hostId,
            myId: store.me?.id,
            gameId: table.gameId ?? table.id,
            imageUrl: store.imageUrlOf(table),
          ),
        ),
        title: table.gameName,
        subtitle: [
          formatTableDate(table.startsAt),
          switch (table.visibility) {
            TableVisibility.open => '',
            TableVisibility.closed => AppText.tableClosed,
            TableVisibility.hidden => AppText.tableHidden,
          },
          if (table.location.isNotEmpty) table.location,
          if (!table.isCancelled && table.optionsFor(TableVoteKind.date).isNotEmpty)
            AppText.tableVoteDateOpen,
          if (!table.isCancelled && table.optionsFor(TableVoteKind.game).isNotEmpty)
            AppText.tableVoteGameOpen,
          if (hasCommunityName) table.communityName,
        ].where((text) => text.isNotEmpty).join('\n'),
        value: table.isCancelled
            ? AppText.tableCancelled
            : table.freeSeats > 0
                ? sprintf(AppText.tableFreeFormat, [table.freeSeats])
                : AppText.tableFull,
        valueColor: table.isCancelled
            ? AppColors.redColor
            : table.freeSeats > 0
                ? AppColors.greenColor
                : null,
        onTap: () => Navigator.pushNamed(context, GameTablePage.pageRoute, arguments: table.id),
      );
}
