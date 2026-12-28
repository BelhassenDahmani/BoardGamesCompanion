import 'dart:io';
import 'dart:ui' as ui;

import 'package:fimber/fimber.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../models/play_stats_filter.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'period_review_card.dart';

/// Sums up a year, or any other period, on a picture that can be shared.
class PeriodReviewPage extends StatefulWidget {
  const PeriodReviewPage({
    required this.viewModel,
    super.key,
  });

  static const String pageRoute = '/periodReview';

  final PlayerStatisticsViewModel viewModel;

  @override
  State<PeriodReviewPage> createState() => _PeriodReviewPageState();
}

class _PeriodReviewPageState extends State<PeriodReviewPage> {
  /// Sharp enough for any phone, without ending up with a huge file.
  static const double _imagePixelRatio = 3;

  final _cardKey = GlobalKey();
  late Player? _player = widget.viewModel.me;
  PlayStatsFilter _filter = const PlayStatsFilter().withPeriod(PlayStatsPeriod.thisYear);
  bool _isSharing = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.reviewPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final now = DateTime.now();
                final year = _filter.month == null ? _filter.yearOf(now) : null;
                final review = widget.viewModel.review(_player, _filter);

                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PlayStatsFilterBar(
                        filter: _filter,
                        playedGames: const [],
                        firstYear: widget.viewModel.firstYear,
                        isOnlyPeriod: true,
                        canClear: false,
                        onChanged: (filter) => setState(() => _filter = filter),
                        additionalFilters: [
                          InkWell(
                            onTap: () async => _pickPlayer(context),
                            child: StatsFilterChip(
                              label: _player?.name ?? AppText.reviewEveryone,
                              isActive: _player != null,
                            ),
                          ),
                          if (_player != null)
                            InkWell(
                              onTap: () => setState(() => _player = null),
                              child: const StatsFilterChip(
                                label: AppText.reviewEveryone,
                                icon: AppIcons.allPlayers,
                              ),
                            ),
                        ],
                      ),
                      if (review == null)
                        const Padding(
                          padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
                          child: Text(AppText.reviewNothingPlayed),
                        )
                      else ...[
                        RepaintBoundary(
                          key: _cardKey,
                          child: PeriodReviewCard(
                            title: PlayStatsFilterBar.describePeriod(_filter),
                            player: _player,
                            review: review,
                            previousReview: year == null
                                ? null
                                : widget.viewModel.review(_player, _filter.withYear(year - 1)),
                            previousYear: year == null ? null : year - 1,
                            statistics: _player == null
                                ? null
                                : widget.viewModel.statistics(_player!, _filter),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
                          child: Center(
                            child: ElevatedIconButton(
                              title: AppText.reviewShare,
                              icon: const DefaultIcon(AppIcons.share),
                              onPressed: _isSharing ? null : () => _share(context),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

  Future<void> _pickPlayer(BuildContext context) async {
    final player = await Navigator.push<Player>(
      context,
      MaterialPageRoute<Player>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<Player>(
          title: AppText.playersComparisonPickPlayer,
          searchHint: AppText.playerPageSearchHintText,
          items: widget.viewModel.playersWithPlays,
          nameOf: (player) => player.name ?? '',
          leadingOf: (player) => PlayerStatisticsAvatar(player: player),
        ),
      ),
    );
    if (player != null && mounted) {
      setState(() => _player = player);
    }
  }

  Future<void> _share(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSharing = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _imagePixelRatio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/tn-dice-companion.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
      );
    } catch (e, stack) {
      Fimber.e('Failed to share the review', ex: e, stacktrace: stack);
      messenger.showSnackBar(SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(sprintf(AppText.reviewShareFailedFormat, ['$e'])),
      ));
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }
}
