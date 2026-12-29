import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:basics/basics.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../common/animation_tags.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/board_game_details.dart';
import '../animations/image_fade_in_animation.dart';
import '../common/app_icon.dart';
import 'board_game_name.dart';

/// A wheel of games that stops at a random one, or wherever the user turns it to.
class GameSpinner extends StatefulWidget {
  const GameSpinner({required this.boardGames, required this.onGameSelected, super.key});

  final List<BoardGameDetails> boardGames;
  final ValueChanged<BoardGameDetails> onGameSelected;

  @override
  State<GameSpinner> createState() => GameSpinnerState();
}

class GameSpinnerState extends State<GameSpinner> {
  static const Duration _debounceDuration = Duration(milliseconds: 300);
  static const Duration _spinDuration = Duration(seconds: 2);
  static const int _minimumItemsToPass = 20;
  static const double _itemHeight = 80;
  static const double _itemSqueeze = 1.2;

  final _controller = FixedExtentScrollController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> spin() async {
    if (widget.boardGames.isEmpty) {
      return;
    }

    await _controller.animateToItem(
      _controller.selectedItem + _minimumItemsToPass + Random().nextInt(widget.boardGames.length),
      duration: _spinDuration,
      curve: Curves.easeInOutCubic,
    );
  }

  void _select() {
    if (mounted && widget.boardGames.isNotEmpty) {
      widget.onGameSelected(
        widget.boardGames[_controller.selectedItem % widget.boardGames.length],
      );
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: SizedBox(
          height: Dimensions.gameSpinnerHeight,
          child: Row(
            children: [
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollStartNotification) {
                      _debounce?.cancel();
                    }
                    if (notification is ScrollEndNotification) {
                      _debounce?.cancel();
                      _debounce = Timer(_debounceDuration, _select);
                    }

                    return true;
                  },
                  child: ListWheelScrollView.useDelegate(
                    controller: _controller,
                    physics: const FixedExtentScrollPhysics(),
                    itemExtent: _itemHeight,
                    squeeze: _itemSqueeze,
                    perspective: 0.0035,
                    childDelegate: ListWheelChildLoopingListDelegate(
                      children: [for (final boardGame in widget.boardGames) _item(boardGame)],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Dimensions.standardSpacing),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => spin(),
                  child: const Padding(
                    padding: EdgeInsets.all(Dimensions.standardSpacing),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppIcon(AppIcons.spin),
                        Text(AppText.playsPageGameSpinnerSpinButtonText),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _item(BoardGameDetails boardGame) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Dimensions.gameSpinnerMaxWidth),
          child: Stack(
            children: [
              if (boardGame.imageUrl.isNotNullOrBlank)
                Positioned.fill(
                  child: _GameSpinnerItem(
                    boardGameId: boardGame.id,
                    boardGameImageUrl: boardGame.imageUrl!,
                  ),
                )
              else
                Container(decoration: AppStyles.tileGradientBoxDecoration),
              Center(
                child: BoardGameName(name: boardGame.name, fontSize: Dimensions.mediumFontSize),
              ),
            ],
          ),
        ),
      );
}

class _GameSpinnerItem extends StatelessWidget {
  const _GameSpinnerItem({
    required this.boardGameId,
    required this.boardGameImageUrl,
  });

  final String boardGameId;
  final String boardGameImageUrl;

  @override
  Widget build(BuildContext context) => Hero(
        tag: '${AnimationTags.gameSpinnerBoardGameHeroTag}$boardGameId',
        child: LayoutBuilder(
          builder: (_, BoxConstraints boxConstraints) {
            return boardGameImageUrl.toImageType().when(
                  web: () => _GameSpinnerItemWebImage(
                    boardGameImageUrl: boardGameImageUrl,
                    boxConstraints: boxConstraints,
                  ),
                  file: () => ClipRRect(
                    borderRadius: AppTheme.defaultBorderRadius,
                    child: Image.file(
                      File(boardGameImageUrl),
                      fit: BoxFit.cover,
                      cacheHeight: boxConstraints.maxWidth.toInt(),
                      frameBuilder: (_, Widget child, int? frame, bool wasSynchronouslyLoaded) {
                        if (wasSynchronouslyLoaded) {
                          return child;
                        }

                        return ImageFadeInAnimation(frame: frame, child: child);
                      },
                    ),
                  ),
                  undefined: () => const SizedBox.shrink(),
                );
          },
        ),
      );
}

class _GameSpinnerItemWebImage extends StatelessWidget {
  const _GameSpinnerItemWebImage({
    required this.boardGameImageUrl,
    required this.boxConstraints,
    this.errorWidget,
  });

  final BoxConstraints boxConstraints;
  final String boardGameImageUrl;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      maxHeightDiskCache: boxConstraints.maxWidth.toInt(),
      imageUrl: boardGameImageUrl,
      imageBuilder: (context, imageProvider) => Container(
        decoration: BoxDecoration(
          borderRadius: AppTheme.defaultBorderRadius,
          image: DecorationImage(image: imageProvider, fit: BoxFit.cover),
        ),
      ),
      fit: BoxFit.fitWidth,
      placeholder: (context, url) => Container(
        decoration: AppStyles.tileGradientBoxDecoration,
      ),
      errorWidget: (context, url, dynamic error) {
        if (errorWidget != null) {
          return errorWidget!;
        }

        // MK Re-trying to show web image on error because there seems to be an issue in Flutter SDK,
        //    where _minScrollExtent in scroll_position.dart file is null when being accessed.
        //    The problem appears to be happening only on the first "draw" of the screen with ListWheelScrollView
        //    but with second attempt it works fine.
        //
        //    Github issues:
        //    - https://github.com/flutter/flutter/issues/60578
        //    - https://github.com/flutter/flutter/issues/61228 <-- an idea from hyungtaecf comment that seems to fix it
        return _GameSpinnerItemWebImage(
          boardGameImageUrl: boardGameImageUrl,
          boxConstraints: boxConstraints,
          errorWidget: Container(
            decoration: AppStyles.tileGradientBoxDecoration,
          ),
        );
      },
    );
  }
}
