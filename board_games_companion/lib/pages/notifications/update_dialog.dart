import 'dart:async';

import 'package:fimber/fimber.dart';
import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/app_update.dart';
import '../../services/app_updates.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../community/community_widgets.dart';

const Widget _logo = Image(image: AssetImage('assets/icons/eagle.png'), height: 90);

/// Asks whether to install the [update] now.
Future<void> showUpdateDialog(BuildContext context, AppUpdates updates, AppUpdate update) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(updates: updates, update: update),
    );

/// What has changed in the versions that the user hasn't seen yet.
Future<void> showPatchNotes(BuildContext context, List<PatchNotes> versions) => showDialog<void>(
      context: context,
      builder: (_) => PatchNotesDialog(versions: versions),
    );

enum _Step { offer, downloading, ready }

class UpdateDialog extends StatefulWidget {
  const UpdateDialog({required this.updates, required this.update, super.key});

  final AppUpdates updates;
  final AppUpdate update;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  static const int _bytesInMegabyte = 1000000;

  _Step _step = _Step.offer;
  double _progress = 0;
  String? _error;

  /// Whether the phone has refused the direct way.
  bool _isRefused = false;

  AppUpdate get _update => widget.update;

  @override
  Widget build(BuildContext context) => AppDialog(
        title: sprintf(AppText.updateTitleFormat, [_update.version]),
        picture: _logo,
        buttons: [
          if (_step != _Step.downloading) ...[
            ElevatedIconButton(
              title: _error != null
                  ? AppText.updateRetry
                  : _step == _Step.ready
                      ? AppText.updateInstall
                      : sprintf(AppText.updateButtonFormat, [_update.version]),
              icon: const AppIcon(AppIcons.update, color: AppColors.onAccentColor),
              onPressed: () => _install(),
            ),
            CommunityTextButton(
              title: AppText.updateLater,
              color: AppColors.secondaryTextColor,
              onPressed: () {
                unawaited(widget.updates.postpone(_update));
                Navigator.pop(context);
              },
            ),
          ],
        ],
        children: [
          if (_step == _Step.offer) ...[
            Text(AppText.updateWhatsNew, style: AppTheme.theme.textTheme.bodyLarge),
            const SizedBox(height: Dimensions.standardSpacing),
            for (final note in _update.patchNotes.current) _Note(note: note, isShort: true),
            const SizedBox(height: Dimensions.standardSpacing),
            Text(AppText.updateHint, style: AppTheme.theme.textTheme.titleMedium),
          ],
          if (_step == _Step.downloading) ...[
            LinearProgressIndicator(
              value: _progress == 0 ? null : _progress,
              color: AppColors.accentColor,
              backgroundColor: AppColors.lineColor,
            ),
            const SizedBox(height: Dimensions.standardSpacing),
            Text(
              sprintf(AppText.updateDownloadingFormat, [
                (_progress * 100).floor(),
                (_update.size / _bytesInMegabyte).toStringAsFixed(0),
              ]),
              textAlign: TextAlign.center,
              style: AppTheme.theme.textTheme.titleMedium,
            ),
          ],
          if (_step == _Step.ready) ...[
            const LinearProgressIndicator(
              color: AppColors.accentColor,
              backgroundColor: AppColors.lineColor,
            ),
            const SizedBox(height: Dimensions.standardSpacing),
            Text(
              AppText.updateReady,
              textAlign: TextAlign.center,
              style: AppTheme.theme.textTheme.bodyLarge,
            ),
          ],
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: Dimensions.standardSpacing),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: AppTheme.theme.textTheme.bodyLarge?.copyWith(color: AppColors.redColor),
              ),
            ),
        ],
      );

  Future<void> _install() async {
    setState(() {
      _step = _Step.downloading;
      _progress = 0;
      _error = null;
    });
    String? path;
    try {
      path = await widget.updates.download(_update, onProgress: (progress) {
        // Not for every few bytes
        if (mounted && (progress - _progress >= .01 || progress == 1)) {
          setState(() => _progress = progress);
        }
      });
      _show(_Step.ready);
      if (_isRefused) {
        await widget.updates.open(path);
      } else {
        await widget.updates.install(path, onFailed: ({required isCancelled}) {
          _isRefused = !isCancelled;
          _show(_Step.offer, isCancelled ? null : AppText.updateNotInstalled);
        });
      }
    } catch (e) {
      Fimber.w('Update to ${_update.version}', ex: e);
      _isRefused = path != null;
      _show(_Step.offer, path == null ? AppText.updateFailed : AppText.updateNotInstalled);
    }
  }

  void _show(_Step step, [String? error]) {
    if (mounted) {
      setState(() {
        _step = step;
        _error = error;
      });
    }
  }
}

class PatchNotesDialog extends StatelessWidget {
  const PatchNotesDialog({required this.versions, super.key});

  final List<PatchNotes> versions;

  @override
  Widget build(BuildContext context) => AppDialog(
        title: sprintf(AppText.patchNotesTitleFormat, [versions.first.version]),
        picture: _logo,
        buttons: [
          ElevatedIconButton(
            title: AppText.patchNotesClose,
            icon: const AppIcon(AppIcons.play, color: AppColors.onAccentColor),
            onPressed: () => Navigator.pop(context),
          ),
        ],
        children: [
          Text(
            AppText.patchNotesSubtitle,
            textAlign: TextAlign.center,
            style: AppTheme.theme.textTheme.titleMedium,
          ),
          const SizedBox(height: Dimensions.oneAndHalfStandardSpacing),
          for (final (index, version) in versions.indexed) ...[
            if (index > 0) ...[
              const SizedBox(height: Dimensions.standardSpacing),
              Text(
                sprintf(AppText.drawerVersionFormat, [version.version]),
                style: AppTheme.titleTextStyle,
              ),
              const SizedBox(height: Dimensions.standardSpacing),
            ],
            for (final note in version.current) _Note(note: note),
          ],
        ],
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.note, this.isShort = false});

  static const double _iconSize = 18;

  final PatchNote note;
  final bool isShort;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(
          bottom: isShort ? Dimensions.halfStandardSpacing : Dimensions.oneAndHalfStandardSpacing,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Dimensions.standardSpacing,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: AppIcon(AppIcons.gift, size: _iconSize, color: AppColors.accentColor),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title,
                    style: AppTheme.theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: isShort ? null : FontWeight.bold,
                      color: isShort ? null : AppColors.accentColorLight,
                    ),
                  ),
                  if (!isShort) Text(note.text, style: AppTheme.theme.textTheme.titleMedium),
                ],
              ),
            ),
          ],
        ),
      );
}
