import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../services/community_client.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../community/community_page.dart';
import '../community/crowns_tab.dart';

/// The kings and queens of all games, in one of the communities of the user.
class AllCrowns extends StatefulWidget {
  const AllCrowns({required this.store, required this.playsStore, super.key});

  final CommunityStore store;
  final CommunityPlaysStore playsStore;

  @override
  State<AllCrowns> createState() => _AllCrownsState();
}

class _AllCrownsState extends State<AllCrowns> {
  /// Null for the first one.
  String? _communityId;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// What was loaded before is there without internet too.
  Future<void> _load() async {
    if (_isBusy || !widget.store.isSignedIn) {
      return;
    }

    setState(() => _isBusy = true);
    try {
      await widget.store.refresh();
      await widget.playsStore.loadAll();
    } on CommunityException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final communities = widget.store.communities.toList();
          if (communities.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(Dimensions.standardSpacing),
              children: [
                if (_isBusy) const LinearProgressIndicator(),
                const Text(AppText.crownsJoin),
                PlayerStatisticsRow(
                  leading: const AppIcon(AppIcons.community),
                  title: AppText.homeCommunityJoin,
                  hasSeparator: false,
                  onTap: () => Navigator.pushNamed(context, CommunityPage.pageRoute),
                ),
              ],
            );
          }

          final community = communities.firstWhere(
            (community) => community.id == _communityId,
            orElse: () => communities.first,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (communities.length > 1)
                Padding(
                  padding: const EdgeInsets.all(Dimensions.standardSpacing),
                  child: Wrap(
                    spacing: Dimensions.standardSpacing,
                    runSpacing: Dimensions.standardSpacing,
                    children: [
                      for (final other in communities)
                        InkWell(
                          onTap: () => setState(() => _communityId = other.id),
                          child: StatsFilterChip(
                            label: other.name,
                            icon: AppIcons.community,
                            isActive: other.id == community.id,
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: CrownsTab(
                  key: ValueKey(community.id),
                  store: widget.store,
                  playsStore: widget.playsStore,
                  communityId: community.id,
                  isBusy: _isBusy,
                  onRefresh: () => _load(),
                ),
              ),
            ],
          );
        },
      );
}
