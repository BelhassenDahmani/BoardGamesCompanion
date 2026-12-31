import 'package:flutter/foundation.dart';

import '../common/app_language.dart';

/// A change that the users should know about.
@immutable
class PatchNote {
  const PatchNote({required this.title, required this.text});

  final String title;
  final String text;
}

/// What is new in a version. See assets/patch_notes.json, where the newest one goes first.
@immutable
class PatchNotes {
  const PatchNotes({required this.version, required this.notes});

  factory PatchNotes.fromJson(Map<String, dynamic> json) => PatchNotes(
        version: json['version'] as String,
        notes: {
          for (final language in AppLanguage.values)
            language: [
              for (final note in json[language.name] as List<dynamic>? ?? const [])
                PatchNote(
                  title: (note as Map<String, dynamic>)['title'] as String,
                  text: note['text'] as String,
                ),
            ],
        },
      );

  final String version;
  final Map<AppLanguage, List<PatchNote>> notes;

  /// In the language of the user.
  List<PatchNote> get current => notes[appLanguage] ?? const [];
}

/// A version that can be downloaded.
@immutable
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.build,
    required this.url,
    required this.size,
    required this.sha256,
    required this.patchNotes,
  });

  factory AppUpdate.fromJson(Map<String, dynamic> json) => AppUpdate(
        version: json['version'] as String,
        build: json['build'] as int,
        url: Uri.parse(json['url'] as String),
        size: json['size'] as int,
        sha256: json['sha256'] as String,
        patchNotes: PatchNotes.fromJson(json['patchNotes'] as Map<String, dynamic>),
      );

  final String version;

  /// Always goes up, unlike the name of the version.
  final int build;
  final Uri url;
  final int size;
  final String sha256;
  final PatchNotes patchNotes;
}
