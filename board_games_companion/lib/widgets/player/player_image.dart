import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/constants.dart';
import '../../models/hive/player.dart';
import '../../stores/community_pictures_store.dart';
import '../animations/image_fade_in_animation.dart';

/// The photo on the account of the [player], then the one on this phone, then the one that another
/// member has.
class PlayerImage extends StatelessWidget {
  const PlayerImage({
    super.key,
    this.place,
    this.imageUri,
    this.player,
    this.avatarImageSize,
  });

  final String? imageUri;

  /// Left out where the user picks a photo.
  final Player? player;
  final int? place;

  final Size? avatarImageSize;

  @override
  Widget build(BuildContext context) => player == null
      ? _localPhoto()
      : Observer(
          builder: (_) {
            final photo = remotePhotoOf(player!);
            return photo == null
                ? _localPhoto()
                : ClipRRect(
                    borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
                    child: Stack(
                      children: [
                        const _Placeholder(),
                        Positioned.fill(
                          child: Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
                        ),
                      ],
                    ),
                  );
          },
        );

  Widget _localPhoto() {
    final imageUri = this.imageUri ?? player?.avatarImageUri;
    // MK Reducing used memory when caching player avatar images.
    //
    // NOTE 1: Multiplying the size of the image to ensure there's no pixelation effect.
    // NOTE 2: Using only one dimension (longer one) to let the caching logic work out the aspect ratio of the image
    int? avatarImageCacheWidth;
    int? avatarImageCacheHeight;
    if (avatarImageSize != null) {
      if (avatarImageSize!.height > avatarImageSize!.width) {
        avatarImageCacheHeight = (avatarImageSize!.height * 1.5).toInt();
      } else {
        avatarImageCacheWidth = (avatarImageSize!.width * 1.5).toInt();
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
      child: Stack(
        children: [
          const _Placeholder(),
          if ((imageUri?.isEmpty ?? true) || imageUri == Constants.defaultAvatartAssetsPath)
            Positioned.fill(
              child: Image.asset(
                Constants.defaultAvatartAssetsPath,
                fit: BoxFit.cover,
                frameBuilder:
                    (BuildContext context, Widget child, int? frame, bool wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded) {
                    return child;
                  }

                  return ImageFadeInAnimation(frame: frame, child: child);
                },
              ),
            )
          else
            Positioned.fill(
              child: Image.file(
                File(imageUri!),
                fit: BoxFit.cover,
                cacheHeight: avatarImageCacheHeight,
                cacheWidth: avatarImageCacheWidth,
                frameBuilder: (_, Widget child, int? frame, bool wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded) {
                    return child;
                  }

                  return ImageFadeInAnimation(frame: frame, child: child);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryColor,
        borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
      ),
    );
  }
}
