import '../../common/app_text.dart';

/// What a community sees of the plays of the user.
enum PlaysSharing {
  all(AppText.sharingAll, AppText.sharingAllHint),
  withMembers(AppText.sharingMembers, AppText.sharingMembersHint),
  nothing(AppText.sharingNothing, AppText.sharingNothingHint);

  const PlaysSharing(this.title, this.hint);

  final String title;
  final String hint;
}
