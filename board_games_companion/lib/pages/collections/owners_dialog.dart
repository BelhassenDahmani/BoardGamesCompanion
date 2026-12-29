import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/player.dart';
import '../community/community_widgets.dart';

/// Lets the user tell who owns a game. Returns the ids of the players, null when cancelled.
class OwnersDialog extends StatefulWidget {
  const OwnersDialog({
    required this.gameName,
    required this.players,
    required this.ownerIds,
    super.key,
  });

  final String gameName;
  final List<Player> players;
  final List<String> ownerIds;

  @override
  State<OwnersDialog> createState() => _OwnersDialogState();
}

class _OwnersDialogState extends State<OwnersDialog> {
  static const int _maxPlayersWithoutSearch = 8;

  late final Set<String> _ownerIds = widget.ownerIds.toSet();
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
              if (widget.players.isEmpty) const Text(AppText.ownersNoPlayers),
              if (widget.players.length > _maxPlayersWithoutSearch)
                TextField(
                  style: AppTheme.defaultTextFieldStyle,
                  decoration: const InputDecoration(hintText: AppText.playerPageSearchHintText),
                  onChanged: (query) => setState(() => _query = query),
                ),
              for (final player in widget.players)
                if (matchesSearchQuery(player.name ?? '', _query))
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.accentColor,
                    checkColor: AppColors.onAccentColor,
                    title: Text(player.name ?? '', style: AppTheme.theme.textTheme.bodyLarge),
                    value: _ownerIds.contains(player.id),
                    onChanged: (isOwner) => setState(
                      () => isOwner ?? false
                          ? _ownerIds.add(player.id)
                          : _ownerIds.remove(player.id),
                    ),
                  ),
            ],
          ),
        ),
        actions: [
          CommunityTextButton(title: AppText.cancel, onPressed: () => Navigator.pop(context)),
          CommunityTextButton(
            title: AppText.ok,
            onPressed: () => Navigator.pop(context, _ownerIds.toList()),
          ),
        ],
      );
}
