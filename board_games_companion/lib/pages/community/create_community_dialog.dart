import 'dart:convert';

import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../widgets/common/app_icon.dart';
import 'community_widgets.dart';

typedef NewCommunity = ({String name, String? logo});

/// Asks for the name and the logo of a new community. Returns null when cancelled.
class CreateCommunityDialog extends StatefulWidget {
  const CreateCommunityDialog({super.key});

  @override
  State<CreateCommunityDialog> createState() => _CreateCommunityDialogState();
}

class _CreateCommunityDialogState extends State<CreateCommunityDialog> {
  static const double _logoSize = 96;

  final _nameController = TextEditingController();

  /// A small JPEG in base64.
  String? _logo;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text(AppText.communityCreate),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => _pickLogo(),
                child: Column(
                  children: [
                    Container(
                      width: _logoSize,
                      height: _logoSize,
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: AppTheme.defaultBorderRadius,
                        border: Border.all(color: AppColors.accentColor),
                      ),
                      child: _logo == null
                          ? const AppIcon(AppIcons.photo, color: AppColors.accentColor, size: 40)
                          : Image.memory(base64Decode(_logo!), fit: BoxFit.cover),
                    ),
                    const SizedBox(height: Dimensions.halfStandardSpacing),
                    Text(
                      _logo == null ? AppText.communityAddLogo : AppText.communityChangeLogo,
                      style: const TextStyle(color: AppColors.accentColor),
                    ),
                  ],
                ),
              ),
              CommunityTextField(controller: _nameController, label: AppText.communityName),
              Text(
                AppText.communitySharingNotice,
                style: AppTheme.theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
        actions: [
          CommunityTextButton(title: AppText.cancel, onPressed: () => Navigator.pop(context)),
          CommunityTextButton(title: AppText.ok, onPressed: () => _submit()),
        ],
      );

  Future<void> _pickLogo() async {
    final logo = await pickCommunityPicture(context);
    if (logo != null && mounted) {
      setState(() => _logo = logo);
    }
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      Navigator.pop<NewCommunity>(context, (name: name, logo: _logo));
    }
  }
}
