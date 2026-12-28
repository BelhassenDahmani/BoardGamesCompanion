import 'package:flutter/material.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';

/// Gets a user who forgot the password back in, with a code sent by email.
class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({required this.store, this.email = '', super.key});

  static const String pageRoute = '/passwordReset';
  static const int minimumPasswordLength = 8;

  final CommunityStore store;
  final String email;

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> with CommunityActions {
  late final _emailController = TextEditingController(text: widget.email.trim());
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hasCode = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.passwordResetTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: ListView(
              children: [
                if (isBusy) const LinearProgressIndicator(),
                StatisticsCard(
                  title: AppText.passwordResetTitle,
                  children: [
                    const Text(AppText.passwordResetIntro),
                    CommunityTextField(
                      controller: _emailController,
                      label: AppText.communityEmail,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    if (_hasCode) ..._newPassword() else ..._request(),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  List<Widget> _request() => [
        Center(
          child: ElevatedIconButton(
            title: AppText.passwordResetSend,
            icon: const DefaultIcon(AppIcons.next),
            onPressed: isBusy ? null : () => _send(),
          ),
        ),
        CommunityTextButton(
          title: AppText.passwordResetHaveCode,
          onPressed: () => setState(() => _hasCode = true),
        ),
      ];

  List<Widget> _newPassword() => [
        CommunityTextField(
          controller: _codeController,
          label: AppText.passwordResetCode,
          keyboardType: TextInputType.number,
        ),
        CommunityTextField(
          controller: _passwordController,
          label: AppText.communityNewPassword,
          isPassword: true,
        ),
        const SizedBox(height: Dimensions.standardSpacing),
        Center(
          child: ElevatedIconButton(
            title: AppText.passwordResetSave,
            icon: const DefaultIcon(AppIcons.check),
            onPressed: isBusy ? null : () => _save(),
          ),
        ),
        CommunityTextButton(
          title: AppText.passwordResetSendAgain,
          onPressed: isBusy ? null : () => _send(),
        ),
      ];

  void _show(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _send() async {
    if (_emailController.text.trim().isEmpty) {
      _show(AppText.passwordResetNeedsEmail);
      return;
    }

    final isSent = await run(
      () => widget.store.requestPasswordCode(_emailController.text),
      successMessage: AppText.passwordResetSent,
    );
    if (isSent && mounted) {
      setState(() => _hasCode = true);
    }
  }

  Future<void> _save() async {
    final error = _emailController.text.trim().isEmpty
        ? AppText.passwordResetNeedsEmail
        : _codeController.text.trim().isEmpty
            ? AppText.passwordResetNeedsCode
            : _passwordController.text.length < PasswordResetPage.minimumPasswordLength
                ? AppText.communityPassword
                : null;
    if (error != null) {
      _show(error);
      return;
    }

    await run(
      () => widget.store.resetPassword(
        _emailController.text,
        _codeController.text,
        _passwordController.text,
      ),
      successMessage: AppText.communityPasswordChanged,
    );
    // The code signs in, even when the password was refused
    if (widget.store.isSignedIn && mounted) {
      Navigator.pop(context);
    }
  }
}
