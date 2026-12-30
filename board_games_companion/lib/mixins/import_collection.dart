import 'package:flutter/material.dart';

import '../common/app_text.dart';
import '../common/app_theme.dart';
import '../common/dimensions.dart';
import '../injectable.dart';
import '../models/collection_import_result.dart';
import '../models/hive/user.dart';
import '../pages/community/community_page.dart';
import '../pages/community/community_widgets.dart';
import '../services/bgg_token_service.dart';
import '../stores/board_games_store.dart';
import '../stores/community_store.dart';
import '../stores/user_store.dart';

mixin ImportCollection {
  Future<CollectionImportResult> importCollections(BuildContext context, String username) async {
    final messenger = ScaffoldMessenger.of(context);
    FocusManager.instance.primaryFocus?.unfocus();
    if (username.trim().isEmpty) {
      _show(messenger, AppText.importNoUsername);
      return CollectionImportResult();
    }

    if (!getIt<BggTokenService>().hasToken) {
      await showMissingBggKey(
        context,
        hasCommunity: getIt<CommunityStore>().communities.isNotEmpty,
      );
      return CollectionImportResult();
    }

    final userStore = getIt<UserStore>();
    final boardGamesStore = getIt<BoardGamesStore>();
    final importResult = await boardGamesStore.importCollections(username.trim());
    if (importResult.isSuccess) {
      await userStore.addOrUpdateUser(User(name: username.trim()));
      _show(messenger, AppText.importCollectionsSucceeded);
    } else if (context.mounted) {
      final reason =
          importResult.errors?.map((error) => error.description).nonNulls.firstOrNull;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppText.importFailedTitle, style: AppTheme.titleTextStyle),
          content: Text(reason ?? AppText.importCollectionsFailureMessage),
          actions: [
            CommunityTextButton(title: AppText.ok, onPressed: () => Navigator.pop(context)),
          ],
        ),
      );
    }

    return importResult;
  }
}

/// Says why BGG doesn't work, and where the key comes from.
Future<void> showMissingBggKey(BuildContext context, {required bool hasCommunity}) async {
  final isGoing = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppText.importNeedsKeyTitle, style: AppTheme.titleTextStyle),
      content: SingleChildScrollView(
        child: Text(
          hasCommunity ? AppText.importNeedsKeyNotShared : AppText.importNeedsKeyNoAccount,
        ),
      ),
      actions: [
        CommunityTextButton(title: AppText.setupLater, onPressed: () => Navigator.pop(context)),
        CommunityTextButton(
          title: AppText.importGoToCommunity,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  if ((isGoing ?? false) && context.mounted) {
    await Navigator.pushNamed(context, CommunityPage.pageRoute);
  }
}

void _show(ScaffoldMessengerState messenger, String message) => messenger.showSnackBar(
      SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(message),
      ),
    );
