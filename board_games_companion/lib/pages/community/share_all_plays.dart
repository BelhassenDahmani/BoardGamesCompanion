import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../models/community/community_models.dart';
import 'community_widgets.dart';

/// Whether the user still has to say what the [community] sees of their plays.
bool needsPlaysQuestion(Community community) =>
    community.canShareAllPlays && community.sharesAllPlays == null;

/// Asks a new member whether they show all of their plays, or only the ones with other members.
Future<bool?> askToShareAllPlays(BuildContext context, Community community) => showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(
          sprintf(AppText.shareAllTitleFormat, [community.name]),
          style: AppTheme.titleTextStyle,
        ),
        content: const SingleChildScrollView(child: Text(AppText.shareAllText)),
        actions: [
          CommunityTextButton(
            title: AppText.shareAllNo,
            onPressed: () => Navigator.pop(context, false),
          ),
          CommunityTextButton(
            title: AppText.shareAllYes,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
