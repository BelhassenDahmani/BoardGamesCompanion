// ignore_for_file: library_private_types_in_public_api

import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../../models/hive/player.dart';
import '../../models/hive/playthrough.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';

part 'playthrough_players_selection_view_model.g.dart';

@injectable
class PlaythroughPlayersSelectionViewModel = _PlaythroughPlayersSelectionViewModel
    with _$PlaythroughPlayersSelectionViewModel;

abstract class _PlaythroughPlayersSelectionViewModel with Store {
  _PlaythroughPlayersSelectionViewModel(this._playersStore, this._playthroughsStore);

  final PlayersStore _playersStore;
  final PlaythroughsStore _playthroughsStore;

  List<Playthrough> get playthroughs => _playthroughsStore.finishedPlaythroughs;

  @computed
  ObservableList<Player> get players =>
      [..._playersStore.activePlayers].sortAlphabetically().asObservable();

  @computed
  Map<String, Player> get playersMap => {for (final player in players) player.id: player};

  @computed
  bool get hasSelectedPlayers => selectedPlayersMap.isNotEmpty;

  @observable
  ObservableMap<String, Player> selectedPlayersMap = <String, Player>{}.asObservable();

  @observable
  ObservableFuture<void>? futureLoadPlayers;

  @action
  void loadPlayers() => futureLoadPlayers = ObservableFuture<void>(_loadPlayers());

  @action
  void togglePlayerSelection(Player player) {
    if (selectedPlayersMap.containsKey(player.id)) {
      selectedPlayersMap.remove(player.id);
      return;
    }

    selectedPlayersMap[player.id] = player;
  }

  Future<void> _loadPlayers() async => _playersStore.loadPlayers();
}
