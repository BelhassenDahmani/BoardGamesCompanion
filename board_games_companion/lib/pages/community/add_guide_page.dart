import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/seats_calculator.dart';
import '../../utilities/video_link.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';
import 'guide_row.dart';

Future<void> openAddGuidePage(
  BuildContext context, {
  required CommunityStore store,
  required CommunityMediaStore mediaStore,
  String? communityId,
  String? gameId,
  String gameName = '',
}) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: AddGuidePage.pageRoute),
        builder: (_) => AddGuidePage(
          store: store,
          mediaStore: mediaStore,
          communityId: communityId,
          gameId: gameId,
          gameName: gameName,
        ),
      ),
    );

/// Adds a link to a video about a game, for the user or for one of their communities.
class AddGuidePage extends StatefulWidget {
  const AddGuidePage({
    required this.store,
    required this.mediaStore,
    this.communityId,
    this.gameId,
    this.gameName = '',
    super.key,
  });

  static const String pageRoute = '/addGuide';

  final CommunityStore store;
  final CommunityMediaStore mediaStore;
  final String? communityId;
  final String? gameId;
  final String gameName;

  @override
  State<AddGuidePage> createState() => _AddGuidePageState();
}

class _AddGuidePageState extends State<AddGuidePage> with CommunityActions {
  final _linkController = TextEditingController();
  final _titleController = TextEditingController();
  late final _gameController = TextEditingController(text: widget.gameName);
  late String? _gameId = widget.gameId;
  late String _pickedName = widget.gameName;
  late String? _communityId = widget.communityId;
  String _language = '';

  /// The link that the title was looked up for.
  String? _knownUrl;

  @override
  void initState() {
    super.initState();
    _linkController.addListener(_lookUpTitle);
  }

  @override
  void dispose() {
    _linkController.dispose();
    _titleController.dispose();
    _gameController.dispose();
    super.dispose();
  }

  Future<void> _lookUpTitle() async {
    final link = VideoLink.tryParse(_linkController.text);
    if (link == null || link.youTubeId == null || link.url == _knownUrl) {
      return;
    }

    _knownUrl = link.url;
    final title = await widget.mediaStore.titleOf(link);
    if (title != null && mounted && _titleController.text.isEmpty && _knownUrl == link.url) {
      _titleController.text = title;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(AppText.guidesAdd, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final communityId = _communityId;
                final games = communityId == null
                    ? null
                    : widget.store.details(communityId)?.games;
                return ListView(
                  children: [
                    if (isBusy) const LinearProgressIndicator(),
                    StatisticsCard(
                      title: AppText.guidesVideo,
                      children: [
                        CommunityTextField(
                          controller: _linkController,
                          label: AppText.guidesLink,
                          keyboardType: TextInputType.url,
                        ),
                        PlayerStatisticsRow(
                          leading: const AppIcon(AppIcons.paste),
                          title: AppText.guidesPaste,
                          hasSeparator: false,
                          onTap: () => _paste(),
                        ),
                        CommunityTextField(
                          controller: _titleController,
                          label: AppText.guidesTitle,
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: StatsFilterMenu<String>(
                            value: _language,
                            label: guideLanguages[_language]!,
                            isActive: _language.isNotEmpty,
                            options: guideLanguages,
                            onSelected: (language) => setState(() => _language = language),
                          ),
                        ),
                      ],
                    ),
                    StatisticsCard(
                      title: AppText.tableGame,
                      children: [
                        CommunityTextField(controller: _gameController, label: AppText.tableGame),
                        if (games?.isNotEmpty ?? false)
                          PlayerStatisticsRow(
                            title: AppText.tablePickGame,
                            leading: const AppIcon(AppIcons.search),
                            hasSeparator: false,
                            onTap: () async {
                              final game = await pickCommunityGame(context, games!);
                              if (game != null && mounted) {
                                setState(() {
                                  _gameController.text = game.name;
                                  _pickedName = game.name;
                                  _gameId = game.id;
                                });
                              }
                            },
                          ),
                      ],
                    ),
                    StatisticsCard(
                      title: AppText.guidesWho,
                      children: [
                        _audience(null, AppText.guidesOnlyMe),
                        for (final community in widget.store.communities)
                          _audience(community.id, community.name),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
                      child: Center(
                        child: ElevatedIconButton(
                          title: AppText.communitySave,
                          icon: const DefaultIcon(AppIcons.check),
                          onPressed: isBusy ? null : () => _save(),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _audience(String? communityId, String title) => PlayerStatisticsRow(
        leading: AppIcon(
          communityId == _communityId ? AppIcons.picked : AppIcons.notPicked,
        ),
        title: title,
        onTap: () => setState(() => _communityId = communityId),
      );

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
    if (text.isNotEmpty && mounted) {
      _linkController.text = text;
    }
  }

  Future<void> _save() async {
    final link = VideoLink.tryParse(_linkController.text);
    final gameName = _gameController.text.trim();
    final title = _titleController.text.trim();
    final error = link == null
        ? AppText.guidesNeedsLink
        : gameName.isEmpty
            ? AppText.tableNeedsGame
            : null;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    final communityId = _communityId;
    final games =
        communityId == null ? null : widget.store.details(communityId)?.games;
    final isSaved = await run(() => widget.mediaStore.addGuide(
          communityId: communityId,
          gameId: gameName == _pickedName
              ? _gameId
              : findCommunityGame(gameName, games ?? const [])?.id,
          gameName: gameName,
          link: link!,
          title: title.isEmpty ? gameName : title,
          language: _language,
        ));
    if (isSaved && mounted) {
      Navigator.pop(context);
    }
  }
}
