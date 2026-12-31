import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../injectable.dart';
import '../../models/hive/player.dart';
import '../../pages/community/community_widgets.dart';
import '../../stores/community_pictures_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import 'player_image.dart';

/// The title of a page about one or more players, behind their photos.
class PlayerTitle extends StatelessWidget {
  const PlayerTitle({required this.title, required this.avatars, super.key});

  PlayerTitle.of(List<Player> players, {required this.title, super.key})
      : avatars = [for (final player in players) PlayerTitleAvatar(player: player)];

  static const double avatarSize = 36;

  final String title;
  final List<Widget> avatars;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final avatar in avatars) ...[
            avatar,
            const SizedBox(width: Dimensions.standardSpacing),
          ],
          Flexible(
            // Long names get smaller instead of being cut off
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, style: AppTheme.titleTextStyle),
            ),
          ),
        ],
      );
}

/// The photo of the account, then the one on this phone, then the first letter of the name.
class PlayerTitleAvatar extends StatelessWidget {
  const PlayerTitleAvatar({
    required this.player,
    this.size = PlayerTitle.avatarSize,
    super.key,
  });

  final Player player;
  final double size;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final imageUri = player.avatarImageUri;
          if (accountPhotoOf(player) != null ||
              (imageUri.isNotEmpty && imageUri != Constants.defaultAvatartAssetsPath)) {
            return ClipOval(
              child: SizedBox.square(
                dimension: size,
                child: PlayerImage(
                  player: player,
                  avatarImageSize: Size.square(size),
                ),
              ),
            );
          }

          // The players of shared plays have the id of their account
          final userId = getIt.isRegistered<CommunityPlaysStore>()
              ? getIt<CommunityPlaysStore>().userIdOf(player) ?? player.id
              : player.id;
          final user = getIt.isRegistered<CommunityStore>()
              ? getIt<CommunityStore>().user(userId)
              : null;
          return user == null
              ? CommunityPicture(pictureId: null, name: player.name ?? '', size: size)
              : CommunityUserAvatar(user: user, size: size);
        },
      );
}
