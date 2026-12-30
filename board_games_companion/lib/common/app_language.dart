import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mobx/mobx.dart';

enum AppLanguage {
  english('EN', 'English', Locale('en', 'GB')),
  french('FR', 'Français', Locale('fr'));

  const AppLanguage(this.code, this.title, this.locale);

  final String code;
  final String title;

  /// Both start the week on a Monday.
  final Locale locale;
}

final Observable<AppLanguage> _language = Observable(AppLanguage.english);

AppLanguage get appLanguage => _language.value;

/// The text in the language of the app. Observers follow when it changes.
String tr(String english, String french) =>
    appLanguage == AppLanguage.french ? french : english;

/// Needed once, before the first date is written.
Future<void> initializeDates() => initializeDateFormatting();

void changeLanguage(AppLanguage language) {
  Intl.defaultLocale = language == AppLanguage.french ? 'fr' : null;
  runInAction(() => _language.value = language);
}

/// Calls [onChanged] after every change.
void listenToLanguage(void Function(AppLanguage language) onChanged) =>
    _language.observe((change) => onChanged(change.newValue!));
