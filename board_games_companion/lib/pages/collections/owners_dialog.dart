import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../extensions/string_extensions.dart';
import '../../stores/game_owners_store.dart';
import '../../widgets/player/owner_widgets.dart';
import '../community/community_widgets.dart';

/// Lets the user tell who owns a game. Returns null when cancelled.
class OwnersDialog extends StatefulWidget {
  const OwnersDialog({
    required this.gameName,
    required this.candidates,
    required this.owners,
    required this.proposedOwners,
    super.key,
  });

  final String gameName;
  final List<GameOwner> candidates;
  final List<GameOwner> owners;
  final List<GameOwner> proposedOwners;

  @override
  State<OwnersDialog> createState() => _OwnersDialogState();
}

class _OwnersDialogState extends State<OwnersDialog> {
  static const int _maxPlayersWithoutSearch = 8;
  static const double _avatarSize = 36;

  late final Set<GameOwner> _owners = widget.owners.toSet();
  String _query = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text(AppText.ownersPick),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(widget.gameName, style: AppTheme.theme.textTheme.bodyLarge),
              if (widget.candidates.isEmpty) const Text(AppText.ownersNoPlayers),
              if (widget.candidates.length > _maxPlayersWithoutSearch)
                TextField(
                  style: AppTheme.defaultTextFieldStyle,
                  decoration: const InputDecoration(hintText: AppText.playerPageSearchHintText),
                  onChanged: (query) => setState(() => _query = query),
                ),
              for (final owner in widget.candidates)
                if (matchesSearchQuery(owner.name, _query))
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.accentColor,
                    checkColor: AppColors.onAccentColor,
                    secondary: OwnerAvatar(owner: owner, size: _avatarSize),
                    title: Text(owner.name, style: AppTheme.theme.textTheme.bodyLarge),
                    subtitle: widget.proposedOwners.contains(owner)
                        ? Text(
                            AppText.ownersFromCommunity,
                            style: AppTheme.theme.textTheme.titleMedium,
                          )
                        : null,
                    value: _owners.contains(owner),
                    onChanged: (isOwner) => setState(
                      () => isOwner ?? false
                          ? _owners.add(owner)
                          : _owners.remove(owner),
                    ),
                  ),
            ],
          ),
        ),
        actions: [
          CommunityTextButton(title: AppText.cancel, onPressed: () => Navigator.pop(context)),
          CommunityTextButton(
            title: AppText.ok,
            onPressed: () => Navigator.pop(context, _owners.toList()),
          ),
        ],
      );
}
