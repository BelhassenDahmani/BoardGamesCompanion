import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../models/community/community_models.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import 'game_table_page.dart';

final DateFormat _dateFormat = DateFormat('EEE d MMM, HH:mm');

String formatTableDate(DateTime date) => _dateFormat.format(date);

class GameTableRow extends StatelessWidget {
  const GameTableRow({
    required this.table,
    this.hasCommunityName = false,
    super.key,
  });

  final GameTable table;
  final bool hasCommunityName;

  @override
  Widget build(BuildContext context) => PlayerStatisticsRow(
        leading: Icon(
          switch (table.visibility) {
            TableVisibility.open => Icons.event_seat,
            TableVisibility.closed => Icons.lock,
            TableVisibility.hidden => Icons.visibility_off,
          },
          color: AppColors.accentColor,
        ),
        title: table.gameName,
        subtitle: [
          formatTableDate(table.startsAt),
          if (table.location.isNotEmpty) table.location,
          if (hasCommunityName) table.communityName,
        ].join('\n'),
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
