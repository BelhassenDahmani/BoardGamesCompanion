import 'package:flutter/material.dart';

// ignore: avoid_classes_with_only_static_members
class AppColors {
  static const Color defaultTextColor = Color(0xFFE9E4DA);
  static const Color secondaryTextColor = Color(0xFFA59D92);
  static const Color whiteColor = Colors.white;
  static const Color blackColor = Colors.black;
  static const Color blueColor = Color(0xFF7FA7D9);
  static const Color redColor = Color(0xFFD0533F);
  static const Color greenColor = Color(0xFF6CC08A);
  static const Color pinkColor = Colors.pink;
  static const Color purpleColor = Colors.purple;
  static const Color greyColor = Colors.grey;
  static Color darkGreyColor = Colors.grey.shade800;

  /// Sits above the page gradient's lightest stop, so a surface in this colour stays visible
  /// wherever it lands on the gradient - [primaryColorLight] is itself the gradient's start.
  static const Color primaryColorExtraLight = Color(0xFF332D38);
  static const Color primaryColorLight = Color(0xFF221E26);
  static const Color primaryColor = Color(0xFF1A171D);
  static const Color pageBackgroundColor = Color(0xFF0F0D11);

  /// Borders of the panels and separators between the sections
  static const Color lineColor = Color(0xFF332D38);

  /// Separators between the rows of a panel
  static const Color rowLineColor = Color(0xFF26222A);

  static const Color accentColor = Color(0xFFD8B25E);
  static const Color accentColorLight = Color(0xFFF0D58C);
  static const Color accentColorDark = Color(0xFF7A5A24);

  /// Brushed metal, for what isn't taken or chosen.
  static const Color metalColorLight = Color(0xFF8C919A);
  static const Color metalColor = Color(0xFF5C6068);
  static const Color metalColorDark = Color(0xFF2C2E33);

  /// Table tops and taken seats.
  static const Color tableColorLight = Color(0xFF26282C);
  static const Color tableColor = Color(0xFF1B1D20);

  /// Text and icons placed on top of the accent, green, blue and red colors
  static const Color onAccentColor = Color(0xFF1A1408);

  /// Background of the labels that cover images
  static const Color imageLabelBackgroundColor = Color(0xD91A171D);

  static const Color secondaryColor = primaryColor;
  static const Color secondaryLightColor = primaryColorLight;

  static const Color shadowColor = blackColor;

  static const Color invertedTextColor = onAccentColor;

  static const Color dialogBackgroundColor = Color(0x80000000);

  static const Color bottomTabBackgroundColor = primaryColor;
  static const Color selectedTabIconColor = accentColor;
  static const Color deselectedTabIconColor = Color(0x46FFFFFF);

  static const Color enabledIconIconColor = accentColor;
  static const Color disabledIconIconColor = Color(0x46FFFFFF);

  static const Color startDefaultPageBackgroundColorGradient = pageBackgroundColor;
  static const Color endDefaultPageBackgroundColorGradient = pageBackgroundColor;

  static const Color startDefaultPageElementBackgroundColorGradient = secondaryLightColor;
  static const Color endDefaultPageElementBackgroundColorGradient = secondaryColor;

  static const Color activeBottomTabColor = onAccentColor;
  static const Color inactiveBottomTabColor = secondaryTextColor;

  static const Color disabledFloatinActionButtonColor = greyColor;

  static const Color inactiveGameFamilyIcon = greyColor;
  static const Color activeGameFamilyIcon = accentColor;

  static Color playedGamesStatColor = chartColorPallete[0];
  static Color highscoreStatColor = chartColorPallete[1];
  static Color totalWinsStatColor = highscoreStatColor;
  static Color totalLossesStatColor = averageScoreStatColor;
  static Color averagePlayerCountStatColor = chartColorPallete[5];
  static Color averageScoreStatColor = chartColorPallete[3];
  static Color averagePlaytimeStatColor = chartColorPallete[2];
  static Color totalPlaytimeStatColor = chartColorPallete[6];

  static const List<Color> chartColorPallete = <Color>[
    Color(0xFF7FA7D9),
    Color(0xFFD8B25E),
    Color(0xFF6CC08A),
    Color(0xFFD0533F),
    Color(0xFFC88A55),
    Color(0xFFC9CCD1),
    Color(0xFFF0D58C),
    Color(0xFF003f5c),
    Color(0xFF2f4b7c),
    Color(0xFF665191),
    Color(0xFFa05195),
    Color(0xFFd45087),
    Color(0xFFf95d6a),
    Color(0xFFff7c43),
    Color(0xFFffa600),
  ];
}
