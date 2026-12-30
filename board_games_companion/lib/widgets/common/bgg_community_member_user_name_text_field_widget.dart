import 'package:flutter/material.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';

class BggCommunityMemberUserNameTextField extends StatelessWidget {
  const BggCommunityMemberUserNameTextField({
    super.key,
    required TextEditingController controller,
    required Function() onSubmit,
  })  : _controller = controller,
        _onSubmit = onSubmit;

  final TextEditingController _controller;
  final Function _onSubmit;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      style: AppTheme.defaultTextFieldStyle,
      decoration: InputDecoration(
        hintText: AppText.importBggUsernameHint,
      ),
      onSubmitted: (username) {
        _onSubmit();
      },
    );
  }
}
