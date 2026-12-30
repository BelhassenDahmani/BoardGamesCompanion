import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../common/app_text.dart';
import '../common/app_language.dart';

// ignore: avoid_classes_with_only_static_members
class LauncherHelper {
  static Future<void> launchUri(
    BuildContext context,
    String uri, {
    LaunchMode launchMode = LaunchMode.platformDefault,
  }) async {
    if (context == null || uri.isEmpty) {
      return;
    }
    final navigatorState = Navigator.of(context);
    final Uri? parsedUri = Uri.tryParse(uri);
    if (parsedUri == null) {
      return;
    }

    if (await canLaunchUrl(parsedUri)) {
      await launchUrl(parsedUri, mode: launchMode);
    } else {
      if (!navigatorState.mounted) {
        return;
      }

      ScaffoldMessenger.of(navigatorState.context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(tr("Sorry, we couldn't open $uri", "Impossible d'ouvrir $uri")),
          action: SnackBarAction(
            label: AppText.ok,
            onPressed: () => navigatorState.pop(),
          ),
        ),
      );
    }
  }
}
