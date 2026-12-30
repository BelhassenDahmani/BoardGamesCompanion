import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_language.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/bgg/bgg_plays_import_raport.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/text/item_property_title_widget.dart';
import '../../widgets/elevated_container.dart';

class BggPlaysImportReportDialog extends StatelessWidget {
  const BggPlaysImportReportDialog({
    required this.username,
    required this.boardGameId,
    required this.report,
    super.key,
  });

  final BggPlaysImportRaport report;
  final String username;
  final String boardGameId;

  static const double _minWidth = 340;
  static const double _maxWidth = 380;

  static const double _minHeight = 400;
  static const double _maxHeight = 500;

  static const String pageRoute = '/bggPlaysImportDialog';

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;

    final bggPlaysImportReportDialogWidth =
        max(_minWidth, min(width - 2 * Dimensions.doubleStandardSpacing, _maxWidth));
    final bggPlaysImportReportDialogHeight =
        max(_minHeight, min(height - 2 * Dimensions.doubleStandardSpacing, _maxHeight));

    return Material(
      color: Colors.transparent,
      child: Center(
        child: SizedBox(
          width: bggPlaysImportReportDialogWidth,
          child: ElevatedContainer(
            backgroundColor: AppColors.primaryColorLight,
            elevation: AppStyles.defaultElevation,
            child: Padding(
              padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    AppText.importPlaysReportImportReportTitle,
                    style: AppTheme.theme.textTheme.displayMedium,
                  ),
                  const SizedBox(height: Dimensions.doubleStandardSpacing),
                  LimitedBox(
                    maxHeight: bggPlaysImportReportDialogHeight,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ItemPropertyTitle(
                              AppText.importPlaysReportImportedPlaysSectionTitle),
                          _ImportedPlays(report: report),
                          if (report.createdPlayers.isNotEmpty) ...[
                            const SizedBox(height: Dimensions.standardSpacing),
                            ItemPropertyTitle(
                                AppText.importPlaysReportImportedPlayersSectionTitle),
                            const SizedBox(height: Dimensions.halfStandardSpacing),
                            _ImportedPlayers(players: report.createdPlayers),
                          ],
                          if (report.errors.isNotEmpty) ...[
                            const SizedBox(height: Dimensions.standardSpacing),
                            ItemPropertyTitle(
                              AppText.importPlaysReportImportErrorsSectionTitle,
                            ),
                            const SizedBox(height: Dimensions.halfStandardSpacing),
                            Column(
                              children: [
                                for (final error in report.errors) Text(error.description!),
                              ],
                            )
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Dimensions.doubleStandardSpacing),
                  _ActionButtons(
                    onOk: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportedPlays extends StatelessWidget {
  const _ImportedPlays({
    required this.report,
  });

  final BggPlaysImportRaport report;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: tr('Imported ', 'Importé ')),
          TextSpan(
            text: '${report.percentageOfImportedGames.toStringAsFixed(0)}%',
            style: AppTheme.titleTextStyle.copyWith(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: tr(' of plays', ' des parties') + ' (${report.playsImported} / ${report.playsToImportTotal})'),
        ],
      ),
    );
  }
}

class _ImportedPlayers extends StatelessWidget {
  const _ImportedPlayers({
    required this.players,
  });

  final List<String> players;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
      child: Wrap(
        direction: Axis.horizontal,
        spacing: Dimensions.standardSpacing,
        alignment: WrapAlignment.spaceEvenly,
        children: [
          for (final player in players)
            Chip(
              padding: const EdgeInsets.all(Dimensions.standardSpacing),
              backgroundColor: AppColors.primaryColor.withAlpha(
                AppStyles.opacity80Percent,
              ),
              label: Text(
                player,
                style: const TextStyle(color: AppColors.defaultTextColor),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.onOk,
  });

  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: SizedBox.shrink()),
        ElevatedIconButton(
          title: AppText.importPlaysOkButtonText,
          icon: const AppIcon(AppIcons.check),
          color: AppColors.accentColor,
          onPressed: onOk,
        ),
      ],
    );
  }
}
