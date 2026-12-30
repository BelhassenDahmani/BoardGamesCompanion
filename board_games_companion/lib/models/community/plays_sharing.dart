import '../../common/app_text.dart';

/// What a community sees of the plays of the user.
enum PlaysSharing {
  all,
  withMembers,
  nothing;

  String get title => switch (this) {
        PlaysSharing.all => AppText.sharingAll,
        PlaysSharing.withMembers => AppText.sharingMembers,
        PlaysSharing.nothing => AppText.sharingNothing,
      };

  String get hint => switch (this) {
        PlaysSharing.all => AppText.sharingAllHint,
        PlaysSharing.withMembers => AppText.sharingMembersHint,
        PlaysSharing.nothing => AppText.sharingNothingHint,
      };
}
