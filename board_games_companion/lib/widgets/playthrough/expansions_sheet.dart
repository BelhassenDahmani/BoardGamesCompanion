import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../services/expansions_service.dart';
import '../common/default_icon.dart';
import '../common/elevated_icon_button.dart';
import 'expansions_selector.dart';

/// What to write on the button that opens the expansions.
String expansionsLabel(int numberOfExpansions) => numberOfExpansions == 0
    ? AppText.expansionsAdd
    : sprintf(AppText.expansionsCountFormat, [numberOfExpansions]);

Future<void> showExpansionsSheet(
  BuildContext context, {
  required String baseGameId,
  required ExpansionsService expansionsService,
  required Set<String> selectedIds,
  required ValueChanged<Set<String>> onChanged,
}) {
  var expansionIds = selectedIds;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.primaryColorLight,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExpansionsSelector(
                baseGameId: baseGameId,
                expansionsService: expansionsService,
                selectedIds: expansionIds,
                onChanged: (newIds) {
                  setState(() => expansionIds = newIds);
                  onChanged(newIds);
                },
              ),
              ElevatedIconButton(
                title: AppText.ok,
                icon: const DefaultIcon(AppIcons.check),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
