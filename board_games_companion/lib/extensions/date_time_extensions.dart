import 'package:board_games_companion/extensions/string_extensions.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../common/app_text.dart';
import '../common/constants.dart';

final DateFormat historicalPlaythroughDateFormat = DateFormat('d MMMM y');

extension DateTimeExtensions on DateTime? {
  String toShortMonth([String? fallbackValue]) {
    if (this == null) {
      return fallbackValue ?? '';
    }

    return DateFormat(Constants.shortMonthDateFormat).format(this!);
  }

  String toShortWeek([String? fallbackValue]) {
    if (this == null) {
      return fallbackValue ?? '';
    }

    return DateFormat(Constants.shortWeekDayDateFormat).format(this!);
  }

  String toDaysAgo() {
    if (this == null) {
      return sprintf(AppText.daysAgoFormat, ['-']);
    }

    if (isToday) {
      return AppText.today;
    }
    if (isYesterday) {
      return AppText.yesteday;
    }
    if (isDayBeforeYesterday) {
      return AppText.dayBeforeYesteday;
    }

    return sprintf(AppText.daysAgoFormat, [daysAgo]);
  }

  String toHistoricalPlaythroughHeaderFormat() {
    if (this == null) {
      return '';
    }

    if (isToday) {
      return AppText.today.toCapitalized();
    }

    if (isYesterday) {
      return AppText.yesteday.toCapitalized();
    }

    if (isDayBeforeYesterday) {
      return AppText.dayBeforeYesteday.toCapitalized();
    }

    return historicalPlaythroughDateFormat.format(this!);
  }

  /// Counts calendar days, so last night is already yesterday.
  int get daysAgo {
    final now = DateTime.now();
    final date = this!.toLocal();
    // In UTC every day has 24 hours
    return DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(date.year, date.month, date.day))
        .inDays;
  }

  bool get isToday => daysAgo == 0;

  bool get isYesterday => daysAgo == 1;

  bool get isDayBeforeYesterday => daysAgo == 2;

  int safeCompareTo(DateTime? dateTimeToCompare) {
    if (this == null && dateTimeToCompare == null) {
      return Constants.leaveAsIs;
    }

    if (this != null && dateTimeToCompare == null) {
      return Constants.moveAbove;
    }

    if (this == null && dateTimeToCompare != null) {
      return Constants.moveBelow;
    }

    return this!.compareTo(dateTimeToCompare!);
  }
}
