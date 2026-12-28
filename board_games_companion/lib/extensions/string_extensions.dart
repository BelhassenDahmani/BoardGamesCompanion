import 'package:basics/basics.dart';

import '../common/constants.dart';
import '../models/image_type.dart';

extension StringExtensions on String? {
  int safeCompareTo(String? stringToCompare) {
    if (this == null && stringToCompare == null) {
      return Constants.leaveAsIs;
    }

    if (this != null && stringToCompare == null) {
      return Constants.moveAbove;
    }

    if (this == null && stringToCompare != null) {
      return Constants.moveBelow;
    }

    return this!.compareTo(stringToCompare!);
  }

  String toCapitalized() {
    if (this == null) {
      return '';
    }

    return this!.isNotEmpty ? '${this![0].toUpperCase()}${this!.substring(1).toLowerCase()}' : '';
  }

  /// Check if [Uri] can be parsed and if it can if it has the scheme (i.e. http or https) defined.
  /// If it doesn't it's not a web url.
  bool isWebUrl() {
    if (this == null) {
      return false;
    }

    final uri = Uri.tryParse(this!);
    return uri != null && uri.hasScheme && uri.host.isNotEmpty;
  }

  ImageType toImageType() {
    if (isNullOrBlank) {
      return const ImageType.undefined();
    }

    if (isWebUrl()) {
      return const ImageType.web();
    }

    return const ImageType.file();
  }
}

const Map<String, String> _lettersWithoutAccents = {
  'à': 'a',
  'á': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'å': 'a',
  'ç': 'c',
  'è': 'e',
  'é': 'e',
  'ê': 'e',
  'ë': 'e',
  'ì': 'i',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ñ': 'n',
  'ò': 'o',
  'ó': 'o',
  'ô': 'o',
  'ö': 'o',
  'õ': 'o',
  'ù': 'u',
  'ú': 'u',
  'û': 'u',
  'ü': 'u',
  'œ': 'oe',
  'æ': 'ae',
  '’': "'",
};

/// Whether [text] contains every word of the [query], in any order, with or without accents.
bool matchesSearchQuery(String? text, String query) {
  final searchedText = normalizeName(text ?? '');
  return normalizeName(query)
      .split(' ')
      .where((word) => word.isNotEmpty)
      .every((word) => searchedText.contains(word));
}

/// For comparing names, without accents and capital letters.
String normalizeName(String text) => text
    .trim()
    .toLowerCase()
    .split('')
    .map((letter) => _lettersWithoutAccents[letter] ?? letter)
    .join();
