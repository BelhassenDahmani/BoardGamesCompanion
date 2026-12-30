// ignore_for_file: library_private_types_in_public_api

import 'package:hive/hive.dart';
import 'package:mobx/mobx.dart';

import '../common/app_language.dart';
import '../common/enums/order_by.dart';
import '../common/enums/sort_by_option.dart';
import '../common/hive_boxes.dart';

part 'sort_by.g.dart';

@HiveType(typeId: HiveBoxes.sortByTypeId)
class SortBy = _SortBy with _$SortBy;

abstract class _SortBy with Store {
  _SortBy({required this.sortByOption});

  @HiveField(0)
  @observable
  SortByOption sortByOption;

  String get name {
    switch (sortByOption) {
      case SortByOption.Name:
        return tr('Name', 'Nom');
      case SortByOption.YearPublished:
        return tr('Year published', 'Année de sortie');
      case SortByOption.LastUpdated:
        return tr('Last updated', 'Dernière mise à jour');
      case SortByOption.Rank:
        return tr('Rank', 'Rang');
      case SortByOption.NumberOfPlayers:
        return tr('Number of players', 'Nombre de joueurs');
      case SortByOption.Playtime:
        return tr('Playtime', 'Durée');
      case SortByOption.Rating:
        return tr('Rating', 'Note');
      case SortByOption.MostRecentlyPlayed:
        return tr('Most recently played', 'Joués récemment');
    }
  }

  @HiveField(1)
  @observable
  OrderBy orderBy = OrderBy.Ascending;

  @HiveField(2)
  @observable
  bool selected = false;
}
