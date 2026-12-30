import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import 'default_icon.dart';
import 'elevated_icon_button.dart';

/// Asks a friend for an invitation, through any other app.
class SendUsernameButton extends StatelessWidget {
  const SendUsernameButton({required this.username, super.key});

  final String username;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
        child: Center(
          child: ElevatedIconButton(
            title: AppText.usernameSend,
            icon: const DefaultIcon(AppIcons.share),
            onPressed: () => SharePlus.instance.share(
              ShareParams(text: sprintf(AppText.usernameMessageFormat, [username])),
            ),
          ),
        ),
      );
}
