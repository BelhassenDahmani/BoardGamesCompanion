import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_media.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import 'community_photo_view.dart';
import 'community_widgets.dart';

/// Shows the photos full screen, swiping goes to the next one.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    required this.store,
    required this.mediaStore,
    required this.photos,
    required this.initialIndex,
    super.key,
  });

  static const String pageRoute = '/communityPhoto';

  final CommunityStore store;
  final CommunityMediaStore mediaStore;
  final List<CommunityPhoto> photos;
  final int initialIndex;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> with CommunityActions {
  static final DateFormat _dateFormat = DateFormat('d MMM y');

  late final _pageController = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  CommunityPhoto get _photo => widget.photos[_index];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final myId = widget.store.me?.id;
    final canDelete = _photo.user.id == myId ||
        widget.store.community(_photo.communityId)?.ownerId == myId;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          _photo.gameName.isEmpty ? AppText.communityPhotos : _photo.gameName,
          style: AppTheme.titleTextStyle,
        ),
        actions: [
          if (canDelete)
            IconButton(
              icon: const AppIcon(AppIcons.delete),
              tooltip: AppText.delete,
              onPressed: isBusy ? null : () => _delete(),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (isBusy) const LinearProgressIndicator(),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.photos.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (_, index) => InteractiveViewer(
                  maxScale: 5,
                  child: CommunityPhotoView(
                    mediaStore: widget.mediaStore,
                    photo: widget.photos[index],
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
              child: Observer(
                builder: (_) => Column(
                  children: [
                    if (_photo.caption.isNotEmpty)
                      Text(_photo.caption, style: AppTheme.theme.textTheme.bodyLarge),
                    Text(
                      [
                        _dateFormat.format(_photo.takenAt),
                        sprintf(AppText.photosByFormat, [_photo.user.name]),
                      ].join(', '),
                      style: AppTheme.theme.textTheme.titleMedium,
                    ),
                    if (_players.isNotEmpty)
                      Text(
                        _players,
                        textAlign: TextAlign.center,
                        style: AppTheme.theme.textTheme.titleMedium,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _players => [
        for (final member in widget.store.details(_photo.communityId)?.members ?? const [])
          if (_photo.playerIds.contains(member.id)) member.name,
      ].join(', ');

  Future<void> _delete() async {
    final isConfirmed = await confirm(AppText.delete, AppText.photosDeleteWarning);
    if (!isConfirmed || !mounted) {
      return;
    }

    final photo = _photo;
    if (await run(() => widget.mediaStore.deletePhoto(photo)) && mounted) {
      Navigator.pop(context);
    }
  }
}
