import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../models/community/community_media.dart';
import '../../utilities/launcher_helper.dart';
import '../../utilities/video_link.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';

/// Languages that the user can pick for a guide.
const Map<String, String> guideLanguages = {
  '': AppText.guidesNoLanguage,
  'fr': 'Français',
  'en': 'English',
  'ar': 'العربية',
  'de': 'Deutsch',
  'es': 'Español',
  'it': 'Italiano',
};

/// Tapping it opens the video, for example in the YouTube app.
class GuideRow extends StatelessWidget {
  const GuideRow({
    required this.guide,
    required this.onDelete,
    this.hasGameName = false,
    super.key,
  });

  static const double _thumbnailWidth = 112;

  final GameGuide guide;

  /// Null when the user may not delete it.
  final VoidCallback? onDelete;
  final bool hasGameName;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: PlayerStatisticsRow(
              leading: _thumbnail(),
              title: guide.title,
              subtitle: [
                if (hasGameName) guide.gameName,
                guide.isPrivate ? AppText.guidesOnlyMe : guide.user?.name ?? '?',
                if (guide.language.isNotEmpty) guideLanguages[guide.language] ?? guide.language,
              ].join(', '),
              hasSeparator: false,
              onTap: () => LauncherHelper.launchUri(
                context,
                guide.url,
                launchMode: LaunchMode.externalApplication,
              ),
            ),
          ),
          if (onDelete != null)
            IconButton(
              icon: const AppIcon(AppIcons.delete, color: AppColors.secondaryTextColor),
              tooltip: AppText.delete,
              onPressed: onDelete,
            ),
        ],
      );

  Widget _thumbnail() {
    final thumbnailUrl = VideoLink.tryParse(guide.url)?.thumbnailUrl;
    const icon = AppIcon(AppIcons.video, color: AppColors.accentColor, size: 40);
    return SizedBox(
      width: _thumbnailWidth,
      height: _thumbnailWidth * 9 / 16,
      child: thumbnailUrl == null
          ? const Center(child: icon)
          : ClipRRect(
              borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: thumbnailUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) =>
                        const ColoredBox(color: AppColors.primaryColorLight),
                  ),
                  const Center(child: icon),
                ],
              ),
            ),
    );
  }
}
