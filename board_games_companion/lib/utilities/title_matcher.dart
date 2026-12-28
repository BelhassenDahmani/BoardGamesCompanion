import '../extensions/string_extensions.dart';

final RegExp _quotes = RegExp("['’`]");
final RegExp _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final RegExp _article = RegExp(r'^(the|a|an) ');
final RegExp _subtitle = RegExp(r'\s*[:(–].*$|\s+-\s.*$');

/// The words of a title, without anything that is often written in another way.
String simplifyTitle(String title) => normalizeName(title)
    .replaceAll(_quotes, '')
    .replaceAll('&', ' and ')
    .replaceAll(_separators, ' ')
    .trim()
    .replaceFirst(_article, '');

/// Null when there is no subtitle.
String? titleWithoutSubtitle(String title) {
  final shortTitle = title.replaceFirst(_subtitle, '').trim();
  return shortTitle.isEmpty || shortTitle == title.trim() ? null : shortTitle;
}

/// Whether one title goes on where the other one ends, like Brass and Brass: Birmingham.
bool isSameOrLongerTitle(String title, String otherTitle) {
  final words = simplifyTitle(title);
  final otherWords = simplifyTitle(otherTitle);
  return words.isNotEmpty &&
      otherWords.isNotEmpty &&
      ('$words '.startsWith('$otherWords ') || '$otherWords '.startsWith('$words '));
}
