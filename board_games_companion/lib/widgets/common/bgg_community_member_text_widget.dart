import 'package:flutter/material.dart';

import '../../common/app_text.dart';
import '../../common/dimensions.dart';

/// What the BGG username is good for.
class BggCommunityMemberText extends StatelessWidget {
  const BggCommunityMemberText({
    this.fontSize = Dimensions.mediumFontSize,
    super.key,
  });

  final double fontSize;

  @override
  Widget build(BuildContext context) =>
      Text(AppText.importBggUsernameIntro, style: TextStyle(fontSize: fontSize));
}
