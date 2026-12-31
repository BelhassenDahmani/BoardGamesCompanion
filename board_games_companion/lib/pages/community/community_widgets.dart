import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:image_picker/image_picker.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../services/community_client.dart';
import '../../stores/community_pictures_store.dart';
import '../../stores/player_photos_store.dart';
import '../../utilities/picture_shrinker.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/player/player_image.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/search_selection_page.dart';

/// Runs one server call at a time and tells the user when it fails.
mixin CommunityActions<T extends StatefulWidget> on State<T> {
  bool isBusy = false;

  Future<bool> run(Future<void> Function() action, {String? successMessage}) async {
    if (isBusy) {
      return false;
    }

    final messenger = ScaffoldMessenger.of(context);
    void show(String message) => messenger.showSnackBar(SnackBar(
          margin: Dimensions.snackbarMargin,
          behavior: SnackBarBehavior.floating,
          content: Text(message),
        ));
    setState(() => isBusy = true);
    try {
      await action();
      if (successMessage != null) {
        show(successMessage);
      }
      return true;
    } on CommunityException catch (e) {
      show(e.message);
      return false;
    } finally {
      if (mounted) {
        setState(() => isBusy = false);
      }
    }
  }

  Future<bool> confirm(String title, String content) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            CommunityTextButton(
              title: AppText.cancel,
              onPressed: () => Navigator.pop(context, false),
            ),
            CommunityTextButton(
              title: AppText.tableYes,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ) ??
      false;

  /// Returns null when cancelled.
  Future<String?> askForText(
    String title,
    String label, {
    String initialText = '',
    String? notice,
    bool isPassword = false,
  }) async {
    final controller = TextEditingController(text: initialText);
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CommunityTextField(controller: controller, label: label, isPassword: isPassword),
            if (notice != null) Text(notice, style: AppTheme.theme.textTheme.titleMedium),
          ],
        ),
        actions: [
          CommunityTextButton(title: AppText.cancel, onPressed: () => Navigator.pop(context)),
          CommunityTextButton(
            title: AppText.ok,
            onPressed: () => Navigator.pop(context, controller.text.trim()),
          ),
        ],
      ),
    );
    return (text?.isEmpty ?? true) ? null : text;
  }
}

class CommunityTextButton extends StatelessWidget {
  const CommunityTextButton({
    required this.title,
    required this.onPressed,
    this.color = AppColors.accentColor,
    super.key,
  });

  final String title;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        child: Text(title, style: TextStyle(color: color)),
      );
}

class CommunityTextField extends StatelessWidget {
  const CommunityTextField({
    required this.controller,
    required this.label,
    this.isPassword = false,
    this.keyboardType,
    this.maxLines = 1,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final bool isPassword;
  final TextInputType? keyboardType;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
        child: TextField(
          controller: controller,
          obscureText: isPassword,
          autocorrect: false,
          enableSuggestions: !isPassword,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: AppTheme.theme.textTheme.bodyLarge,
          decoration: InputDecoration(labelText: label),
        ),
      );
}

/// A filter that is either on or off.
class CommunityToggle extends StatelessWidget implements FilterChoice {
  const CommunityToggle({
    required this.label,
    required this.isActive,
    required this.onChanged,
    super.key,
  });

  final String label;
  @override
  final bool isActive;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!isActive),
        child: StatsFilterChip(
          label: label,
          isActive: isActive,
          icon: isActive ? AppIcons.checked : AppIcons.unchecked,
        ),
      );
}

class CommunityFilters extends StatelessWidget {
  const CommunityFilters({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
        child: Wrap(
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: children,
        ),
      );
}

/// A search box with the filters behind one button. The active ones stay in sight.
class SearchFilters extends StatefulWidget {
  const SearchFilters({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.filters,
    this.icon = AppIcons.search,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final CommunityFilters filters;
  final IconData icon;

  @override
  State<SearchFilters> createState() => _SearchFiltersState();
}

class _SearchFiltersState extends State<SearchFilters> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final activeFilters = [
      for (final filter in widget.filters.children)
        if (filter is FilterChoice && (filter as FilterChoice).isActive) filter,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: BgcSearchField(
                controller: widget.controller,
                hintText: widget.hintText,
                icon: widget.icon,
                onChanged: widget.onChanged,
              ),
            ),
            FiltersButton(
              numberOfFilters: activeFilters.length,
              isOpen: _isOpen,
              onTap: () => setState(() => _isOpen = !_isOpen),
            ),
            const SizedBox(width: Dimensions.standardSpacing),
          ],
        ),
        if (_isOpen)
          widget.filters
        else if (activeFilters.isNotEmpty)
          CommunityFilters(children: activeFilters),
      ],
    );
  }
}

/// Opens and closes the filters, and counts the active ones.
class FiltersButton extends StatelessWidget {
  const FiltersButton({
    required this.numberOfFilters,
    required this.isOpen,
    required this.onTap,
    super.key,
  });

  final int numberOfFilters;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton.filled(
        tooltip: AppText.filtersTitle,
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.primaryColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
            side: BorderSide(
              color: isOpen || numberOfFilters > 0 ? AppColors.accentColorDark : AppColors.lineColor,
            ),
          ),
        ),
        icon: Badge(
          isLabelVisible: numberOfFilters > 0,
          label: Text('$numberOfFilters'),
          backgroundColor: AppColors.accentColor,
          textColor: AppColors.onAccentColor,
          child: AppIcon(
            isOpen ? AppIcons.fold : AppIcons.filters,
            color: AppColors.accentColor,
          ),
        ),
      );
}

/// A picture from the server, or the first letter of the name without one.
class CommunityPicture extends StatelessWidget {
  const CommunityPicture({
    required this.pictureId,
    required this.name,
    required this.size,
    this.isRound = true,
    super.key,
  });

  final String? pictureId;
  final String name;
  final double size;
  final bool isRound;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final bytes = communityPictures[pictureId];
          return Container(
            width: size,
            height: size,
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accentColor,
              shape: isRound ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isRound ? null : AppTheme.defaultBorderRadius,
            ),
            child: bytes == null
                ? Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: TextStyle(
                      color: AppColors.onAccentColor,
                      fontSize: size * 0.45,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Image.memory(
                    bytes,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
          );
        },
      );
}

class CommunityUserAvatar extends StatelessWidget {
  const CommunityUserAvatar({required this.user, this.size = 40, super.key});

  final CommunityUser user;
  final double size;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final localPhoto =
              communityPictures[user.pictureId] == null ? localPhotoOf(user.id) : null;
          final sharedPhoto = communityPictures[user.pictureId] == null && localPhoto == null
              ? sharedPhotoOf(userId: user.id, name: user.name)
              : null;
          if (sharedPhoto != null) {
            return ClipOval(
              child: Image.memory(
                sharedPhoto,
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
            );
          }

          return localPhoto == null
              ? CommunityPicture(pictureId: user.pictureId, name: user.name, size: size)
              : ClipOval(
                  child: SizedBox.square(
                    dimension: size,
                    child: PlayerImage(
                      imageUri: localPhoto,
                      avatarImageSize: Size.square(size),
                    ),
                  ),
                );
        },
      );
}

/// Whether there is more to show than a letter.
bool hasPhoto(CommunityUser user) =>
    communityPictures[user.pictureId] != null ||
    localPhotoOf(user.id) != null ||
    sharedPhotoOf(userId: user.id, name: user.name) != null;

/// Tells why there are no photos, as long as the server isn't ready for them.
class PhotosNotice extends StatelessWidget {
  const PhotosNotice({super.key});

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) => myPhotoStatus.value == PhotoStatus.serverOutdated
            ? Padding(
                padding: const EdgeInsets.all(Dimensions.standardSpacing),
                child: Text(
                  AppText.photoStatusServer,
                  style: AppTheme.theme.textTheme.bodyMedium?.copyWith(color: AppColors.redColor),
                ),
              )
            : const SizedBox.shrink(),
      );
}

/// Lets the user pick a picture from the phone and makes it small enough for the server.
/// Returns null when they go back.
Future<String?> pickCommunityPicture(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: _maxPixels,
    maxHeight: _maxPixels,
  );
  if (file == null) {
    return null;
  }

  final picture = await shrinkPicture(await file.readAsBytes());
  if (picture == null) {
    messenger.showSnackBar(SnackBar(content: Text(AppText.communityBadPicture)));
  }

  return picture;
}

const double _maxPixels = 1024;

/// Tells the lists below a header that stays in sight to leave room for it.
class BelowHeader extends InheritedWidget {
  const BelowHeader({required super.child, super.key});

  static SliverOverlapAbsorberHandle? handleOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BelowHeader>() == null
          ? null
          : NestedScrollView.sliverOverlapAbsorberHandleFor(context);

  @override
  bool updateShouldNotify(BelowHeader oldWidget) => false;
}

/// A list that can be pulled down to load it again.
class CommunityScrollView extends StatelessWidget {
  const CommunityScrollView({
    required this.children,
    required this.isBusy,
    required this.onRefresh,
    this.sliver,
    super.key,
  });

  final List<Widget> children;
  final bool isBusy;
  final Future<void> Function() onRefresh;

  /// The title and the tabs, the part of the header that stays.
  static const double _headerHeight = kToolbarHeight + kTextTabBarHeight;

  /// Comes after the [children], for long lists and grids.
  final Widget? sliver;

  @override
  Widget build(BuildContext context) => _refreshable(BelowHeader.handleOf(context));

  Widget _refreshable(SliverOverlapAbsorberHandle? header) => RefreshIndicator(
        onRefresh: onRefresh,
        edgeOffset: header == null ? 0 : _headerHeight,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (header != null) SliverOverlapInjector(handle: header),
            if (isBusy) const SliverToBoxAdapter(child: LinearProgressIndicator()),
            SliverList.builder(
              itemCount: children.length,
              itemBuilder: (_, index) => children[index],
            ),
            if (sliver != null) sliver!,
          ],
        ),
      );
}

/// Lets the user pick a game of the community. Returns null when they go back.
Future<CommunityGame?> pickCommunityGame(BuildContext context, List<CommunityGame> games) =>
    Navigator.push<CommunityGame>(
      context,
      MaterialPageRoute<CommunityGame>(
        settings: const RouteSettings(name: SearchSelectionPage.gamesPageRoute),
        builder: (_) => SearchSelectionPage<CommunityGame>(
          title: AppText.tablePickGame,
          searchHint: AppText.playerGamesSearchHint,
          items: games.where((game) => !game.isExpansion).toList(),
          nameOf: (game) => game.name,
          detailsOf: (game) => game.owners.map((owner) => owner.name).join(', '),
          gameOf: (game) => (id: game.id, imageUrl: game.imageUrl),
        ),
      ),
    );
