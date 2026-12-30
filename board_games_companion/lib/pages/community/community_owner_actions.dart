import 'package:flutter/material.dart';

import '../../common/app_text.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_store.dart';
import 'community_widgets.dart';

/// What the owner of a community can change about it, from more than one page.
mixin CommunityOwnerActions<T extends StatefulWidget> on CommunityActions<T> {
  CommunityStore get store;

  Future<void> changeLogo(String communityId) async {
    final logo = await pickCommunityPicture(context);
    if (logo != null && mounted) {
      await run(() => store.setPicture(logo, communityId: communityId));
    }
  }

  Future<void> removeLogo(String communityId) =>
      run(() => store.setPicture(null, communityId: communityId));

  Future<void> rename(Community community) async {
    final name = await askForText(
      AppText.communityRename,
      AppText.communityName,
      initialText: community.name,
    );
    if (name != null && mounted) {
      await run(() => store.renameCommunity(community.id, name));
    }
  }
}
