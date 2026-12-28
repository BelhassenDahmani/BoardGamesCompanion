import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../models/home_community.dart';
import '../../services/community_client.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_page.dart';

/// For whoever has no games of their own: the ones of their communities are more interesting.
class CommunitySuggestion extends StatefulWidget {
  const CommunitySuggestion({required this.store, super.key});

  final CommunityStore store;

  @override
  State<CommunitySuggestion> createState() => _CommunitySuggestionState();
}

class _CommunitySuggestionState extends State<CommunitySuggestion> {
  @override
  void initState() {
    super.initState();
    if (widget.store.isSignedIn && !widget.store.isLoaded) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    try {
      await widget.store.refresh();
    } on CommunityException {
      // The other row still leads to the communities
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) => StatisticsCard(
          title: AppText.homeCommunitySuggestion,
          children: [
            for (final community in widget.store.communities)
              PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.home),
                title: sprintf(AppText.homeCommunityShowFormat, [community.name]),
                onTap: () => homeCommunityId.value = community.id,
              ),
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.community),
              title: AppText.homeCommunityJoin,
              hasSeparator: false,
              onTap: () => Navigator.pushNamed(context, CommunityPage.pageRoute),
            ),
          ],
        ),
      );
}
