import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_pictures_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/section_tab_bar.dart';
import 'community_widgets.dart';

/// The logo and the name of a community in large, which shrink into the title when scrolling.
class CommunityHeader extends StatelessWidget {
  const CommunityHeader({
    required this.community,
    required this.subtitle,
    required this.tabs,
    required this.actions,
    this.leading,
    this.onLogoTap,
    super.key,
  });

  static const double _height = 224;
  static const double _logoSize = 92;
  static const double _smallLogoSize = 32;
  static const double _editIconSize = 26;
  static const double _nameSize = 26;
  static const double _backgroundOpacity = 0.35;
  static const double _blur = 18;

  final Community? community;
  final String subtitle;
  final SectionTabBar tabs;
  final List<Widget> actions;
  final Widget? leading;

  /// Null for those who can't change the logo.
  final VoidCallback? onLogoTap;

  @override
  Widget build(BuildContext context) => SliverAppBar(
        pinned: true,
        expandedHeight: _height,
        leading: leading,
        actions: actions,
        bottom: tabs,
        flexibleSpace: community == null
            ? null
            : LayoutBuilder(
                builder: (context, constraints) {
                  final top = MediaQuery.paddingOf(context).top;
                  final minimum = top + kToolbarHeight + tabs.preferredSize.height;
                  // From 1 for the whole header to 0 for the title alone
                  final openness = ((constraints.maxHeight - minimum) /
                          (_height + top - minimum))
                      .clamp(0.0, 1.0);
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      _background(community!),
                      if (openness > 0.4)
                        Positioned(
                          top: top + Dimensions.standardSpacing,
                          bottom: tabs.preferredSize.height,
                          left: kToolbarHeight,
                          right: kToolbarHeight,
                          child: Opacity(
                            opacity: ((openness - 0.4) / 0.6).clamp(0.0, 1.0),
                            child: FittedBox(fit: BoxFit.scaleDown, child: _large(community!)),
                          ),
                        )
                      else
                        Positioned(
                          top: top,
                          height: kToolbarHeight,
                          left: kToolbarHeight,
                          right: kToolbarHeight * actions.length,
                          child: Opacity(
                            opacity: 1 - openness / 0.4,
                            child: _small(community!),
                          ),
                        ),
                    ],
                  );
                },
              ),
      );

  /// The logo again, large and out of focus.
  Widget _background(Community community) => Observer(
        builder: (_) {
          final bytes = communityPictures[community.pictureId];
          return Stack(
            fit: StackFit.expand,
            children: [
              if (bytes != null)
                ClipRect(
                  child: Opacity(
                    opacity: _backgroundOpacity,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: _blur, sigmaY: _blur),
                      child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
                    ),
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      if (bytes == null) AppColors.primaryColorExtraLight else Colors.transparent,
                      AppColors.primaryColor,
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _large(Community community) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onLogoTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: AppTheme.defaultBorderRadius,
                    border: Border.all(color: AppColors.accentColor, width: 2),
                  ),
                  child: _logo(community, _logoSize),
                ),
                if (onLogoTap != null)
                  const Positioned(
                    right: -_editIconSize / 4,
                    bottom: -_editIconSize / 4,
                    child: CircleAvatar(
                      radius: _editIconSize / 2,
                      backgroundColor: AppColors.primaryColorExtraLight,
                      child: AppIcon(
                        AppIcons.edit,
                        size: _editIconSize * 0.6,
                        color: AppColors.accentColorLight,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Dimensions.standardSpacing),
          Text(community.name, style: AppTheme.titleTextStyle.copyWith(fontSize: _nameSize)),
          Text(subtitle, style: AppTheme.theme.textTheme.titleMedium),
        ],
      );

  Widget _small(Community community) => Row(
        spacing: Dimensions.standardSpacing,
        children: [
          _logo(community, _smallLogoSize),
          Flexible(
            child: Text(
              community.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.titleTextStyle,
            ),
          ),
        ],
      );

  Widget _logo(Community community, double size) => CommunityPicture(
        pictureId: community.pictureId,
        name: community.name,
        size: size,
        isRound: false,
      );
}
