// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plays_view_model.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$PlaysViewModel on _PlaysViewModel, Store {
  Computed<Map<String, Score>>? _$_scoresComputed;

  @override
  Map<String, Score> get _scores =>
      (_$_scoresComputed ??= Computed<Map<String, Score>>(() => super._scores,
              name: '_PlaysViewModel._scores'))
          .value;
  Computed<List<Playthrough>>? _$finishedPlaythroughsComputed;

  @override
  List<Playthrough> get finishedPlaythroughs =>
      (_$finishedPlaythroughsComputed ??= Computed<List<Playthrough>>(
              () => super.finishedPlaythroughs,
              name: '_PlaysViewModel.finishedPlaythroughs'))
          .value;
  Computed<List<HistoricalPlaythrough>>? _$historicalPlaythroughsComputed;

  @override
  List<HistoricalPlaythrough> get historicalPlaythroughs =>
      (_$historicalPlaythroughsComputed ??=
              Computed<List<HistoricalPlaythrough>>(
                  () => super.historicalPlaythroughs,
                  name: '_PlaysViewModel.historicalPlaythroughs'))
          .value;
  Computed<bool>? _$hasAnyFinishedPlaythroughsComputed;

  @override
  bool get hasAnyFinishedPlaythroughs =>
      (_$hasAnyFinishedPlaythroughsComputed ??= Computed<bool>(
              () => super.hasAnyFinishedPlaythroughs,
              name: '_PlaysViewModel.hasAnyFinishedPlaythroughs'))
          .value;

  late final _$futureLoadDataAtom =
      Atom(name: '_PlaysViewModel.futureLoadData', context: context);

  @override
  ObservableFuture<void>? get futureLoadData {
    _$futureLoadDataAtom.reportRead();
    return super.futureLoadData;
  }

  @override
  set futureLoadData(ObservableFuture<void>? value) {
    _$futureLoadDataAtom.reportWrite(value, super.futureLoadData, () {
      super.futureLoadData = value;
    });
  }

  late final _$selectedTabAtom =
      Atom(name: '_PlaysViewModel.selectedTab', context: context);

  @override
  PlaysTab get selectedTab {
    _$selectedTabAtom.reportRead();
    return super.selectedTab;
  }

  @override
  set visualState(PlaysTab value) {
    _$selectedTabAtom.reportWrite(value, super.selectedTab, () {
      super.selectedTab = value;
    });
  }

  late final _$playsStatsVisualStateAtom =
      Atom(name: '_PlaysViewModel.playsStatsVisualState', context: context);

  @override
  PlaysStatsVisualState get playsStatsVisualState {
    _$playsStatsVisualStateAtom.reportRead();
    return super.playsStatsVisualState;
  }

  @override
  set playsStatsVisualState(PlaysStatsVisualState value) {
    _$playsStatsVisualStateAtom.reportWrite(value, super.playsStatsVisualState,
        () {
      super.playsStatsVisualState = value;
    });
  }

  late final _$updatePlaysPresetTimePeriodAsyncAction = AsyncAction(
      '_PlaysViewModel.updatePlaysPresetTimePeriod',
      context: context);

  @override
  Future<void> updatePlaysPresetTimePeriod(
      PlayStatsPresetTimePeriod? presetTimePeriod) {
    return _$updatePlaysPresetTimePeriodAsyncAction
        .run(() => super.updatePlaysPresetTimePeriod(presetTimePeriod));
  }

  late final _$updatePlaysCustomTimePeriodAsyncAction = AsyncAction(
      '_PlaysViewModel.updatePlaysCustomTimePeriod',
      context: context);

  @override
  Future<void> updatePlaysCustomTimePeriod(
      DateTimeRange<DateTime> dateTimeRange) {
    return _$updatePlaysCustomTimePeriodAsyncAction
        .run(() => super.updatePlaysCustomTimePeriod(dateTimeRange));
  }

  late final _$_PlaysViewModelActionController =
      ActionController(name: '_PlaysViewModel', context: context);

  @override
  void loadData() {
    final _$actionInfo = _$_PlaysViewModelActionController.startAction(
        name: '_PlaysViewModel.loadData');
    try {
      return super.loadData();
    } finally {
      _$_PlaysViewModelActionController.endAction(_$actionInfo);
    }
  }

  @override
  void setSelectTab(PlaysTab selectedTab) {
    final _$actionInfo = _$_PlaysViewModelActionController.startAction(
        name: '_PlaysViewModel.setSelectTab');
    try {
      return super.setSelectTab(selectedTab);
    } finally {
      _$_PlaysViewModelActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
futureLoadData: ${futureLoadData},
selectedTab: ${selectedTab},
playsStatsVisualState: ${playsStatsVisualState},
finishedPlaythroughs: ${finishedPlaythroughs},
historicalPlaythroughs: ${historicalPlaythroughs},
hasAnyFinishedPlaythroughs: ${hasAnyFinishedPlaythroughs}
    ''';
  }
}
