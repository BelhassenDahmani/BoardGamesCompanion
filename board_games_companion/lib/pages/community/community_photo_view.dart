import 'dart:io';

import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../models/community/community_media.dart';
import '../../stores/community_media_store.dart';

/// Downloads a photo and shows it.
class CommunityPhotoView extends StatefulWidget {
  const CommunityPhotoView({
    required this.mediaStore,
    required this.photo,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    super.key,
  });

  final CommunityMediaStore mediaStore;
  final CommunityPhoto photo;
  final BoxFit fit;

  /// Saves memory where the photo is small.
  final int? cacheWidth;

  @override
  State<CommunityPhotoView> createState() => _CommunityPhotoViewState();
}

class _CommunityPhotoViewState extends State<CommunityPhotoView> {
  late Future<File> _file = widget.mediaStore.fileOf(widget.photo);

  @override
  void didUpdateWidget(CommunityPhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.id != widget.photo.id) {
      _file = widget.mediaStore.fileOf(widget.photo);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<File>(
        future: _file,
        builder: (_, snapshot) {
          final file = snapshot.data;
          if (file != null) {
            return Image.file(
              file,
              fit: widget.fit,
              cacheWidth: widget.cacheWidth,
              errorBuilder: (_, __, ___) => const _Placeholder(icon: Icons.broken_image),
            );
          }

          return snapshot.hasError
              ? InkWell(
                  onTap: () => setState(() => _file = widget.mediaStore.fileOf(widget.photo)),
                  child: const _Placeholder(icon: Icons.refresh),
                )
              : const _Placeholder(icon: Icons.photo);
        },
      );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.primaryColorLight,
        child: Center(child: Icon(icon, color: AppColors.secondaryTextColor)),
      );
}
