import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../pages/community/community_widgets.dart';
import '../../stores/community_pictures_store.dart';
import '../../stores/game_owners_store.dart';
import '../../stores/player_photos_store.dart';
import 'player_image.dart';

/// The photo of the account, then the one on this phone, then a letter.
class OwnerAvatar extends StatelessWidget {
  const OwnerAvatar({required this.owner, required this.size, super.key});

  final GameOwner owner;
  final double size;

  @override
  Widget build(BuildContext context) => Observer(builder: (_) => _photo());

  Widget _photo() {
    final imageUri = owner.player?.avatarImageUri ?? '';
    final hasPhoto = communityPictures[owner.pictureId] != null ||
        (imageUri.isNotEmpty && imageUri != Constants.defaultAvatartAssetsPath);
    final sharedPhoto = hasPhoto ? null : sharedPhotoOf(name: owner.player?.name ?? owner.name);
    if (sharedPhoto != null) {
      return ClipOval(
        child: Image.memory(
          sharedPhoto,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    return communityPictures[owner.pictureId] != null ||
            imageUri.isEmpty ||
            imageUri == Constants.defaultAvatartAssetsPath
        ? CommunityPicture(pictureId: owner.pictureId, name: owner.player?.name ?? owner.name, size: size)
        : ClipOval(
            child: SizedBox.square(
              dimension: size,
              child: PlayerImage(imageUri: imageUri, avatarImageSize: Size.square(size)),
            ),
          );
  }
}

/// A few avatars, one a bit over the other.
class OwnerAvatars extends StatelessWidget {
  const OwnerAvatars({required this.owners, required this.size, super.key});

  static const int _maxAvatars = 3;
  static const double _visiblePart = 0.7;

  final List<GameOwner> owners;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shownOwners = owners.take(_maxAvatars).toList();
    return SizedBox(
      width: shownOwners.isEmpty ? 0 : size * (1 + _visiblePart * (shownOwners.length - 1)),
      height: size,
      child: Stack(
        children: [
          for (final (index, owner) in shownOwners.indexed)
            Positioned(
              left: size * _visiblePart * index,
              child: OwnerAvatar(owner: owner, size: size),
            ),
        ],
      ),
    );
  }
}

/// Whose a game is: photo and name.
class OwnersLine extends StatelessWidget {
  const OwnersLine({
    required this.owners,
    this.label,
    this.alignment = MainAxisAlignment.center,
    super.key,
  });

  static const double _avatarSize = 28;
  static const double _lineHeight = 1.2;
  static const int _maxLines = 2;

  final List<GameOwner> owners;

  /// Instead of the names.
  final String? label;
  final MainAxisAlignment alignment;

  static double heightOf(BuildContext context) =>
      max(
        _avatarSize,
        MediaQuery.textScalerOf(context).scale(Dimensions.smallFontSize) *
            _lineHeight *
            _maxLines,
      ).ceilToDouble() +
      Dimensions.halfStandardSpacing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Dimensions.halfStandardSpacing),
        child: Row(
          mainAxisAlignment: alignment,
          spacing: Dimensions.halfStandardSpacing,
          children: [
            if (owners.isNotEmpty) OwnerAvatars(owners: owners, size: _avatarSize),
            Flexible(
              child: Text(
                label ?? owners.names,
                maxLines: _maxLines,
                overflow: TextOverflow.ellipsis,
                style: (owners.isEmpty
                        ? AppTheme.theme.textTheme.titleMedium
                        : AppTheme.theme.textTheme.bodyMedium)
                    ?.copyWith(fontSize: Dimensions.smallFontSize, height: _lineHeight),
              ),
            ),
          ],
        ),
      );
}

extension OwnerNames on Iterable<GameOwner> {
  String get names =>
      isEmpty ? AppText.ownersUnknown : map((owner) => owner.name).join(', ');
}
