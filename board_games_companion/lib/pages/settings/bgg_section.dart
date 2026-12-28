import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../services/bgg_token_service.dart';
import '../../stores/community_token_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/players_store.dart';
import '../../utilities/launcher_helper.dart';
import '../../widgets/about/section_title.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../bgg_sync/bgg_import_page.dart';
import '../community/community_widgets.dart';

/// The token that BGG asks for, and who else may use it.
class BggSection extends StatefulWidget {
  const BggSection({
    required this.tokenService,
    required this.tokenStore,
    required this.extrasStore,
    required this.playersStore,
    super.key,
  });

  final BggTokenService tokenService;
  final CommunityTokenStore tokenStore;
  final PlayerExtrasStore extrasStore;
  final PlayersStore playersStore;

  @override
  State<BggSection> createState() => _BggSectionState();
}

class _BggSectionState extends State<BggSection> with CommunityActions {
  final _tokenController = TextEditingController();

  /// Whether the user wants to type a token although there is one from a community.
  bool _isTyping = false;

  BggTokenService get _tokenService => widget.tokenService;
  CommunityTokenStore get _tokenStore => widget.tokenStore;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
        child: Observer(
          builder: (context) {
            final hasToken = _tokenService.hasToken;
            final hasOwnToken = _tokenService.hasOwnToken;
            final ownCommunities = _tokenStore.ownCommunities;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle(title: AppText.settingsBggTitle, padding: EdgeInsets.zero),
                const SizedBox(height: Dimensions.standardSpacing),
                const Text(
                  AppText.settingsBggBody,
                  style: TextStyle(fontSize: Dimensions.mediumFontSize),
                ),
                const _Help(
                  title: AppText.settingsBggWhatTitle,
                  children: [_Lines(AppText.settingsBggWhat)],
                ),
                const _Help(
                  title: AppText.settingsBggHowTitle,
                  children: [
                    Text(AppText.settingsBggHowMember),
                    SizedBox(height: Dimensions.standardSpacing),
                    Text(AppText.settingsBggHowOwner),
                    SizedBox(height: Dimensions.standardSpacing),
                    _Lines(AppText.settingsBggHow, areNumbered: true),
                  ],
                ),
                if (isBusy) const LinearProgressIndicator(),
                if (hasToken)
                  Padding(
                    padding: const EdgeInsets.only(top: Dimensions.standardSpacing),
                    child: Text(
                      hasOwnToken ? AppText.settingsBggTokenSaved : AppText.settingsBggShared,
                      style: const TextStyle(color: AppColors.greenColor),
                    ),
                  ),
                if (!hasToken || (_isTyping && !hasOwnToken)) _field(),
                const SizedBox(height: Dimensions.standardSpacing),
                Wrap(
                  spacing: Dimensions.standardSpacing,
                  runSpacing: Dimensions.standardSpacing,
                  children: [
                    if (hasToken) _importButton(context),
                    if (hasOwnToken)
                      ElevatedIconButton(
                        title: AppText.settingsBggTokenRemove,
                        icon: const DefaultIcon(AppIcons.delete),
                        color: AppColors.redColor,
                        onPressed: isBusy ? null : () => _changeToken(''),
                      )
                    else if (hasToken && !_isTyping)
                      CommunityTextButton(
                        title: AppText.settingsBggOwnToken,
                        onPressed: () => setState(() => _isTyping = true),
                      )
                    else ...[
                      ElevatedIconButton(
                        title: AppText.settingsBggGetToken,
                        icon: const DefaultIcon(AppIcons.openOutside),
                        onPressed: () => LauncherHelper.launchUri(
                          context,
                          '${Constants.boardGameGeekBaseUrl}applications',
                          launchMode: LaunchMode.externalApplication,
                        ),
                      ),
                      ElevatedIconButton(
                        title: AppText.settingsBggTokenSave,
                        icon: const DefaultIcon(AppIcons.save),
                        onPressed: isBusy ? null : () => _changeToken(_tokenController.text),
                      ),
                    ],
                  ],
                ),
                if (hasToken && ownCommunities.isNotEmpty) ...[
                  const SizedBox(height: Dimensions.standardSpacing),
                  Text(
                    AppText.settingsBggShareTitle,
                    style: AppTheme.theme.textTheme.bodyLarge,
                  ),
                  for (final community in ownCommunities)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppColors.accentColor,
                      title: Text(community.name, style: AppTheme.theme.textTheme.bodyLarge),
                      value: _tokenStore.isShared(community.id),
                      onChanged: isBusy
                          ? null
                          : (isShared) => run(
                                () => _tokenStore.setShared(community.id, isShared: isShared),
                              ),
                    ),
                  Text(
                    AppText.settingsBggShareHint,
                    style: AppTheme.theme.textTheme.titleMedium,
                  ),
                ],
              ],
            );
          },
        ),
      );

  Widget _field() => TextField(
        controller: _tokenController,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        style: AppTheme.defaultTextFieldStyle,
        decoration: const InputDecoration(hintText: AppText.settingsBggTokenHint),
      );

  Widget _importButton(BuildContext context) => ElevatedIconButton(
        title: AppText.settingsBggImportPlays,
        icon: const DefaultIcon(AppIcons.download),
        onPressed: () {
          final me = widget.playersStore.playersById[widget.extrasStore.myPlayerId];
          if (me == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(AppText.bggImportPickMe),
              ),
            );
          } else {
            Navigator.pushNamed(
              context,
              BggImportPage.pageRoute,
              arguments: BggImportPageArguments(player: me),
            );
          }
        },
      );

  Future<void> _changeToken(String token) async {
    await run(() => _tokenStore.changeToken(token));
    _tokenController.clear();
    if (mounted) {
      setState(() => _isTyping = false);
    }
  }
}

/// A question that shows its answer when tapped.
class _Help extends StatelessWidget {
  const _Help({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: Dimensions.standardSpacing),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          iconColor: AppColors.accentColor,
          collapsedIconColor: AppColors.accentColor,
          title: Text(
            title,
            style: AppTheme.theme.textTheme.bodyLarge?.copyWith(color: AppColors.accentColor),
          ),
          children: children,
        ),
      );
}

class _Lines extends StatelessWidget {
  const _Lines(this.lines, {this.areNumbered = false});

  static const double _markWidth = 24;

  final List<String> lines;
  final bool areNumbered;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final (index, line) in lines.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Dimensions.halfStandardSpacing),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _markWidth,
                    child: Text(
                      areNumbered ? '${index + 1}.' : '•',
                      style: const TextStyle(color: AppColors.accentColor),
                    ),
                  ),
                  Expanded(child: Text(line)),
                ],
              ),
            ),
        ],
      );
}
