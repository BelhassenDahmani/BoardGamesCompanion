import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/plays_sharing.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import 'community_statistics_card.dart';
import 'community_widgets.dart';

/// Whether the user still has to say what the [community] sees of their plays.
bool needsPlaysQuestion(Community community) =>
    community.canShareAllPlays && community.sharesAllPlays == null;

/// Asks what the [community] may see of the plays of the user.
Future<PlaysSharing?> askWhatToShare(BuildContext context, Community community) =>
    showAppMenu<PlaysSharing>(
      context,
      title: sprintf(AppText.sharingTitleFormat, [community.name]),
      canGoBack: false,
      header: Text(
        '${AppText.sharingText}\n\n${AppText.sharingChange}',
        style: AppTheme.theme.textTheme.bodyMedium,
      ),
      options: [
        for (final sharing in PlaysSharing.values)
          MenuOption(
            value: sharing,
            title: sharing.title,
            subtitle: sharing.hint,
            icon: iconOfSharing(sharing),
          ),
      ],
    );

IconData iconOfSharing(PlaysSharing sharing) => switch (sharing) {
      PlaysSharing.all => AppIcons.plays,
      PlaysSharing.withMembers => AppIcons.players,
      PlaysSharing.nothing => AppIcons.hidden,
    };

enum _Me { suggestion, pick, create, later }

/// Asks which player of this phone the user is. A new user has none, and is added.
Future<void> askWhoIAm(
  BuildContext context,
  CommunityPlaysStore playsStore,
  CommunityUser me,
) async {
  final suggestion = playsStore.suggestedPlayerOf(me);
  final choice = await showAppMenu<_Me>(
    context,
    title: AppText.setupMe,
    header: Text(AppText.setupMeHint, style: AppTheme.theme.textTheme.bodyMedium),
    options: [
      if (suggestion != null)
        MenuOption(
          value: _Me.suggestion,
          title: sprintf(AppText.setupItIsFormat, [suggestion.name ?? '']),
          icon: AppIcons.thatIsMe,
        ),
      if (playsStore.players.isNotEmpty)
        const MenuOption(value: _Me.pick, title: AppText.setupPick, icon: AppIcons.allPlayers),
      if (suggestion == null)
        MenuOption(
          value: _Me.create,
          title: sprintf(AppText.setupCreateFormat, [me.name]),
          icon: AppIcons.add,
        ),
      const MenuOption(value: _Me.later, title: AppText.setupLater, icon: AppIcons.close),
    ],
  );
  if (!context.mounted) {
    return;
  }

  switch (choice) {
    case _Me.suggestion:
      await playsStore.link(me, suggestion);
    case _Me.pick:
      await pickPlayerOf(context, playsStore, me, (player) => playsStore.link(me, player));
    case _Me.create:
      await playsStore.createMe();
    case _Me.later || null:
      break;
  }
}

/// Says why the plays of the user are missing, for as long as they are.
class CommunitySetupCard extends StatefulWidget {
  const CommunitySetupCard({
    required this.store,
    required this.playsStore,
    required this.communityId,
    required this.onShowMembers,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String communityId;
  final VoidCallback onShowMembers;

  @override
  State<CommunitySetupCard> createState() => _CommunitySetupCardState();
}

class _CommunitySetupCardState extends State<CommunitySetupCard> with CommunityActions {
  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final me = widget.store.me;
          final unknownMembers = widget.playsStore.unknownMembersOf(widget.communityId);
          if (me == null || widget.playsStore.isSetupHidden(widget.communityId, unknownMembers)) {
            return const SizedBox.shrink();
          }

          final isMeUnknown = unknownMembers.contains(me);
          final others = unknownMembers.where((member) => member != me).length;
          return Container(
            margin: const EdgeInsets.all(Dimensions.standardSpacing),
            padding: const EdgeInsets.fromLTRB(
              Dimensions.oneAndHalfStandardSpacing,
              Dimensions.oneAndHalfStandardSpacing,
              Dimensions.oneAndHalfStandardSpacing,
              0,
            ),
            decoration: BoxDecoration(
              color: AppColors.primaryColorLight,
              borderRadius: BorderRadius.circular(AppStyles.panelContainerCornerRadius),
              border: Border.all(color: AppColors.accentColor, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isBusy) const LinearProgressIndicator(),
                Text(
                  isMeUnknown ? AppText.setupTitleMe : AppText.setupTitleOthers,
                  style: AppTheme.titleTextStyle,
                ),
                const SizedBox(height: Dimensions.halfStandardSpacing),
                Text(AppText.setupText, style: AppTheme.theme.textTheme.titleMedium),
                if (isMeUnknown)
                  PlayerStatisticsRow(
                    leading: const AppIcon(AppIcons.thatIsMe, color: AppColors.accentColor),
                    title: AppText.setupMe,
                    hasSeparator: others > 0,
                    onTap: isBusy ? null : () => _linkMe(me),
                  ),
                if (others > 0)
                  PlayerStatisticsRow(
                    leading: const AppIcon(AppIcons.players, color: AppColors.accentColor),
                    title: sprintf(AppText.setupOthersFormat, [others]),
                    subtitle: AppText.setupOthersHint,
                    hasSeparator: false,
                    onTap: widget.onShowMembers,
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: CommunityTextButton(
                    title: AppText.setupHide,
                    color: AppColors.secondaryTextColor,
                    onPressed: () =>
                        widget.playsStore.hideSetup(widget.communityId, unknownMembers),
                  ),
                ),
              ],
            ),
          );
        },
      );

  Future<void> _linkMe(CommunityUser me) async {
    await askWhoIAm(context, widget.playsStore, me);
    if (mounted && widget.playsStore.playerOf(me) != null) {
      await run(() => widget.playsStore.load(widget.communityId));
    }
  }
}
