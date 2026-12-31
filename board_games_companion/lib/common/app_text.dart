import 'app_language.dart';

/// All texts of the app, in English and in French.
class AppText {
  static String get addBoardGameTooltip => tr('Add a board game', 'Ajouter un jeu');
  static const appTitle = 'TN Dice Companion';
  static const appSlogan = 'Dive, Imagine, Create & Enjoy';

  static String get rateAndReview => tr('Rate & Review', "Noter l'app");

  static String get cancel => tr('Cancel', 'Annuler');
  static String get stop => tr('Stop', 'Arrêter');
  static String get save => tr('Save', 'Enregistrer');
  static String get delete => tr('Delete', 'Supprimer');
  static String get restore => tr('Restore', 'Restaurer');
  static String get remove => tr('Remove', 'Retirer');
  static String get edit => tr('Edit', 'Modifier');
  static String get migrate => tr('Migrate', 'Convertir');
  static const ok = 'OK';
  static String get navigateAway => tr('Navigate away', 'Quitter');

  static String get goBack => tr('Go Back', 'Retour');

  static String get today => tr('today', "aujourd'hui");
  static String get yesteday => tr('yesterday', 'hier');
  static String get dayBeforeYesteday => tr('day before yesterday', 'avant-hier');
  static String get daysAgoFormat => tr('%s days ago', 'il y a %s jours');

  static String get ownedCollectionToggleButtonText => tr('My Games', 'Mes jeux');
  static String get friendsCollectionToggleButtonText => tr('Friends Games', "Jeux d'amis");
  static String get wishlistCollectionToggleButtonText => tr('Wishlist', 'Envies');

  static String get homePageCommunityTabTitle => tr('Community', 'Communauté');
  static String get homeCommunityOption => tr(
        'Use as my home page',
        "Utiliser comme page d'accueil",
      );
  static String get homeCommunityOn => tr(
        'The app now opens with this community.',
        "L'app s'ouvre maintenant sur cette communauté.",
      );
  static String get homeCommunityOff => tr(
        'The app opens with your own games again.',
        "L'app s'ouvre à nouveau sur tes jeux.",
      );
  static String get homeCommunityLeave => tr('Show my own games', 'Afficher mes jeux');
  static String get homeCommunitySuggestion => tr(
        'Games of your community',
        'Jeux de ta communauté',
      );
  static String get homeCommunityShowFormat => tr('Show %s here', 'Afficher %s ici');
  static String get homeCommunityJoin => tr('Go to the communities', 'Voir les communautés');
  static String get homePageCollectionsTabTitle => tr('Games', 'Jeux');
  static const homePageBggTabTitle = 'BGG';
  static String get profilePageTitle => tr('Profile', 'Profil');
  static String get profileEdit => tr(
        'Photo and BoardGameGeek name',
        'Photo et pseudo BoardGameGeek',
      );
  static String get profileRename => tr('Change my name', 'Changer mon nom');
  static String get profileName => tr('Displayed name', 'Nom affiché');
  static String get profileRenameNoticeFormat => tr(
        'Your friends see this name. Your username stays @%s.',
        'Tes amis voient ce nom. Ton identifiant reste @%s.',
      );
  static String get profileBggFormat => tr('%s on BoardGameGeek', '%s sur BoardGameGeek');
  static String get profileWhoAmI => tr('Who are you?', 'Qui es-tu ?');
  static String get profileWhoAmIHint => tr(
        'Tell which player you are to see your statistics here.',
        'Dis quel joueur tu es pour voir tes statistiques ici.',
      );
  static String get profilePickPlayer => tr('Pick one of the players', 'Choisir un des joueurs');
  static String get profileNewPlayer => tr('Create my player', 'Créer mon joueur');
  static String get profileNewPlayerHint => tr(
        'Then come back here to pick it',
        'Puis reviens ici pour le choisir',
      );
  static String get profileSignIn => tr(
        'Sign in or create an account',
        'Se connecter ou créer un compte',
      );
  static String get profileAccount => tr('Friends and account', 'Amis et compte');
  static String get profileReviewHint => tr(
        'Recap, games, rivals, ranking and comparison',
        'Récap, jeux, rivaux, classement et comparaison',
      );
  static String get homePagePlaysTabTitle => tr('Plays', 'Parties');
  static String get homePageGamesPlayersTabTitle => tr('All players', 'Joueurs');
  static String get homePageLogGameDialOptionText => tr('Log game', 'Noter une partie');
  static String get homePageSearchOnlineDialOptionText => tr('Search online', 'Chercher en ligne');
  static String get homePageCollectionScreenshotGenerationTitle => tr(
        'Creating the picture of your games...',
        "Création de l'image de tes jeux...",
      );
  static String get homePageCollectionScreenshotGenerationProgressFormat => tr(
        'Downloading images %s%%...',
        'Téléchargement des images %s%%...',
      );

  static String get onlineSearchGamePublishYearFormat => tr('Published in %i', 'Sorti en %i');
  static String get onlineSearchSortingSectionTitle => tr('Sort', 'Tri');
  static String get onlineSearchResultsSectionTitleFormat => tr('Results (%i)', 'Résultats (%i)');

  static String get aboutPageBasedOn => tr(
        'Inspired by and built on the code of Board Games Companion, created by Mikolaj Kieres and shared under the Apache 2.0 license.',
        'Inspirée de Board Games Companion et bâtie sur son code, créée par Mikolaj Kieres et partagée sous licence Apache 2.0.',
      );
  static String get aboutPageContentAndDataSectionTitle => tr('Game data', 'Données des jeux');
  static String get aboutPageContentAndDataBggXmlApiTitle => tr(
        'The information about the games comes from BoardGameGeek.',
        'Les informations sur les jeux viennent de BoardGameGeek.',
      );

  static String get boardGameDetailsPageGeneralTitle => tr('General', 'Général');
  static String get boardGameDetailsPagetLinksTitle => tr('Links', 'Liens');
  static String get boardGameDetailsPageCreditsTitle => tr('Credits', 'Crédits');
  static String get boardGameDetailsPageCategoriesTitle => tr('Categories', 'Catégories');
  static const boardGameDetailsPageDescriptionTitle = 'Description';
  static String get boardGameDetailsPageCollectionsTitle => tr('My lists', 'Mes listes');

  static String get boardGameDetailsPaboutGameNotRanked => tr('Not ranked', 'Non classé');
  static String get boardGameDetailsPaboutGameNotRated => tr('Not rated', 'Non noté');
  static String get boardGameDetailsPaboutGameRatingFormat => tr('%s ratings', '%s notes');
  static String get boardGameDetailsPaboutGameNoComments => tr('No comments', 'Aucun commentaire');
  static String get boardGameDetailsPaboutGameCommentsFormat => tr(
        '%s comments',
        '%s commentaires',
      );

  static const bggPageTitle = 'BGG';
  static String get bggRankingTab => tr('Ranking', 'Classement');
  static String get bggHotTab => tr('Hot', 'Tendances');
  static String get bggRankingHint => tr(
        'The 100 best games on BoardGameGeek.',
        'Les 100 meilleurs jeux sur BoardGameGeek.',
      );
  static String get bggHotHint => tr(
        'What people look at the most on BoardGameGeek today.',
        "Ce que les gens regardent le plus aujourd'hui sur BoardGameGeek.",
      );
  static String get bggCountFormat => tr(
        'Games: %i (%i in your games, %i played)',
        'Jeux : %i (%i dans tes jeux, %i joués)',
      );
  static String get bggUpdatedFormat => tr('Updated %s', 'Mis à jour %s');
  static String get bggRankingLoading => tr(
        'Loading the 100 best games...',
        'Chargement des 100 meilleurs jeux...',
      );
  static String get bggRankingLoadingHint => tr(
        'This takes about 30 seconds, only once a week. You can use the rest of the app meanwhile.',
        "Cela prend environ 30 secondes, une seule fois par semaine. Tu peux utiliser le reste de l'app en attendant.",
      );
  static String get bggRankingUpdating => tr(
        'Updating the ranking...',
        'Mise à jour du classement...',
      );
  static String get bggRankingFailed => tr(
        'BGG did not answer. Check the internet connection. The access to BGG comes with your community, or from the settings.',
        "BGG n'a pas répondu. Vérifie ta connexion internet. L'accès à BGG vient de ta communauté, ou des réglages.",
      );
  static String get bggRankingIncomplete => tr(
        'The ranking has changed too much to be sure of all 100 games, so it is not shown. Try again later or update the app.',
        "Le classement a trop changé pour être sûr des 100 jeux, il n'est donc pas affiché. Réessaie plus tard ou mets l'app à jour.",
      );
  static String get bggRankingNotUpdated => tr(
        'The ranking could not be updated, this is the last complete one.',
        "Le classement n'a pas pu être mis à jour, voici le dernier complet.",
      );
  static String get bggNoGames => tr(
        'No game matches these filters.',
        'Aucun jeu ne correspond à ces filtres.',
      );
  static String get bggAllGames => tr('All games', 'Tous les jeux');
  static String get bggMine => tr('In my games', 'Dans mes jeux');
  static String get bggNotMine => tr('Not in my games', 'Pas dans mes jeux');
  static String get bggPlayed => tr('Already played', 'Déjà joués');
  static String get bggNeverPlayed => tr('Never played', 'Jamais joué');
  static String get bggSortRank => tr('Rank', 'Rang');
  static String get bggSortNewest => tr('Newest', 'Plus récents');
  static String get bggSortLightest => tr('Simplest', 'Plus simples');
  static String get bggSortHeaviest => tr('Most complex', 'Plus complexes');
  static String get bggRefresh => tr('Update the ranking', 'Mettre à jour le classement');
  static const bggPoweredBy = 'Powered by BoardGameGeek';

  static String get statisticsPageTitle => tr('Statistics', 'Statistiques');
  static String get statisticsAll => tr('All statistics', 'Toutes les statistiques');
  static String get statisticsByGameTab => tr('By game', 'Par jeu');
  static String get statisticsPickPlayer => tr(
        'Pick a player to see their statistics.',
        'Choisis un joueur pour voir ses statistiques.',
      );
  static String get statisticsMe => tr('Me', 'Moi');
  static String get statisticsByGameHint => tr(
        'Tap a game for its own statistics.',
        'Touche un jeu pour voir ses statistiques.',
      );
  static String get statisticsLastPlayedFormat => tr('%s, last %s', '%s, dernière %s');

  static String get startHere => tr('Start here', 'Commence ici');
  static String get startSteps => tr('First steps', 'Premiers pas');
  static String get startHereHint => tr(
        'Follow these steps in order. Tap a step to open it.',
        "Suis ces étapes dans l'ordre. Touche une étape pour l'ouvrir.",
      );
  static String get startHereMenu => tr('Open the menu', 'Ouvrir le menu');








  static String get communitySendCode => tr('Send the invitation', "Envoyer l'invitation");
  static String get communityInvitationFormat => tr(
        'Join "%s" on TN Dice Companion: install the app, open the menu, then Community, create an account and choose "Join with a code". The code: %s',
        "Rejoins « %s » sur TN Dice Companion : installe l'app, ouvre le menu, puis Communauté, crée un compte et choisis « Rejoindre avec un code ». Le code : %s",
      );

  static String get playthroughsStatisticsPageNoStatsTitle => tr(
        "You haven't logged any games yet",
        "Tu n'as encore noté aucune partie",
      );
  static String get playthroughsStatisticsPageNoStatsSubtitle => tr(
        'Start logging games to see overal and personalised statistics.',
        'Note des parties pour voir les statistiques générales et les tiennes.',
      );

  static String get playthroughsStatisticsPageLastWinnerSectionTitle => tr(
        'Last winner',
        'Dernier gagnant',
      );
  static String get playthroughsStatisticsPageTopFiveSectionTitle => tr(
        'Top 5 scores',
        'Top 5 des scores',
      );
  static String get playthroughsStatisticsPageGamesPlayedAndWonChartsSectionPrimaryTitle => tr(
        'Games played',
        'Parties jouées',
      );
  static String get playthroughsStatisticsPageGamesPlayedAndWonChartsSectionSecondaryTitle => tr(
        'Games won',
        'Parties gagnées',
      );
  static String get playthroughsStatisticsPageOverallStatsSectionTitle => tr(
        'Overall stats',
        'Statistiques générales',
      );
  static String get playthroughsStatisticsPageOverallStatsAvgPlaytime => tr(
        'Avg. playtime',
        'Durée moyenne',
      );
  static String get playthroughsStatisticsPageOverallStatsTotalPlaytime => tr(
        'Total playtime',
        'Durée totale',
      );
  static String get playthroughsStatisticsPageOverallStatsBestScore => tr(
        'Best score',
        'Meilleur score',
      );
  static String get playthroughsStatisticsPageOverallStatsTotalWins => tr(
        'Total wins',
        'Victoires',
      );
  static String get playthroughsStatisticsPageOverallStatsTotalLosses => tr(
        'Total losses',
        'Défaites',
      );
  static String get playthroughsStatisticsPageOverallStatsAvgScore => tr(
        'Avg. score',
        'Score moyen',
      );
  static String get playthroughsStatisticsPageOverallStatsAvgPlayerCount => tr(
        'Avg. player count',
        'Joueurs en moyenne',
      );
  static String get playthroughsStatisticsPageOverallStatsAvgPlayedGames => tr(
        'Played games',
        'Parties jouées',
      );
  static String get playthroughsStatisticsPagePlayersStatsSectionTitle => tr(
        'Players stats',
        'Statistiques des joueurs',
      );
  static String get playthroughsStatisticsPagePlayersStatsPersonalBest => tr(
        'Personal best',
        'Record personnel',
      );
  static String get playthroughsStatisticsPagePlayersStatsAvgScore => playthroughsStatisticsPageOverallStatsAvgScore;
  static String get playthroughsStatisticsPagePlayersStatsPlayedGames => playthroughsStatisticsPageOverallStatsAvgPlayedGames;
  static String get playthroughsStatisticsPagePlayerCountChartLegendFormatSingular => tr(
        '%i player',
        '%i joueur',
      );
  static String get playthroughsStatisticsPagePlayerCountChartLegendFormatPlural => tr(
        '%i players',
        '%i joueurs',
      );

  static String get playthroughsHistoryPageNoGamesTitle => tr(
        "You haven't logged any games yet",
        "Tu n'as encore noté aucune partie",
      );
  static String get playthroughsHistoryPageNoGamesSubtitle => tr(
        'This page will fill up with the history of plays, once you start logging games.',
        "Cette page se remplira avec l'historique dès que tu noteras des parties.",
      );
  static String get playthroughsHistoryPageGameNumberSubtitle => tr('game', 'partie');
  static String get playthroughsHistoryPageDaysAgo => tr('days ago', 'jours');
  static String get playthroughsHistoryPageToday => tr('today', "aujourd'hui");
  static String get playthroughsHistoryPageYesterday => tr('yesterday', 'hier');

  static String get playthroughsGameSettingsGameClassificationScore => tr(
        'Score based game',
        'Jeu avec score',
      );
  static String get playthroughsGameSettingsGameClssificationNoScore => tr(
        'No score based game',
        'Jeu sans score',
      );
  static String get playthroughsGameSettingsGameClassificationSectionTitle => tr(
        'Classification',
        'Type de jeu',
      );
  static String get playthroughsGameSettingsGameFamilySectionTitle => tr('Family', 'Qui gagne ?');
  static String get playthroughsGameSettingsScoreDetailsSectionTitle => tr('Details', 'Détails');
  static String get playthroughsGameSettingsGameFamilyHighestScore => tr(
        'Highest score wins',
        'Le plus haut score gagne',
      );
  static String get playthroughsGameSettingsGameFamilyLowestScore => tr(
        'Lowest score wins',
        'Le plus bas score gagne',
      );
  static String get playthroughsGameSettingsGameFamilyCoop => tr('Cooperative', 'Coopératif');

  static String get moveGameSection => tr('Another edition', 'Autre édition');
  static String get moveGameTitle => tr(
        'Move the plays to another game',
        'Déplacer les parties vers un autre jeu',
      );
  static String get moveGameHint => tr(
        'For a new edition, or when they were logged on the wrong game.',
        'Pour une nouvelle édition, ou si elles étaient notées sur le mauvais jeu.',
      );
  static String get moveGamePick => tr('Move to which game?', 'Vers quel jeu ?');
  static String get moveGameConfirmFormat => tr(
        '%s of %s will be added to this game, with their scores, dates and notes. Make a backup first, in the settings of the app.',
        "%s de %s vont être ajoutées à ce jeu, avec leurs scores, dates et notes. Fais d'abord une sauvegarde, dans les réglages de l'app.",
      );
  static String get moveGameAll => tr('Move everything', 'Tout déplacer');
  static String get moveGameAllHint => tr(
        'Also your expansions, private guides and owners. The old edition leaves your games.',
        "Aussi tes extensions, guides privés et propriétaires. L'ancienne édition quitte tes jeux.",
      );
  static String get moveGamePlays => tr('Move the plays only', 'Déplacer seulement les parties');
  static String get moveGamePlaysHint => tr(
        'Both editions stay in your games.',
        'Les deux éditions restent dans tes jeux.',
      );
  static String get moveGameDoneFormat => tr('%s moved to %s', '%s déplacées vers %s');
  static String get moveGameFailed => tr(
        'Not everything could be moved. Nothing is lost, please try again.',
        "Tout n'a pas pu être déplacé. Rien n'est perdu, réessaie.",
      );
  static String get moveGameScoredDifferently => tr(
        'These games are scored in different ways. Change the family in the settings of one of them first.',
        "Ces jeux ne comptent pas les scores de la même façon. Change d'abord « Qui gagne ? » dans les réglages de l'un des deux.",
      );

  static String get searchBoardGamesPageSearchInstructions => tr(
        'To search for board games, please type a board game title in the above search bar.',
        'Pour chercher un jeu, tape son nom dans la barre de recherche ci-dessus.',
      );
  static String get searchBoardGamesPageHotBoardGamesErrorPartOne => tr(
        "Sorry, we couldn't retrieve hot board games at this time. Please check your Internet connectivity and try again.",
        "Impossible de charger les jeux tendance pour l'instant. Vérifie ta connexion internet et réessaie.",
      );
  static String get searchBoardGamesPageHotBoardGamesErrorRetryButtonText => tr(
        'Retry',
        'Réessayer',
      );
  static String get searchBoardGamesSearchBarHint => tr('Search...', 'Chercher...');
  static String get searchBoardGamesSearchRetry => tr('Retry', 'Réessayer');
  static String get searchBoardGamesCreateGame => tr('Create game', 'Créer le jeu');
  static String get searchBoardGamesPriceUpdatedAtFormat => tr('Updated %s', 'Mis à jour %s');
  static String get searchBoardGamesLowestPriceAtFormat => tr('at %s', 'chez %s');

  static String get searchBoardGamesErrorTitle => tr(
        'Sorry, we ran into a problem',
        'Un problème est survenu',
      );
  static String get searchBoardGamesTimeoutError => tr(
        'Unfortunately our services timed out. Please try searching again.',
        'Le service a mis trop de temps à répondre. Relance la recherche.',
      );
  static String get searchBoardGamesGenericError => tr(
        'The search needs the BGG key, which your community gives you: see Settings, BGG access. If you have it, check your internet connection and try again. You can also create the game yourself.',
        "La recherche a besoin de la clé BGG, que ta communauté te donne : voir Réglages, Accès BGG. Si tu l'as, vérifie ta connexion internet et réessaie. Tu peux aussi créer le jeu toi-même.",
      );

  static String get gamesPageBaseGamesSliverSectionTitleFormat => tr(
        'Base games (%s)',
        'Jeux de base (%s)',
      );
  static String get gamesPageExpansionsSliverSectionTitleFormat => tr(
        '%s Expansions (%s)',
        '%s Extensions (%s)',
      );

  static const playtimeDurationHoursFormat = '%ih %imin';
  static String get playtimeDurationDaysFormat => tr('%i day%s %ih', '%i jour%s %ih');

  static String get enterScoreSheetPlayerScoredText => tr(' scored ', ' a marqué ');
  static String get enterScoreSheetUndoButtonText => tr('Undo', 'Annuler');
  static String get enterScoreSheetBackspaceButtonText => tr('Backspace', 'Effacer');
  static String get enterScoreSheetConfirmButtonText => tr('Confirm', 'Valider');

  static String get filterGamesPanelClearFiltersButtonText => tr(
        'Clear filters',
        'Effacer les filtres',
      );

  static String get playthroughsLogTimelineInThePastName => tr('Old play', 'Ancienne partie');
  static String get playthroughsLogDurationSectionTitle => tr('Duration', 'Durée');
  static const playthroughsLogNotesSectionTitle = 'Notes';
  static String get playthroughsLogCooperativeResultSectionTitle => tr('Result', 'Résultat');
  static String get playthroughsLogPlayersSelectedPlayersHeader => tr(
        'You have selected the below players',
        'Tu as choisi ces joueurs',
      );
  static String get playthroughsLogTimelineNowName => tr('Now', 'Maintenant');
  static String get playthroughsLogGamePlayingNowOption => tr('Playing now', 'En cours');
  static String get playthroughsLogGamePlayedOption => tr(
        'Played some time ago',
        'Jouée il y a un moment',
      );
  static String get playthroughsLogGamePagePlayerScoresStepTitle => tr(
        'Player scores',
        'Scores des joueurs',
      );
  static String get playthroughsLogGamePageNoScoreResultStepTitle => tr('Result', 'Résultat');
  static String get playthroughsLogGamePageCreatePlayerButtonText => tr(
        'Create Player',
        'Créer un joueur',
      );
  static String get playthroughsLogGamePageCreatePlayerTitle => tr(
        'No players to log a game',
        'Aucun joueur pour noter une partie',
      );
  static String get playthroughsLogGamePageCreatePlayerSubtitle => tr(
        'Add yourself and your friends first.',
        "Ajoute-toi d'abord, avec tes amis.",
      );
  static String get playthroughsLogGameSubmitButtonText => tr('Log game', 'Noter la partie');
  static String get logGameStart => tr('Start the game', 'Lancer la partie');
  static String get logGamePickPlayers => tr('Pick the players', 'Choisir les joueurs');
  static String get logGameChangePlayers => tr('Change players', 'Changer les joueurs');
  static String get logGameNewPlayer => tr('New player', 'Nouveau joueur');
  static String get logGameTableHint => tr(
        'Tap the table to pick who plays.',
        'Touche la table pour choisir qui joue.',
      );
  static String get logGameSeatsFormat => tr('Players: %i of %i', 'Joueurs : %i sur %i');
  static String get logGameSetDuration => tr('Set the duration', 'Régler la durée');
  static String get logGamePickGame => tr('Which game?', 'Quel jeu ?');
  static String get logGameFilterAll => tr('All games', 'Tous les jeux');
  static String get logGameFilterMine => tr('My games', 'Mes jeux');
  static String get logGameFilterFriends => tr('Friends games', "Jeux d'amis");
  static String get logGameSortRecent => tr('Recently played', 'Joués récemment');
  static String get logGameSortMostPlayed => tr('Most played', 'Les plus joués');
  static String get logGameSortName => tr('Name', 'Nom');
  static const playPause = 'Pause';
  static String get playResume => tr('Resume', 'Reprendre');
  static String get playPaused => tr('Paused', 'En pause');
  static const playDurationHoursFormat = '%i h %02i min';
  static const playDurationMinutesFormat = '%i min';
  static String get expansionsAdd => tr('Add expansion', 'Ajouter une extension');
  static String get expansionsCountFormat => tr('Expansions: %i', 'Extensions : %i');

  static String get importCollectionsSucceeded => tr(
        'Your games have been imported from BGG!',
        'Tes jeux ont été importés de BGG !',
      );
  static String get importCollectionsButtonText => tr('Import', 'Importer');
  static String get importCollectionsFailureMessage => tr(
        'Your BGG collection could not be imported. Please try again later.',
        "L'import de ta collection BGG n'a pas marché. Réessaie plus tard.",
      );

  static String get importPlaysLoadingIndicator => tr(
        'Importing games from BGG...',
        'Import des parties de BGG...',
      );
  static String get importPlaysOkButtonText => tr('Ok', 'OK');
  static String get importPlaysReportImportedPlaysSectionTitle => tr(
        'Imported plays',
        'Parties importées',
      );
  static String get importPlaysReportImportReportTitle => tr('Import Report', "Bilan de l'import");
  static String get importPlaysReportImportedPlayersSectionTitle => tr(
        'Created players',
        'Joueurs créés',
      );
  static String get importPlaysReportImportErrorsSectionTitle => tr(
        'Import errors',
        "Erreurs d'import",
      );
  static String get importPlaysReportNoPlaysToImportError => tr(
        'There were no plays to import',
        'Aucune partie à importer',
      );

  static String get logGameSuccessConfirmationSnackbarText => tr(
        'Your game has been logged!',
        'Ta partie est notée !',
      );
  static String get logGameFailureSnackbarText => tr(
        'Please makes sure that all of the steps are completed (e.g. selecting players) before logging a game.',
        'Vérifie que toutes les étapes sont faites (par exemple le choix des joueurs) avant de noter la partie.',
      );
  static String get gameFiltersAnyNumberOfPlayers => tr('Any', 'Tous');
  static const gameFiltersSolo = 'Solo';
  static String get gameFiltersCouple => tr('Couple', 'Duo');

  static const playthroughPageStatsBottomTabTitle = 'Stats';
  static String get playthroughPageHistoryBottomTabTitle => tr('History', 'Historique');
  static String get playthroughPageLogGameBottomTabTitle => tr('Log Game', 'Noter');
  static String get playthroughPageGameSettingsLogGameBottomTabTitle => tr('Settings', 'Réglages');

  static const editPlaythroughScorePoints = 'points';
  static String get editPlaythroughAddNote => tr('Add note', 'Ajouter une note');

  static String get editPlaythroughPageTitle => tr('Edit playthrough', 'Modifier la partie');
  static const editPlaythroughDateHeaderTitle = 'Date';
  static String get editPlaythroughDurationHeaderTitle => tr('Duration', 'Durée');
  static const editPlaythroughScoresHeaderTitle = 'Scores';
  static String get editPlaythroughNoScoreResultHeaderTitle => tr('Result', 'Résultat');
  static String get editPlaythroughNoScoreResultText => tr('Game result', 'Résultat de la partie');
  static String get editPlaythroughNoScoreResultWinText => tr('Win', 'Victoire');
  static String get editPlaythroughNoScoreResultLossText => tr('Loss', 'Défaite');
  static String get editPlaythroughNoScorePlayersHeaderTitle => tr('Players', 'Joueurs');
  static const editPlaythroughNotesHeaderTitle = 'Notes';
  static String get editPlaythroughNoNotesText => tr(
        'Add notes about your game',
        'Ajoute des notes sur ta partie',
      );
  static String get editPlaythroughPagePlayedOnSectionTitle => tr('Played on', 'Jouée le');
  static String get editPlaythroughPageDurationSectionTitle => tr('Duration', 'Durée');
  static const editPlaythroughPageScoreSectionTitle = 'Score';
  static String get editPlaythroughPageScoreSectionAverageScorePrecisionText => tr(
        'Average score precision',
        'Précision du score moyen',
      );
  static String get editPlaythroughPageDeleteConfirmationDialogTitle => tr(
        'Are you sure you want to delete this playthrough?',
        'Supprimer cette partie ?',
      );
  static String get editPlaythroughPageUnsavedChangesDialogTitle => tr(
        "You didn't save your changes.",
        "Tu n'as pas enregistré tes changements.",
      );
  static String get editPlaythroughPageUnsavedChangesDialogContent => tr(
        'Are you sure you want to navigate away?',
        'Quitter quand même ?',
      );
  static String get editPlaythroughPageUnsavedChangesActionButtonText => tr(
        'Navigate away',
        'Quitter',
      );
  static String get editPlaythroughPageCannotReorderNotTiedScore => tr(
        "Sorry, you can't reorder not tied score",
        'Seuls les scores à égalité peuvent être déplacés',
      );
  static String get editPlaythroughPageCannotReorderSharedPlaceScore => tr(
        "Sorry, you can't reorder shared place score",
        'Une place partagée ne peut pas être déplacée',
      );
  static String get editPlaythroughPageTieBreakerInstruction => tr(
        'Resolve ties by dragging up or down tied player score(s) or check the box if players share the place',
        "Départage les égalités en faisant glisser les joueurs vers le haut ou le bas, ou coche la case s'ils partagent la place",
      );
  static String get editPlaythroughCannotUpdateScore => tr(
        "Sorry, we ran into a problem with this player's score.",
        'Un problème est survenu avec le score de ce joueur.',
      );

  static String get playthroughNotePageTitle => tr('Game note', 'Note de partie');
  static String get playthroughNotePageAddNoteButtonText => tr('Add note', 'Ajouter la note');
  static String get playthroughNotePageUpdateNoteButtonText => tr(
        'Update note',
        'Modifier la note',
      );
  static const playthroughNoteTextBoxLabel = 'Note';
  static String get playthroughNoteTextBoxHint => tr(
        'Enter your game notes...',
        'Écris tes notes sur la partie...',
      );

  static String get playerPagePlayerNameTitle => tr('Name', 'Nom');
  static String get playerPagePlayerBggNameTitle => tr('BGG Username', 'Pseudo BGG');
  static String get playerPageTakePhoto => tr('Take a photo', 'Prendre une photo');
  static String get playerPagePickPhoto => tr('Pick a photo', 'Choisir une photo');
  static String get playerPagePlayerDeletedBanner => tr(
        'This player has been deleted',
        'Ce joueur a été supprimé',
      );
  static String get playerPageCreatePlayerButtonText => tr('Create', 'Créer');
  static String get playerPageUpdatePlayerButtonText => tr('Update', 'Enregistrer');
  static String get playerPageDeleteConfirmationContent => tr(
        'Are you sure you want to delete this player?',
        'Supprimer ce joueur ?',
      );
  static String get playerPageDeleteConfirmationTitleFormat => tr('Delete %s', 'Supprimer %s');
  static String get playerPageGoBackUnsavedChangesTitle => tr(
        "You didn't save your changes.",
        "Tu n'as pas enregistré tes changements.",
      );
  static String get playerPageGoBackUnsavedChangesContent => tr(
        'Are you sure you want to navigate away?',
        'Quitter quand même ?',
      );
  static String get playerPageNameValidationError => tr(
        'Player needs to have a name',
        'Le joueur doit avoir un nom',
      );
  static String get playerPageNavigateAway => tr('Navigate away', 'Quitter');
  static String get playerPagePlayerRestoreSuccessfully => tr(
        'Player restored successfully',
        'Joueur restauré',
      );
  static String get playerPagePlayerRestoreFailure => tr(
        'Failed to restore deleted player',
        "Le joueur n'a pas pu être restauré",
      );

  static String get playersPageTitle => tr('All players', 'Tous les joueurs');
  static String get playersPageCreatePlayerButtonText => tr('Create', 'Créer');
  static String get playersPageSearchPlayerButtonText => tr('Search', 'Chercher');
  static String get playersPageDeletePlayersButtonText => tr(
        'Delete players',
        'Supprimer des joueurs',
      );
  static String get playersPageNoPlayersTitle => tr(
        "You don't have any players",
        "Tu n'as aucun joueur",
      );
  static String get playersPageNoDeletedPlayersTitle => tr(
        "You don't have any deleted players",
        'Aucun joueur supprimé',
      );
  static String get playersPageNoPlayersInstructions => tr(
        "Create players to log games you've played with your family or friends",
        'Crée des joueurs pour noter tes parties en famille ou entre amis',
      );
  static String get playersPageConfirmationTitle => tr('Delete players', 'Supprimer des joueurs');
  static String get playersPageConfirmationDialogDeletePlayersButtonText => tr(
        'Delete',
        'Supprimer',
      );
  static String get playersPageConfirmationDialogContent => tr(
        'Are you sure you want to delete selected players?',
        'Supprimer les joueurs choisis ?',
      );
  static String get playersPageDeletedPlayersSectionTitle => tr('Deleted', 'Supprimés');
  static String get playersPageActivePlayersSectionTitle => tr('Active', 'Actifs');

  static String get playerPageSearchClearSaerch => tr('Clear search', 'Effacer la recherche');
  static String get playerPageSearchNoSearchResults => tr(
        "It looks there's no players that match the search phrase ",
        'Aucun joueur ne correspond à la recherche ',
      );
  static String get playerPageSearchHintText => tr('Search for players', 'Chercher un joueur');

  static String get expansionsHidden => tr('Expansions hidden', 'Sans les extensions');
  static String get expansionsShown => tr('With expansions', 'Avec les extensions');
  static String get expansionsOnlyFormat => tr('Only expansions (%i)', 'Extensions seules (%i)');
  static const expansionsBadgeFormat = '+%i';
  static String get collectionsSearchNoResults => tr(
        'No games match your search.',
        'Aucun jeu ne correspond à ta recherche.',
      );
  static String get collectionsSearchHintText => tr(
        'Search in your games',
        'Chercher dans tes jeux',
      );
  static String get onlineSearchHintText => tr('Search online', 'Chercher en ligne');

  static String get gamesPageSearchNoSearchResults => tr(
        "It looks there's no games of yours that match the search phrase ",
        'Aucun de tes jeux ne correspond à la recherche ',
      );
  static String get gamesPageSearchClearSaerch => tr('Clear search', 'Effacer la recherche');
  static const gamesPageSearchResultComplexityGameStatFormat = '%s';
  static String get gamesPageSearchResultRefreshDetails => tr(
        'Games imported from BGG are missing some details (e.g. complexity or expansions). Refresh the data to get the latest information.',
        'Il manque des détails aux jeux importés de BGG (complexité, extensions...). Actualise pour les obtenir.',
      );
  static String get gamesPageSearchResultExpansionsSectionTitleFormat => tr(
        'Expansions (%i)',
        'Extensions (%i)',
      );

  static String get settingsPageBackupAndRestoreSectionBody => tr(
        "Backup app's data to a *.zip archive in case you want to migrate your data to a new/other device.",
        "Enregistre les données de l'app dans un fichier *.zip, pour les garder à l'abri ou les passer sur un autre téléphone.",
      );
  static String get settingsPageBackupAndRestoreSectionTitle => tr(
        'Backup & Restore',
        'Sauvegarde et restauration',
      );
  static String get settingsPageBackupButtonText => tr('Backup', 'Sauvegarder');
  static String get settingsPageRestireButtonText => tr('Restore', 'Restaurer');
  static String get settingsPageBackupsListTitle => tr('Backups', 'Sauvegardes');
  static String get settingsPageRestoreSucceededMessage => tr(
        'Your data has been successfully restored.',
        'Tes données ont été restaurées.',
      );
  static String get settingsPageRestoreFailedMessage => tr(
        'Unfortunately we ran into a problem with restoring your data. Please try again.',
        "Tes données n'ont pas pu être restaurées. Réessaie.",
      );

  static const gamePlaytimeFormat = '%s min';
  static String get gamePlayersUnknown => tr('unknown', 'inconnu');
  static const gamePlayersSingularFormat = '%i';
  static const gamePlayersPluralFormat = '%i';
  static const gamePlayersRangeFormat = '%i - %i';

  static String get aboutPageTitle => tr('About', 'À propos');
  static String get collectionsPageTitle => tr('Games', 'Jeux');
  static String get settingsPageTitle => tr('Settings', 'Réglages');
  static String get newPlayerPageTitle => tr('New Player', 'Nouveau joueur');
  static String get playsPageTitle => tr('Plays', 'Parties');

  static String get playsPageHistoryTabEmptyTitle => tr(
        "You haven't played any games yet",
        "Tu n'as encore joué aucune partie",
      );
  static String get playPageHistoryTabEmptySubtitle => tr(
        'Start recording your plays in the app and this screen will automatically populate with a history of your playthroughs.',
        "Note tes parties dans l'app et leur historique apparaîtra ici.",
      );
  static const playPageHistoryTabScoreGameResultFormat = '%s (%s points)';
  static String get playPageHistoryTabScoreGameResultNoWinnersYet => tr(
        'No winners yet',
        'Pas encore de gagnant',
      );
  static String get playPageHistoryTabCooperativeGameResultWin => tr('Win', 'Victoire');
  static String get playPageHistoryTabCooperativeGameResultLoss => tr('Loss', 'Défaite');
  static const playPageHistoryTabPlaythroughNoteFormat = '%s note';
  static const playPageHistoryTabPlaythroughNotesFormat = '%s notes';



  static String get playsPageHistoryTabTitle => tr('History', 'Historique');
  static const playsPageStatisticsTabTitle = 'Stats';
  static String get playsPageGameSpinnerSpinButtonText => tr('Spin', 'Tourner');
  static String get playsPageGameSpinnerSelectedGamePlayButtonText => tr('Play', 'Jouer');
  static String get playsPageGameSpinnerSelectedGameSpinAgainButtonText => tr(
        'Spin Again',
        'Relancer',
      );

  static String get playsPageOverallStatsNoPlayesTitle => tr(
        "You haven't played any games",
        "Tu n'as joué aucune partie",
      );
  static String get playsPageOverallStatsNoPlayesSubtitle => tr(
        'Start recording your plays in the app and this screen will automatically populate with statistics of your playthroughs.',
        "Note tes parties dans l'app et leurs statistiques apparaîtront ici.",
      );

  static String get playsPageOverallStatsTimePeriodTitle => tr(
        'No games played in selected period',
        'Aucune partie sur cette période',
      );
  static String get playsPageOverallStatsTimePeriodSubtitle => tr(
        'Select a broader or different time period to see your logged games statistics',
        'Choisis une période plus large ou différente pour voir tes statistiques',
      );
  static String get playsPageOverallStatsTimePeriodFrom => tr('From', 'Du');
  static String get playsPageOverallStatsTimePeriodTo => tr('To', 'Au');
  static String get playsPageOverallStatsTimePeriodThisWeek => tr('This week', 'Cette semaine');
  static String get playsPageOverallStatsTimePeriodLastWeek => tr('Last week', 'Semaine dernière');
  static String get playsPageOverallStatsTimePeriodLastMonth => tr('Last month', 'Mois dernier');
  static String get playsPageOverallStatsTimePeriodLastYear => tr('Last year', 'Année dernière');
  static String get playsPageOverallStatsTimePeriodCustom => tr('Custom', 'Autre');
  static const playsPageOverallStatsTimePeriodDatesFormat = '%s - %s';
  static String get playsPageOverallStatsTimePeriodInDaysFormat => tr('%i days', '%i jours');
  static String get playsPageOverallStatsTimePeriodPickerHelpText => tr(
        'Pick a time period',
        'Choisis une période',
      );

  static String get playsPageOverallStatsTimePeriodSectionTitle => tr('Time period', 'Période');
  static String get playsPageOverallStatsMostPlayedGameSectionTitle => tr(
        'Most played games',
        'Jeux les plus joués',
      );
  static String get playsPageOverallStatsTotalsSectionTitle => tr('Totals', 'Totaux');
  static String get playsPageOverallStatsGamesPlayedDistributionSctionTitle => tr(
        'Games played distribution',
        'Répartition des parties',
      );
  static const playsPageOverallStatsTotalPlayedGamesFormat = '%i';
  static const playsPageOverallStatsTotalPlayedTimeFormat = '%s%s';
  static String get playsPageOverallStatsTotalGamesLogged => tr('logged games', 'parties notées');
  static String get playsPageOverallStatsTotalPlayedGames => tr('played games', 'jeux joués');
  static String get playsPageOverallStatsTotalPlaytime => tr('playtime', 'temps de jeu');
  static String get playsPageOverallStatsTotalSoloGames => tr('solo games', 'parties solo');
  static const playsPageOverallStatsTotalDuels = 'duels';
  static String get playsPageOverallStatsTotalMultiplePlayerGames => tr(
        'multi-player games',
        'parties à plusieurs',
      );

  static const drawerVersionFormat = 'Version %s';
  static String get drawerReleaseNotes => tr('Release notes', 'Nouveautés');
  static String get drawerShareApp => tr('Share', 'Partager');

  static String get createNewGamePageTitle => tr('Create new game', 'Créer un jeu');
  static String get createNewGameBoardGameName => tr('Name', 'Nom');
  static const createNewGameBoardGameImage = 'Image';
  static String get createNewGameBoardGameCollections => tr('My lists', 'Mes listes');
  static String get createNewGameBoardGameRating => tr('Rating', 'Note');
  static String get createNewGameBoardGameRatingNotSet => tr('Not set', 'Non indiquée');
  static const createNewGameBoardGameRatingMax = '10';
  static String get createNewGameBoardGamePlayers => tr('Players', 'Joueurs');
  static const createNewGameBoardGamePlayersMin = '1';
  static const createNewGameBoardGamePlayersMax = '20';
  static String get createNewGameBoardGamePlaytime => tr('Playtime', 'Durée');
  static const createNewGameBoardGamePlaytimeMin = '5 min';
  static const createNewGameBoardGamePlaytimeMax = '240 min';
  static String get createNewGameBoardGameMinAge => tr('Minimum age', 'Âge minimum');
  static String get createNewGameBoardGameAgeNotSet => tr('Not set', 'Non indiqué');
  static const createNewGameBoardGameAgeMaxFormat = '%s';
  static String get createNewGameBoardGameNameValidationError => tr(
        'A game needs to have a name',
        'Le jeu doit avoir un nom',
      );
  static String get createNewGameUnsavedChangesDialogTitle => tr(
        "You didn't save your changes",
        "Tu n'as pas enregistré tes changements",
      );
  static String get createNewGameUnsavedChangesDialogContent => tr(
        'Are you sure you want to navigate away?',
        'Quitter quand même ?',
      );
  static String get createNewGameSavingFailedText => tr(
        'Saving the details of the game failed. Try again.',
        "Le jeu n'a pas pu être enregistré. Réessaie.",
      );
  static String get createNewGameSuccessFormat => tr(
        'Game "%s" created successfully and added to your games',
        'Le jeu « %s » est créé et ajouté à tes jeux',
      );
  static String get createNewGameSuccessDetailsActionText => tr('Details', 'Détails');
  static String get createNewGameDeleteSucceededTextFormat => tr(
        'Game "%s" was removed from your games.',
        'Le jeu « %s » a été retiré de tes jeux.',
      );
  static String get createNewGameRemoveFromCollectionConfirmationDialogTitle => tr(
        'Remove from my games',
        'Retirer de mes jeux',
      );
  static String get createNewGameRemoveFromCollectionConfirmationDialogContentFormat => tr(
        'Removing game %s from all of your lists will effectively remove the game from the app.',
        "Retirer %s de toutes tes listes le fait disparaître de l'app.",
      );

  static String get playthroughPlayersSelectionPageTitle => tr(
        'Select players',
        'Choisir les joueurs',
      );

  static String get playthroughMigrationPageTitle => tr('Migrate a game', 'Convertir une partie');
  static String get playthroughMigrationPageMigrationOverviewHeader => tr('Overview', 'Aperçu');
  static String get playthroughMigrationPageMigrationOverviewContent => tr(
        'You are about to migrate a game where players were assigned a numeric score to a cooperative result (i.e. no numeric score).',
        'Tu vas convertir une partie avec des scores en partie coopérative (donc sans scores).',
      );
  static String get playthroughMigrationPageMigrationOverviewAiInfo => tr(
        'If you used an AI player to track your wins against the game then it is safe to remove that "player" from the players list by swiping right and tapping remove button.',
        "Si tu avais ajouté un joueur « IA » pour suivre tes victoires contre le jeu, tu peux l'enlever : glisse-le vers la droite et touche le bouton Retirer.",
      );
  static String get playthroughMigrationPagePlayerScoresInfo => tr(
        'Player scores are shown only for the purpose of deciding if the game was a win or a loss',
        "Les scores ne sont montrés que pour t'aider à dire si c'était une victoire ou une défaite",
      );
  static String get playthroughMigrationPageMigrationResultHeader => tr('Result', 'Résultat');
  static String get playthroughMigrationPageMigrationPlayerScoresHeader => tr(
        'Player scores',
        'Scores des joueurs',
      );
  static String get playthroughMigrationPageInvalidMigrationTitle => tr(
        'Oops, something went wrong',
        'Un problème est survenu',
      );
  static String get playthroughMigrationPageInvalidMigrationSubtitle => tr(
        'Sorry, we are having trouble with loading appropriate content for this migration.',
        'Impossible de charger le contenu de cette conversion.',
      );
  static String get playthroughMigrationFailureSnackbar => tr(
        'Sorry, we ran into a problem when migrating your game.',
        "La partie n'a pas pu être convertie.",
      );
  static String get playthroughMigrationScoreToCooperativeInvalidFormErrorMessage => tr(
        'Make sure to select a win or loss before you migrate your game.',
        'Choisis victoire ou défaite avant de convertir ta partie.',
      );
  static String get playthroughMigrationPageMigrationNotFinishedDialogTitle => tr(
        "You didn't finish migration.",
        "Tu n'as pas fini la conversion.",
      );
  static String get playthroughMigrationPageMigrationNotFinishedDialogContent => tr(
        'Are you sure you want to navigate away?',
        'Quitter quand même ?',
      );
  static String get playthroughMigrationPageMigrationNotFinishedActionButtonText => tr(
        'Navigate away',
        'Quitter',
      );

  static String get collectionsPageShareCollectionSuccessMessage => tr(
        'Your games have been shared!',
        'Tes jeux ont été partagés !',
      );
  static String get collectionsPageShareBaseGamesSectionTitleFormat => tr(
        'Base games (%s)',
        'Jeux de base (%s)',
      );
  static String get collectionsPageShareGameExpansionsSectionTitleFormat => tr(
        'Expansions (%s)',
        'Extensions (%s)',
      );

  static String get collectionsPageNoGamesInCollectionTitle => tr(
        'No games here yet',
        "Aucun jeu ici pour l'instant",
      );
  static String get collectionsPageNoGamesInCollectionSubtitle => tr(
        'Add games to this list to see them here.',
        'Ajoute des jeux à cette liste pour les voir ici.',
      );

  static String get playerStatsNoPlays => tr(
        'No finished games yet. Log a game with this player to see stats.',
        'Aucune partie terminée. Note une partie avec ce joueur pour voir ses statistiques.',
      );
  static String get playerTabProfile => tr('Profile', 'Profil');
  static const playerTabStats = 'Stats';
  static String get playerTabGames => tr('Games', 'Jeux');
  static String get playerTabRivals => tr('Rivals', 'Rivaux');
  static String get playerTabActivity => tr('Activity', 'Activité');
  static String get playerStatsNoRivals => tr(
        'Nobody to compare with yet.',
        "Personne à qui se comparer pour l'instant.",
      );
  static String get playerStatsOverallSectionTitle => tr('Overview', 'Aperçu');
  static String get playerStatsTotalPlays => tr('Plays', 'Parties');
  static String get playerStatsDifferentGames => tr('Different games', 'Jeux différents');
  static String get playerStatsTotalPlaytime => tr('Total playtime', 'Durée totale');
  static String get playerStatsLastPlayed => tr('Last played', 'Dernière partie');
  static String get playerStatsWinRateSectionTitle => tr('Win rate', 'Taux de victoire');
  static String get playerStatsCompetitive => tr('Competitive', 'Compétitif');
  static String get playerStatsCoop => tr('Co-op', 'Coop');
  static String get playerStatsWinRateFormat => tr('%i%% won', '%i%% de victoires');
  static String get playerStatsWinsOutOfFormat => tr('%i out of %i', '%i sur %i');
  static String get playerStatsRivalrySectionTitle => tr('Rivalry', 'Rivalité');
  static const playerStatsRival = 'Rival';
  static String get playerStatsNemesis => tr('Nemesis', 'Bête noire');
  static String get playerStatsBuddy => tr('Buddy', 'Compère');
  static String get playerStatsHeadToHeadSectionTitle => tr('Head-to-head', 'Face à face');
  static String get playerStatsHeadToHeadFormat => tr('%i W - %i L', '%i V - %i D');
  static String get playerStatsHeadToHeadWithTiesFormat => tr(
        '%i W - %i L - %i T',
        '%i V - %i D - %i É',
      );
  static String get playerStatsPlaysTogetherFormat => tr('%s together', '%s ensemble');
  static String get playerStatsPlaysSingularFormat => tr('%i play', '%i partie');
  static String get playerStatsPlaysPluralFormat => tr('%i plays', '%i parties');
  static String get playerStatsGamesSectionTitle => tr('Most played games', 'Jeux les plus joués');
  static String get playerStatsPlaysPerMonthSectionTitle => tr(
        'Last 12 months',
        '12 derniers mois',
      );
  static String get playerStatsPlaysPerYearSectionTitle => tr(
        'Plays per year',
        'Parties par année',
      );
  static String get playerStatsSeeAllGames => tr('See all games', 'Voir tous les jeux');

  static String get playerStatsWhenStarting => tr(
        'Competitive, when going first',
        'Compétitif, en commençant',
      );
  static String get playerStatsWithMe => tr('With me', 'Avec moi');
  static String get playerStatsOnThisPhone => tr('All on this phone', 'Tout sur ce téléphone');
  static String get playerStatsElsewhere => tr('Elsewhere (BGG)', 'Ailleurs (BGG)');
  static String get playerStatsCommunity => tr('Community', 'Communauté');
  static String get playerStatsElsewhereEmpty => tr(
        "Plays from this player's BGG account that you didn't take part in show up here. They never mix with your own history.",
        "Ici s'affichent les parties du compte BGG de ce joueur auxquelles tu n'as pas participé. Elles ne se mélangent jamais à ton historique.",
      );
  static String get playerThisIsMe => tr('This is me', "C'est moi");
  static String get playerThisIsYou => tr('This is you', "C'est toi");
  static String get playerImportFromBgg => tr('Import from BGG', 'Importer de BGG');
  static String get playerImportSaveFirst => tr(
        'Update the player to save the username first.',
        "Enregistre d'abord le joueur pour garder son pseudo.",
      );

  static String get bggSyncTokenMissing => tr(
        'The BGG key is missing. Join a community that shares its key, or add your own in Settings.',
        'Il manque la clé BGG. Rejoins une communauté qui partage la sienne, ou ajoute la tienne dans les Réglages.',
      );
  static String get bggSyncTokenRefused => tr(
        'BGG refused the key. Check it in Settings, or on boardgamegeek.com/applications. If it comes from your community, tell its owner.',
        'BGG a refusé la clé. Vérifie-la dans les Réglages, ou sur boardgamegeek.com/applications. Si elle vient de ta communauté, préviens son propriétaire.',
      );
  static String get bggSyncUserNotFound => tr(
        'BGG does not know this username. Check the spelling: it is your username on boardgamegeek.com, not your email and not your name in this app.',
        "BGG ne connaît pas ce pseudo. Vérifie l'orthographe : c'est ton nom d'utilisateur sur boardgamegeek.com, pas ton email ni ton nom dans cette app.",
      );
  static String get bggSyncNoConnection => tr(
        'BGG cannot be reached. Check your internet connection and try again.',
        'BGG est injoignable. Vérifie ta connexion internet et réessaie.',
      );
  static String get bggSyncUnexpectedAnswer => tr(
        'BGG sent an unexpected answer. Try again later.',
        'BGG a envoyé une réponse inattendue. Réessaie plus tard.',
      );
  static String get bggSyncBusy => tr(
        'BGG is busy. Try again in a few minutes.',
        'BGG est occupé. Réessaie dans quelques minutes.',
      );

  static String get bggImportPageTitle => tr('Import plays', 'Importer des parties');
  static String get bggImportPickMe => tr(
        'Open your own player page first and tap "This is me", so that plays with you can be told apart.',
        "Ouvre d'abord ta fiche dans Joueurs et touche « C'est moi », pour que l'app reconnaisse tes parties.",
      );
  static String get bggImportNoUsername => tr(
        'Add the BGG username on the player page first.',
        "Ajoute d'abord le pseudo BGG sur la fiche du joueur.",
      );
  static String get bggImportFetchingFormat => tr(
        'Reading plays of %s from BGG...',
        'Lecture des parties de %s sur BGG...',
      );
  static String get bggImportProgressFormat => tr('%i of %i', '%i sur %i');
  static String get bggImportFound => tr('Plays found on BGG', 'Parties trouvées sur BGG');
  static String get bggImportAlreadyImported => tr('Imported before', 'Déjà importées');
  static String get bggImportDuplicates => tr(
        'Already recorded in the app',
        "Déjà notées dans l'app",
      );
  static String get bggImportDuplicatesHint => tr(
        'Same day, game and number of players. Skipped.',
        'Même jour, même jeu, même nombre de joueurs. Ignorées.',
      );
  static String get bggImportNewPlays => tr(
        'New plays for your history',
        'Nouvelles parties pour ton historique',
      );
  static String get bggImportPossibleDuplicates => tr('Possible duplicates', 'Doublons possibles');
  static String get bggImportPossibleDuplicatesHint => tr(
        'Almost the same as a play you recorded. Tick to import them anyway.',
        'Presque identiques à une partie déjà notée. Coche pour les importer quand même.',
      );
  static String get bggImportElsewhere => tr('Plays without you', 'Parties sans toi');
  static String get bggImportElsewhereHint => tr(
        'Kept apart, under Elsewhere (BGG).',
        'Gardées à part, sous Ailleurs (BGG).',
      );
  static String get bggImportButton => tr('Import', 'Importer');
  static String get bggImportImporting => tr('Importing...', 'Import en cours...');
  static String get bggImportDone => tr('Import finished', 'Import terminé');
  static String get bggImportAddedFormat => tr(
        '%i plays added to your history.',
        '%i parties ajoutées à ton historique.',
      );
  static String get bggImportElsewhereAddedFormat => tr(
        '%i plays kept under Elsewhere (BGG).',
        '%i parties gardées sous Ailleurs (BGG).',
      );
  static String get bggImportFailedFormat => tr(
        "%i plays couldn't be added.",
        "%i parties n'ont pas pu être ajoutées.",
      );
  static String get bggImportPreviewTitle => tr('Before importing', "Avant d'importer");

  static String get bggExportPageTitle => tr('Missing on BGG', 'Manquant sur BGG');
  static String get bggExportExplanation => tr(
        'This app may only read BGG for now, so nothing is sent for you. Tap a line to open the game on BGG and add it there. Details of a play are copied, ready to paste.',
        "Cette app peut seulement lire BGG pour l'instant, rien n'est donc envoyé à ta place. Touche une ligne pour ouvrir le jeu sur BGG et l'y ajouter. Les détails d'une partie sont copiés, prêts à coller.",
      );
  static String get bggExportComparing => tr('Comparing with BGG...', 'Comparaison avec BGG...');
  static String get bggExportGames => tr('Owned games', 'Jeux possédés');
  static String get bggExportPlays => tr('Plays', 'Parties');
  static String get bggExportNothing => tr('Nothing is missing.', 'Rien ne manque.');
  static String get bggExportCopied => tr('Play details copied', 'Détails de la partie copiés');

  static String get settingsBggTitle => tr('BGG access', 'Accès BGG');
  static String get settingsBggBody => tr(
        'BoardGameGeek (BGG) is the big database of board games. The app needs a key, also called a token, to read it.',
        "BoardGameGeek (BGG) est la grande base de données des jeux de société. L'app a besoin d'une clé, aussi appelée jeton, pour la lire.",
      );
  static String get settingsBggWhatTitle => tr('What is it for?', 'À quoi ça sert ?');
  static List<String> get settingsBggWhat => [
        tr(
          'Find any game and add it with its photo, number of players and duration.',
          "Trouver un jeu et l'ajouter avec sa photo, son nombre de joueurs et sa durée.",
        ),
        tr(
          'Import your collection and your plays from BGG.',
          'Importer ta collection et tes parties de BGG.',
        ),
        tr(
          'See the 100 best games, the hot games and the expansions of your games.',
          'Voir les 100 meilleurs jeux, les tendances et les extensions de tes jeux.',
        ),
        tr(
          'Let "Scan my shelf" recognise the games on a photo of your shelf.',
          'Faire reconnaître les jeux sur une photo avec « Scanner mon étagère ».',
        ),
        tr(
          'Without the key you can still log plays, see your statistics, create games by hand and use the community.',
          'Sans la clé, tu peux quand même noter des parties, voir tes statistiques, créer des jeux à la main et utiliser la communauté.',
        ),
      ];
  static String get settingsBggHowTitle => tr('How do I get it?', "Comment l'obtenir ?");
  static String get settingsBggHowMember => tr(
        'If somebody else runs your community, there is nothing to set up or to ask BGG for. Send them your username so that they invite you, accept the invitation, then open the community once. If they do not share it yet, ask them to switch on "Give it to the members of" on this page, on their phone.',
        "Si quelqu'un d'autre s'occupe de ta communauté, tu n'as rien à installer ni à demander à BGG. Envoie-lui ton nom d'utilisateur pour qu'il t'invite, accepte l'invitation, puis ouvre une fois la communauté. S'il ne la partage pas encore, demande-lui d'activer « La donner aux membres de » sur cette page, sur son téléphone.",
      );
  static String get settingsBggHowOwner => tr(
        'If you are the one who sets it up for everybody:',
        "Si c'est toi qui t'en occupes pour tout le monde :",
      );
  static List<String> get settingsBggHow => [
        tr(
          'Tap "Get a key" and sign in to BGG. An account is free.',
          'Touche « Obtenir une clé » et connecte-toi à BGG. Le compte est gratuit.',
        ),
        tr(
          'Register the app there and wait until BGG approves it. This can take a few days.',
          "Enregistre l'app là-bas et attends que BGG l'approuve. Cela peut prendre quelques jours.",
        ),
        tr(
          'Once the status is "approved", open the application, tap "Tokens" and create one.',
          "Quand le statut est « approved », ouvre l'application, touche « Tokens » et crée un jeton.",
        ),
        tr(
          'Copy it, paste it here and tap "Save the key".',
          'Copie-le, colle-le ici et touche « Enregistrer la clé ».',
        ),
        tr(
          'Switch on your community below, so that its members can use BGG as well.',
          'Active ta communauté plus bas, pour que ses membres puissent aussi utiliser BGG.',
        ),
      ];
  static String get settingsBggShared => tr(
        'Your community gives you access to BGG. There is nothing to do.',
        "Ta communauté te donne accès à BGG. Tu n'as rien à faire.",
      );
  static String get settingsBggOwnToken => tr('Use another key', 'Utiliser une autre clé');
  static String get settingsBggShareTitle => tr(
        'Give it to the members of',
        'La donner aux membres de',
      );
  static String get settingsBggShareHint => tr(
        'They can use BGG right away. Only do this with people you trust: BGG holds you responsible for the key.',
        'Ils peuvent tout de suite utiliser BGG. Fais-le seulement avec des gens de confiance : BGG te tient pour responsable de la clé.',
      );
  static String get settingsBggTokenHint => tr('Paste your BGG key', 'Colle ta clé BGG');
  static String get settingsBggTokenSaved => tr('A key is saved.', 'Une clé est enregistrée.');
  static String get settingsBggTokenSave => tr('Save the key', 'Enregistrer la clé');
  static String get settingsBggTokenRemove => tr('Remove the key', 'Retirer la clé');
  static String get settingsBggGetToken => tr('Get a key', 'Obtenir une clé');
  static String get settingsBggImportPlays => tr('Import my plays', 'Importer mes parties');

  static String get fingerPickerTitle => tr('Who starts?', 'Qui commence ?');
  static String get fingerPickerInstructions => tr(
        'Everyone puts a finger on the screen',
        "Chacun pose un doigt sur l'écran",
      );
  static String get fingerPickerHold => tr('Hold still...', 'Ne bougez plus...');
  static String get fingerPickerWinnersFormat => tr('Pick %i', 'Choisir %i');
  static String get fingerPickerTeamsFormat => tr('%i teams', '%i équipes');
  static String get fingerPickerOrder => tr('Turn order', 'Ordre du tour');

  static String get editPlaythroughFirstPlayer => tr('Who went first?', 'Qui a commencé ?');
  static String get collectionsNeverPlayedFormat => tr('Never played (%i)', 'Jamais joués (%i)');

  static String get playStatsFilterGame => tr('All games', 'Tous les jeux');
  static String get playStatsFilterGamePageTitle => tr('Pick a game', 'Choisir un jeu');
  static String get playStatsFilterClear => tr('Clear', 'Effacer');
  static String get playStatsFilterPeriodAllTime => tr('All time', 'Depuis toujours');
  static String get playStatsFilterPeriodLast30Days => tr('Last 30 days', '30 derniers jours');
  static String get playStatsFilterPeriodLast12Months => tr('Last 12 months', '12 derniers mois');
  static String get playStatsFilterPeriodThisYear => tr('This year', 'Cette année');
  static String get playStatsFilterPeriodLastYear => tr('Last year', "L'année dernière");
  static String get playStatsFilterPeriodCustom => tr('Pick dates...', 'Choisir des dates...');
  static String get playStatsFilterTypeAll => tr('All types', 'Tous les types');
  static String get playStatsFilterTypeCompetitive => tr('Competitive', 'Compétitif');
  static String get playStatsFilterTypeCoop => tr('Co-op', 'Coop');
  static String get coopSemanticLabel => tr('Cooperative', 'Coopératif');
  static String get playStatsFilterPlayersAll => tr('Any players', 'Tous les nombres de joueurs');
  static const playStatsFilterPlayersSolo = 'Solo';
  static String get playStatsFilterPlayersFormat => tr('%i players', '%i joueurs');
  static String get playStatsFilterPlayersOrMoreFormat => tr('%i+ players', '%i+ joueurs');
  static String get playStatsNoResults => tr(
        'No plays match these filters.',
        'Aucune partie ne correspond à ces filtres.',
      );

  static String get playersRankingPageTitle => tr('Ranking', 'Classement');
  static String get playersRankingWins => tr('Wins', 'Victoires');
  static String get playersRankingWinRate => tr('Win rate', 'Taux de victoire');
  static String get playersRankingPlays => tr('Plays', 'Parties');
  static String get playersRankingDifferentGames => tr('Different games', 'Jeux différents');
  static String get playersRankingPlaytime => tr('Playtime', 'Temps de jeu');
  static String get playersRankingBestScore => tr('Best score', 'Meilleur score');
  static String get playersRankingAverageScore => tr('Avg. score', 'Score moyen');
  static String get playersRankingMinimumPlaysFormat => tr('Min. %i plays', 'Min. %i parties');
  static String get playersRankingNoMinimumPlays => tr('No minimum', 'Sans minimum');
  static String get playersRankingScoresHint => tr(
        'Pick a game to also rank by best or average score.',
        'Choisis un jeu pour classer aussi par meilleur score ou score moyen.',
      );

  static String get playersComparisonPageTitle => tr('Compare', 'Comparer');
  static String get playersComparisonPickPlayer => tr('Pick a player', 'Choisir un joueur');
  static String get playersComparisonInstructions => tr(
        'Pick two players to compare them.',
        'Choisis deux joueurs à comparer.',
      );
  static String get playersComparisonOnlyTogether => tr(
        'Only plays together',
        'Seulement les parties ensemble',
      );
  static String get playersComparisonCompetitiveWinRate => tr(
        'Competitive win rate',
        'Victoires en compétitif',
      );
  static String get playersComparisonCoopWinRate => tr('Co-op win rate', 'Victoires en coop');
  static String get playersComparisonLastPlayed => tr('Last played', 'Dernière partie');
  static String get playersComparisonMostPlayedGame => tr('Most played game', 'Jeu le plus joué');
  static String get playersComparisonByGame => tr('Game by game', 'Jeu par jeu');
  static String get playersComparisonNoPlaysTogether => tr(
        'No plays together match these filters.',
        'Aucune partie ensemble ne correspond à ces filtres.',
      );

  static String get playerPlaysPageTitleFormat => tr('%s - plays', '%s - parties');
  static String get playerPlaysPageTogetherTitleFormat => tr(
        '%s & %s - plays',
        '%s & %s - parties',
      );
  static String get playerPlaysAllResults => tr('All results', 'Tous les résultats');
  static String get playerPlaysWon => tr('Won', 'Gagnée');
  static String get playerPlaysLost => tr('Lost', 'Perdue');
  static String get playerPlaysPlaceFormat => tr('%i%s of %i', '%i%s sur %i');
  static const playerPlaysPointsFormat = '%s pts';
  static String get playerPlaysWithFormat => tr('with %s', 'avec %s');
  static String get playerPlaysRemovedGame => tr('Removed game', 'Jeu retiré');

  static String get playerGamesPageTitleFormat => tr('%s - games', '%s - jeux');
  static String get playerGamesSearchHint => tr('Search for a game', 'Chercher un jeu');
  static String get playerGamesSortByPlays => tr('Most played', 'Les plus joués');
  static String get playerGamesSortByWins => tr('Most wins', 'Plus de victoires');
  static String get playerGamesSortByWinRate => tr('Best win rate', 'Meilleur taux de victoire');
  static String get playerGamesSortByName => tr('Name', 'Nom');
  static String get playerGamesBestScoreFormat => tr('best %s', 'record %s');

  static String get expansionsPageTitle => tr('Expansions', 'Extensions');
  static String get expansionsPageExplanation => tr(
        'An expansion is played with its base game. The play counts once, for the base game, and shows which expansions were used.',
        'Une extension se joue avec son jeu de base. La partie compte une fois, pour le jeu de base, et indique les extensions utilisées.',
      );
  static String get expansionsMissingBaseGame => tr('No base game yet', 'Sans jeu de base');
  static String get expansionsLinked => tr('With a base game', 'Avec un jeu de base');
  static String get expansionsSeparate => tr('On their own', 'À part');
  static String get expansionsEmpty => tr(
        'You have no expansions yet.',
        "Tu n'as pas encore d'extension.",
      );
  static String get expansionsBaseGameFormat => tr('with %s', 'avec %s');
  static String get expansionsMoveAllFormat => tr(
        'Move %s to the base games',
        'Déplacer %s vers les jeux de base',
      );
  static String get expansionsMoveAllTitle => tr('Move these plays?', 'Déplacer ces parties ?');
  static String get expansionsMoveAllContentFormat => tr(
        '%s logged on expansions will be moved to their base games. You can undo it from this page.',
        "%s notées sur des extensions seront déplacées vers leurs jeux de base. Tu peux l'annuler depuis cette page.",
      );
  static String get expansionsUndoMove => tr('Undo the moves', 'Annuler les déplacements');
  static String get expansionsUndoneFormat => tr(
        '%s moved back to the expansions.',
        '%s remises sur les extensions.',
      );
  static String get expansionsMovedFormat => tr(
        '%s moved to the base games.',
        '%s déplacées vers les jeux de base.',
      );
  static String get expansionsAddNew => tr('Add a new expansion', 'Ajouter une extension');
  static String get expansionsLinkAnotherGame => tr(
        'Another game is an expansion',
        'Un autre jeu est une extension',
      );
  static String get expansionsPickExpansion => tr('Pick the expansion', "Choisir l'extension");
  static String get expansionsPickBaseGame => tr('Pick the base game', 'Choisir le jeu de base');
  static String get expansionsChangeBaseGame => tr(
        'Change the base game',
        'Changer le jeu de base',
      );
  static String get expansionsKeepSeparate => tr('Keep it on its own', 'La garder à part');
  static String get expansionsMovePlaysFormat => tr('Move %s to %s', 'Déplacer %s vers %s');
  static String get expansionsMoveTitleFormat => tr('Move %s?', 'Déplacer %s ?');
  static String get expansionsMoveContentFormat => tr(
        'They will count as plays of %s, with %s. You can undo it in Menu > Expansions.',
        "Elles compteront comme parties de %s, avec %s. Tu peux l'annuler dans Menu > Extensions.",
      );
  static String get expansionsScoredDifferentlyFormat => tr(
        '%s and %s are scored in different ways. Set the same scoring in the settings of both games first.',
        "%s et %s ne comptent pas les scores de la même façon. Mets d'abord le même réglage aux deux jeux.",
      );
  static String get expansionsMove => tr('Move', 'Déplacer');
  static String get expansionsUsed => tr('Expansions', 'Extensions');
  static String get expansionsOther => tr('Other...', 'Autre...');
  static String get expansionsSearchHint => tr('Search for an expansion', 'Chercher une extension');
  static String get expansionsNoticeFormat => tr(
        'This is an expansion of %s.',
        "C'est une extension de %s.",
      );
  static String get expansionsNoticeMissingBaseGame => tr(
        'This is an expansion, but its base game is unknown.',
        "C'est une extension, mais son jeu de base est inconnu.",
      );
  static String get expansionsBaseGame => tr('Base game', 'Jeu de base');

  static String get sharedGamesPageTitleFormat => tr('%s & %s - games', '%s & %s - jeux');
  static String get sharedGamesSortByWinsFormat => tr('Wins of %s', 'Victoires de %s');
  static String get sharedGamesTogether => tr('Played together', 'Joués ensemble');
  static String get sharedGamesApart => tr('Never together', 'Jamais ensemble');
  static String get sharedGamesBothApart => tr(
        'Both played, never together',
        'Joués chacun de son côté',
      );
  static String get sharedGamesOnlyFormat => tr('Only %s played', 'Joués par %s seulement');
  static String get sharedGamesNeither => tr('Owned, neither played', 'Possédés, jamais joués');
  static String get sharedGamesLastPlayedFormat => tr('last on %s', 'dernière le %s');
  static String get sharedGamesEmpty => tr(
        'No games match these filters.',
        'Aucun jeu ne correspond à ces filtres.',
      );
  static String get sharedGamesTogetherRow => tr('Games played together', 'Jeux joués ensemble');
  static String get sharedGamesApartRow => tr(
        'Games never played together',
        'Jeux jamais joués ensemble',
      );

  static String get playSearchHint => tr(
        'Game, player, expansion or note',
        'Jeu, joueur, extension ou note',
      );
  static String get playSearchWithoutGameHint => tr(
        'Player, expansion or note',
        'Joueur, extension ou note',
      );
  static String get playSearchFilters => tr('Filters', 'Filtres');
  static String get playSearchFiltersFormat => tr('Filters (%i)', 'Filtres (%i)');
  static String get playSearchResultsFormat => tr('%i of %s', '%i sur %s');
  static String get playSearchAddPlayer => tr('With...', 'Avec...');
  static String get playSearchWinner => tr('Won by...', 'Gagnée par...');
  static String get playSearchWonByFormat => tr('Won by %s', 'Gagnée par %s');
  static String get playSearchWithExpansions => tr('With expansions', 'Avec extensions');
  static String get playSearchWithNotes => tr('With notes', 'Avec notes');
  static String get playsSortNewest => tr('Newest first', 'Plus récentes');
  static String get playsSortOldest => tr('Oldest first', 'Plus anciennes');
  static String get playsSortLongest => tr('Longest', 'Plus longues');
  static String get playsSortHighestScore => tr('Highest score', 'Plus haut score');
  static String get playsSortGame => tr('Game name', 'Nom du jeu');
  static String get playStatsFilterMonthAll => tr('All months', 'Tous les mois');
  static String get playersSortMostPlays => tr('Most plays', 'Plus de parties');
  static String get playsPageOverallStatsTimePeriodThisMonth => tr('This month', 'Ce mois-ci');
  static String get playsPageOverallStatsTimePeriodThisYear => tr('This year', 'Cette année');
  static String get playsPageOverallStatsTimePeriodAllTime => tr('All time', 'Depuis toujours');

  static String get playStatsFilterPlayersTextFormat => tr('%s players', '%s joueurs');

  static String get suggestionsPageTitle => tr('What to play?', 'À quoi jouer ?');
  static String get suggestionsWho => tr('Who is playing?', 'Qui joue ?');
  static String get suggestionsNoGuests => tr('No guests', 'Sans invités');
  static String get suggestionsGuestsFormat => tr('+ %i guests', '+ %i invités');
  static String get suggestionsAnyTime => tr('Any time', 'Toute durée');
  static String get suggestionsMaxTimeFormat => tr('Up to %s', "Jusqu'à %s");
  static String get suggestionsAnyComplexity => tr('Any complexity', 'Toute complexité');
  static String get suggestionsLight => tr('Light', 'Simple');
  static String get suggestionsMedium => tr('Medium', 'Moyen');
  static String get suggestionsHeavy => tr('Heavy', 'Complexe');
  static String get suggestionsOnlyOwned => tr('Only owned', 'Seulement mes jeux');
  static const suggestionsTab = 'Suggestions';
  static String get suggestionsRandomTab => tr('Random', 'Au hasard');
  static String get suggestionsSortLongestAgo => tr(
        'Not played lately',
        'Pas joués depuis longtemps',
      );
  static String get suggestionsSortLeastPlayed => tr('Least played', 'Les moins joués');
  static String get suggestionsSortShortest => tr('Shortest', 'Plus courts');
  static String get suggestionsSortBestRated => tr('Best rated', 'Mieux notés');
  static String get suggestionsCountFormat => tr('Games that fit: %i', 'Jeux qui conviennent : %i');
  static String get suggestionsNone => tr(
        'No game fits. Try more time or fewer filters.',
        'Aucun jeu ne convient. Essaie avec plus de temps ou moins de filtres.',
      );
  static String get suggestionsMeasuredTimeFormat => tr('%s on average', '%s en moyenne');
  static String get suggestionsBoxTimeFormat => tr('up to %s', "jusqu'à %s");
  static String get suggestionsUnknownTime => tr('unknown time', 'durée inconnue');
  static String get suggestionsNeedsExpansionFormat => tr('With %s', 'Avec %s');
  static String get suggestionsLastPlayedFormat => tr(
        '%s together, last %s',
        '%s ensemble, dernière %s',
      );
  static String get suggestionsNobodyPlayed => tr('New for everyone', 'Nouveau pour tous');
  static String get suggestionsNeverTogetherFormat => tr(
        'Never together, known by %s',
        'Jamais ensemble, connu de %s',
      );

  static String get reviewPageTitle => tr('Recap', 'Récap');
  static String get reviewEveryone => tr('Everyone', 'Tout le monde');
  static String get reviewNothingPlayed => tr(
        'Nothing was played in this period.',
        'Aucune partie sur cette période.',
      );
  static String get reviewShare => tr('Share', 'Partager');
  static String get reviewShareFailedFormat => tr(
        'The picture could not be shared: %s',
        "L'image n'a pas pu être partagée : %s",
      );
  static String get reviewPreviousFormat => tr('%i: %s', '%i : %s');
  static String get reviewNewGames => tr('New games', 'Nouveaux jeux');
  static String get reviewWinStreak => tr('Wins in a row', "Victoires d'affilée");
  static String get reviewDays => tr('Days with a game', 'Jours avec une partie');
  static String get reviewPlayers => tr('Players', 'Joueurs');
  static String get reviewHighlights => tr('Highlights', 'Temps forts');
  static String get reviewWinFormat => tr('%i win', '%i victoire');
  static String get reviewWinsFormat => tr('%i wins', '%i victoires');

  static String get reviewRecords => tr('Own records beaten', 'Records personnels battus');
  static String get reviewDiscovered => tr('Discovered', 'Découvertes');
  static String get reviewBusiestDay => tr('Busiest day', 'Jour le plus chargé');
  static String get reviewLongestPlay => tr('Longest play', 'Partie la plus longue');
  static String get reviewAndMoreFormat => tr('%s and %i more', '%s et %i de plus');

  static String get communityPageTitle => tr('Community', 'Communauté');
  static String get communityIntro => tr(
        'Create an account to join your friends, see the games you all own and plan the next one.',
        'Crée un compte pour retrouver tes amis, voir les jeux que vous possédez et prévoir la prochaine partie.',
      );
  static const communityEmail = 'Email';
  static String get communityPassword => tr(
        'Password (8 characters or more)',
        'Mot de passe (8 caractères ou plus)',
      );
  static String get communitySignIn => tr('Sign in', 'Se connecter');
  static String get communitySignUp => tr('Create an account', 'Créer un compte');
  static String get communityHaveAccount => tr('I already have an account', "J'ai déjà un compte");
  static String get communityNoAccount => tr(
        "I don't have an account yet",
        "Je n'ai pas encore de compte",
      );
  static String get communityPasswordWarning => tr(
        'Use an email you can read: a forgotten password is replaced with a code sent there.',
        'Utilise un email que tu peux lire : si tu oublies ton mot de passe, un code y est envoyé pour le changer.',
      );
  static String get communityUsername => tr('Username', "Nom d'utilisateur");
  static String get communityUsernameHint => tr(
        'Your friends will find you by this name. 3 to 20 characters: letters, digits, dots and underscores.',
        'Tes amis te trouvent avec ce nom. 3 à 20 caractères : lettres sans accent, chiffres, points et tirets bas.',
      );
  static String get communitySave => tr('Save', 'Enregistrer');
  static String get communityAccount => tr('Account', 'Compte');
  static String get communityForgotPassword => tr('Forgot your password?', 'Mot de passe oublié ?');
  static String get passwordResetTitle => tr('New password', 'Nouveau mot de passe');
  static String get passwordResetIntro => tr(
        'You get an email with a code. Type it here to choose a new password.',
        'Tu reçois un email avec un code. Tape-le ici pour choisir un nouveau mot de passe.',
      );
  static String get passwordResetSend => tr('Send the code', 'Envoyer le code');
  static String get passwordResetHaveCode => tr('I already have a code', "J'ai déjà un code");
  static String get passwordResetSendAgain => tr('Send another code', 'Envoyer un autre code');
  static String get passwordResetSent => tr(
        'If this email has an account, a code is on its way. Also look in the spam folder.',
        'Si cet email a un compte, un code est en route. Regarde aussi dans les spams.',
      );
  static String get passwordResetCode => tr('Code from the email', 'Code reçu par email');
  static String get passwordResetNeedsEmail => tr(
        'Type your email first.',
        "Tape d'abord ton email.",
      );
  static String get passwordResetNeedsCode => tr(
        'Type the code from the email.',
        'Tape le code reçu par email.',
      );
  static String get passwordResetSave => tr('Change the password', 'Changer le mot de passe');
  static String get communityChangePassword => tr('Change the password', 'Changer le mot de passe');
  static String get communityNewPassword => tr('New password', 'Nouveau mot de passe');
  static String get communityPasswordChanged => tr(
        'The password is changed.',
        'Le mot de passe est changé.',
      );
  static String get communitySignOut => tr('Sign out', 'Se déconnecter');
  static String get communityDeleteAccount => tr('Delete the account', 'Supprimer le compte');
  static String get communityDeleteAccountWarning => tr(
        'Your account, your shared games and the tables you host will be deleted from the server for good. Everything on this phone stays.',
        'Ton compte, tes jeux partagés et les tables que tu organises seront supprimés du serveur pour de bon. Tout ce qui est sur ce téléphone reste.',
      );
  static const communityInvitations = 'Invitations';
  static String get communityInvitedByFormat => tr('invited by %s', 'invitation de %s');
  static String get communityFriendRequest => tr('wants to be your friend', 'veut devenir ton ami');
  static String get communityAccept => tr('Accept', 'Accepter');
  static String get communityDecline => tr('Decline', 'Refuser');
  static String get communityMyTables => tr('My next tables', 'Mes prochaines tables');
  static String get communityOpenTables => tr('Seats to take', 'Places à prendre');
  static String get communityMine => tr('My communities', 'Mes communautés');
  static String get communityCreate => tr('Create a community', 'Créer une communauté');
  static String get communityName => tr('Name', 'Nom');
  static String get communityJoin => tr('Join with a code', 'Rejoindre avec un code');
  static String get communityCode => tr('Invitation code', "Code d'invitation");
  static String get communityCodeHint => tr(
        'Whoever has this code can join the community. Only you see it, as its owner.',
        'Toute personne qui a ce code peut rejoindre la communauté. Toi seul le vois, en tant que propriétaire.',
      );
  static String get communitySharingNotice => tr(
        'Members see your username, the games you own and the plays that members log with you, with names, photos, notes and expansions. You can stop sharing them at any time.',
        "Les membres voient ton nom d'utilisateur, tes jeux et les parties que des membres notent avec toi, avec les noms, les photos, les notes et les extensions. Tu peux arrêter de les partager à tout moment.",
      );
  static String get communityFriends => tr('Friends', 'Amis');
  static String get communityAddFriend => tr('Add a friend', 'Ajouter un ami');
  static String get communityFriendsHint => tr(
        'Tap a friend to invite them to one of your communities.',
        "Touche un ami pour l'inviter dans une de tes communautés.",
      );
  static String get communityInviteToFormat => tr('Invite to %s', 'Inviter dans %s');
  static String get communityInviteSentFormat => tr(
        '%s got an invitation.',
        '%s a reçu une invitation.',
      );
  static String get communityRemoveFriend => tr('Remove from my friends', 'Retirer de mes amis');
  static String get communityFriendPending => tr('waiting for an answer', 'réponse en attente');
  static String get communityRemoveFriendFormat => tr(
        'Remove %s from your friends?',
        'Retirer %s de tes amis ?',
      );
  static String get communityRemove => tr('Remove', 'Retirer');
  static String get communityRetry => tr('Try again', 'Réessayer');

  static const communityTables = 'Tables';
  static String get communityGames => tr('Games', 'Jeux');
  static const gamesLayoutPhotos = 'Photos';
  static String get gamesLayoutSmallPhotos => tr('Small photos', 'Petites photos');
  static String get gamesLayoutList => tr('No photos', 'Sans photos');
  static const communityPhotos = 'Photos';
  static const communityGuides = 'Guides';
  static String get communityMembers => tr('Members', 'Membres');

  static const newsTitle = 'Notifications';
  static String get newsHint => tr(
        'Checked every 15 minutes or so while the app is closed.',
        "Vérifiées environ toutes les 15 minutes quand l'app est fermée.",
      );
  static String get newsDelayed => tr(
        'Notifications may come hours late',
        'Les notifications peuvent arriver avec des heures de retard',
      );
  static String get newsDelayedHint => tr(
        'Tap and allow the app to run in the background.',
        "Touche ici et autorise l'app à tourner en arrière-plan.",
      );
  static String get newsOn => tr('On', 'Activées');
  static String get newsOff => tr('Off', 'Désactivées');
  static String get newsNewTables => tr('New tables', 'Nouvelles tables');
  static String get newsFriendRequest => tr('Friend request', "Demande d'ami");
  static String get newsNewFriend => tr('New friend', 'Nouvel ami');
  static String get newsNewFriendFormat => tr(
        '%s accepted your request',
        '%s a accepté ta demande',
      );
  static String get newsCommunityInvite => tr(
        'Invitation to a community',
        'Invitation dans une communauté',
      );
  static String get newsTableInviteFormat => tr('%s invites you to play', "%s t'invite à jouer");
  static String get newsNewTableFormat => tr('New table in %s', 'Nouvelle table dans %s');
  static String get newsTableCancelled => tr('Table cancelled', 'Table annulée');
  static String get newsTableChanged => tr('Table changed', 'Table modifiée');
  static String get newsVoteDate => tr(
        'Vote for the date of a table',
        "Vote pour la date d'une table",
      );
  static String get newsVoteGame => tr(
        'Vote for the game of a table',
        "Vote pour le jeu d'une table",
      );
  static String get newsVoteDateDone => tr(
        'Everybody voted for the date',
        'Tout le monde a voté pour la date',
      );
  static String get newsVoteGameDone => tr(
        'Everybody voted for the game',
        'Tout le monde a voté pour le jeu',
      );
  static String get newsTableRemoved => tr(
        'You are not at this table anymore',
        "Tu n'es plus à cette table",
      );
  static String get newsTableSeat => tr(
        'A seat is free, you are in',
        "Une place s'est libérée, tu en es",
      );
  static String get newsReminder => tr('You play soon', 'Tu joues bientôt');
  static String get newsGuestJoinedFormat => tr('%s takes part', '%s participe');
  static String get newsGuestWaitingFormat => tr(
        '%s is on the waiting list',
        "%s est sur liste d'attente",
      );
  static String get newsGuestDeclinedFormat => tr('%s is not coming', '%s ne vient pas');

  static String get memberStats => tr('Statistics', 'Statistiques');
  static String get memberMyStats => tr('My statistics', 'Mes statistiques');
  static String get memberStatsIntro => tr(
        'Link the members to your players. Your plays with them then appear in their statistics, for all members. Players who are not members are never named.',
        'Lie les membres à tes joueurs. Tes parties avec eux apparaissent alors dans leurs statistiques, pour tous les membres. Les joueurs qui ne sont pas membres ne sont jamais nommés.',
      );
  static String get memberStatsHint => tr(
        'From the plays that the members share with each other.',
        "D'après les parties que les membres partagent entre eux.",
      );
  static String get memberStatsEmpty => tr(
        'No shared plays yet. Someone who logs plays with this member has to link them to a player, in the members of the community.',
        "Aucune partie partagée pour l'instant. Une personne qui note des parties avec ce membre doit le lier à un joueur, dans les membres de la communauté.",
      );
  static String get sharingTitleFormat => tr(
        'What can %s see of your plays?',
        'Que peut voir %s de tes parties ?',
      );
  static String get sharingText => tr(
        'Your plays make the statistics, the rankings and the crowns of the community. Only its members see them, with the names and photos of everybody at the table, your notes and the expansions.',
        'Tes parties font les statistiques, les classements et les couronnes de la communauté. Seuls ses membres les voient, avec les noms et photos de tous les joueurs, tes notes et les extensions.',
      );
  static String get sharingChange => tr(
        'You can change this at any time: open the community, then the wheel at the top.',
        "Tu peux changer d'avis à tout moment : ouvre la communauté, puis la roue en haut.",
      );
  static String get sharingMyPlays => tr('My plays', 'Mes parties');
  static String get sharingAll => tr('All my plays', 'Toutes mes parties');
  static String get sharingAllHint => tr(
        'Also solo, with family or other friends. Your full statistics.',
        "Aussi en solo, en famille ou avec d'autres amis. Tes statistiques complètes.",
      );
  static String get sharingMembers => tr('Only plays with members', 'Seulement avec des membres');
  static String get sharingMembersHint => tr(
        'The games that you play with somebody from the community.',
        "Les parties que tu joues avec quelqu'un de la communauté.",
      );
  static String get sharingNothing => tr('Nothing', 'Rien');
  static String get sharingNothingHint => tr(
        'You are not in the statistics and win no crowns here.',
        "Tu n'es pas dans les statistiques et ne gagnes aucune couronne ici.",
      );
  static String get setupTitleMe => tr(
        'Your plays do not count yet',
        'Tes parties ne comptent pas encore',
      );
  static String get setupTitleOthers => tr(
        'Some plays do not count yet',
        'Certaines parties ne comptent pas encore',
      );
  static String get setupText => tr(
        'The app has to know who is who on this phone. Then your plays count for the statistics, the rankings and the crowns.',
        "L'app doit savoir qui est qui sur ce téléphone. Tes parties comptent ensuite pour les statistiques, les classements et les couronnes.",
      );
  static String get setupMe => tr('Which player are you?', 'Quel joueur es-tu ?');
  static String get setupMeHint => tr(
        'Your plays only count once the app knows who you are.',
        "Tes parties ne comptent que si l'app sait qui tu es.",
      );
  static String get setupOthersFormat => tr(
        'Link the members you play with (%i)',
        'Lie les membres avec qui tu joues (%i)',
      );
  static String get setupOthersHint => tr(
        'So that your games together count for them too.',
        'Pour que vos parties ensemble comptent aussi pour eux.',
      );
  static String get setupHide => tr('Not now', 'Pas maintenant');
  static String get setupItIsFormat => tr('I am %s', 'Je suis %s');
  static String get setupPick => tr('I have another name here', "J'ai un autre nom ici");
  static String get setupCreateFormat => tr('Add me as %s', "M'ajouter en tant que %s");
  static String get setupLater => tr('Later', 'Plus tard');
  static String get memberNotLinked => tr('not linked to a player', 'pas lié à un joueur');
  static String get memberWhoIsWho => tr('Who is who?', 'Qui est qui ?');
  static String get filtersTitle => tr('Filters', 'Filtres');
  static String get communitySettings => tr('Community settings', 'Réglages de la communauté');
  static String get communityShareTitle => tr('What I share', 'Ce que je partage');
  static String get communityHeaderFormat => tr(
        'Members: %i  ·  Games: %i  ·  Crowns: %i',
        'Membres : %i  ·  Jeux : %i  ·  Couronnes : %i',
      );
  static const communityStats = 'Stats';
  static String get communityStatsNone => tr(
        'No plays here yet. Log a game with another member, and it appears here.',
        "Aucune partie ici pour l'instant. Note une partie avec un autre membre et elle apparaîtra ici.",
      );
  static String get communityStatsNotShared => tr(
        'Your own plays are not shared here. You can change that in the community settings, behind the wheel at the top.',
        'Tes parties ne sont pas partagées ici. Tu peux le changer dans les réglages de la communauté, avec la roue en haut.',
      );
  static String get communityStatsPlayers => tr('Players', 'Joueurs');
  static String get communityStatsRanking => tr('Ranking', 'Classement');
  static String get communityStatsMostPlayed => tr('Most played', 'Les plus joués');
  static String get communityStatsRivalries => tr('Rivalries', 'Rivalités');
  static String get communityStatsMostPlayedDuel => tr(
        'Most plays together',
        'Le plus de parties ensemble',
      );
  static String get communityStatsClosestDuel => tr('Closest duel', 'Duel le plus serré');
  static String get communityStatsDuelFormat => tr('%s vs %s', '%s contre %s');
  static String get communityStatsActivity => tr('Activity', 'Activité');
  static String get communityStatsMostActive => tr('Plays the most', 'Joue le plus');
  static String get communityStatsFavouriteDay => tr('Favourite day', 'Jour préféré');
  static String get communityStatsBusiestDay => tr('Busiest day', 'Jour le plus chargé');
  static const communityStatsRecords = 'Records';
  static String get communityStatsStreak => tr(
        'Longest winning streak',
        'Plus longue série de victoires',
      );
  static String get communityStatsStreakFormat => tr('%i wins', '%i victoires');
  static String get communityStatsLongest => tr('Longest play', 'Partie la plus longue');
  static String get communityStatsBestScores => tr('Best scores', 'Meilleurs scores');
  static String get communityStatsSearchScores => tr(
        'Search for a game or a player',
        'Chercher un jeu ou un joueur',
      );
  static String get communityStatsSortPlayer => tr('Player', 'Joueur');
  static String get communityStatsShowAll => tr('Show all', 'Tout afficher');
  static String get communityStatsShowLess => tr('Show less', 'Afficher moins');
  static String get memberStatsPlaysFormat => tr('%i shared plays', '%i parties partagées');
  static String get championFormat => tr('%s is the one to beat', '%s est à battre');
  static const championWinRateFormat = '%s %i%%';
  static String get communityTabMine => tr('My communities', 'Mes communautés');
  static String get communityTabFriends => tr('My friends', 'Mes amis');
  static String get communityMembersFormat => tr('%i members', '%i membres');
  static String get communityOneMember => tr('1 member', '1 membre');
  static String get communityNone => tr(
        'You are in no community yet. Send your username to the friend who told you about the app: they invite you, and you accept it here.',
        "Tu n'es dans aucune communauté. Envoie ton nom d'utilisateur à la personne qui t'a parlé de l'app : elle t'invite, et tu acceptes ici.",
      );
  static String get communityNoFriends => tr(
        'No friends yet. Add them by their username.',
        "Aucun ami pour l'instant. Ajoute-les avec leur nom d'utilisateur.",
      );
  static String get communitySearchFriends => tr('Search for a friend', 'Chercher un ami');
  static const communityLogo = 'Logo';
  static String get communityAddLogo => tr('Add a logo', 'Ajouter un logo');
  static String get communityChangeLogo => tr('Change the logo', 'Changer le logo');
  static String get communityRemoveLogo => tr('Remove the logo', 'Retirer le logo');
  static String get communityBadPicture => tr(
        'This file is not a picture that can be used.',
        "Ce fichier n'est pas une image utilisable.",
      );
  static String get profileSeenHint => tr(
        'Your friends and communities see this photo and this name.',
        'Tes amis et tes communautés voient cette photo et ce nom.',
      );
  static String get crownsAll => tr('All games', 'Tous les jeux');
  static String get crownsMine => tr('My crowns', 'Mes couronnes');
  static String get crownsToTake => tr('To take', 'À prendre');
  static String get crownsCountFormat => tr('Games: %i, crowns: %i', 'Jeux : %i, couronnes : %i');
  static String get crownsNone => tr(
        'No competitive plays in this community yet.',
        "Aucune partie compétitive dans cette communauté pour l'instant.",
      );
  static String get crownsNoneMine => tr(
        'No crown yet. All kings and queens are in Games, under Crowns.',
        'Pas encore de couronne. Tous les rois et reines sont dans Jeux, sous Couronnes.',
      );
  static String get crownsAllHint => tr(
        'All kings and queens are in Games, under Crowns.',
        'Tous les rois et reines sont dans Jeux, sous Couronnes.',
      );
  static String get crownsJoin => tr(
        'Join a community to see who is the king or queen of each game.',
        'Rejoins une communauté pour voir le roi ou la reine de chaque jeu.',
      );
  static const crownsKingFormat = '%s, %s';
  static String get crownsClosestFormat => tr(
        '%s is the closest: %i wins in a row to go',
        "%s s'en approche : encore %i victoires d'affilée",
      );
  static String get crownsClosestOneFormat => tr(
        '%s is the closest: 1 win to go',
        "%s s'en approche : encore 1 victoire",
      );
  static String get crownsLeaderboard => tr('Kings and queens', 'Rois et reines');
  static String get crownsHint => tr(
        'Tap a game to see its plays.',
        'Touche un jeu pour voir ses parties.',
      );
  static String get crownsAllTime => tr('of all time', 'depuis toujours');
  static String get crownsNoneThisYear => tr(
        'No crown in this year. Choose another year, or all time, to see the other ones.',
        'Aucune couronne cette année-là. Choisis une autre année, ou « Depuis toujours », pour voir les autres.',
      );
  static String get crownsNotPlayedFormat => tr('Not played yet in %i', 'Pas encore joué en %i');
  static String get crownsPreviousFormat => tr('Champion of %i: %s', 'Champion de %i : %s');
  static String get crownsSortName => tr('Name', 'Nom');
  static String get crownsSortWinRate => tr('Win rate', 'Taux de victoire');
  static String get crownsSortClosest => tr('Closest to the crown', 'Proches de la couronne');
  static String get crownsSortPlays => tr('Plays', 'Parties');
  static String get photoStatusNone => tr(
        'No photo yet. Pick one in your profile.',
        'Pas encore de photo. Choisis-en une dans ton profil.',
      );
  static String get photoStatusSent => tr(
        'Your friends can see your photo.',
        'Tes amis voient ta photo.',
      );
  static String get photoStatusUnreadable => tr(
        'This photo cannot be read. Pick another one in your profile.',
        'Cette photo est illisible. Choisis-en une autre dans ton profil.',
      );
  static String get photoStatusFailed => tr(
        'Your photo is not sent yet, there is another try later.',
        "Ta photo n'est pas encore envoyée, l'app réessaiera plus tard.",
      );
  static String get photoStatusServer => tr(
        'Photos and logos are not ready on the server: the latest schema.sql has to be run in Supabase.',
        'Les photos et logos ne sont pas prêts sur le serveur : il faut lancer le dernier schema.sql dans Supabase.',
      );
  static String get gameMyStats => tr('My stats', 'Mes stats');
  static String get gameMyStatsNone => tr(
        'You have not played this game yet.',
        "Tu n'as pas encore joué à ce jeu.",
      );
  static String get gameCompare => tr('Compare with the community', 'Comparer avec la communauté');
  static String get gameCompareNone => tr(
        'Nobody has shared a play of this game yet.',
        "Personne n'a encore partagé de partie de ce jeu.",
      );
  static String get gameCompareHint => tr(
        'Counts the plays shared in the community. Tap somebody to see them.',
        "Compte les parties partagées dans la communauté. Touche quelqu'un pour les voir.",
      );
  static String get gameCompareMineFormat => tr(
        'You are number %i of %i',
        'Tu es numéro %i sur %i',
      );
  static String get gameCompareScoresFormat => tr('Average %s, best %s', 'Moyenne %s, record %s');
  static String get gameCompareSortWinRate => tr('Win rate', 'Taux de victoire');
  static String get gameCompareSortPlays => tr('Most plays', 'Plus de parties');
  static String get gameCompareSortBest => tr('Best score', 'Meilleur score');
  static String get gameCompareSortAverage => tr('Average score', 'Score moyen');
  static String get gameCompareSortName => tr('Name', 'Nom');
  static String get ownersFormat => tr('Owner: %s', 'Propriétaire : %s');
  static String get ownersUnknown => tr('No owner yet', 'Pas encore de propriétaire');
  static String get ownersHint => tr(
        'Hold a game to say whose it is.',
        'Appuie longtemps sur un jeu pour dire à qui il est.',
      );
  static String get ownersMaybeFormat => tr('Maybe %s?', 'Peut-être %s ?');
  static String get ownersProposalsTitle => tr('Is it theirs?', "C'est à eux ?");
  static String get ownersProposalsFormat => tr(
        'Owners to confirm: %i',
        'Propriétaires à confirmer : %i',
      );
  static String get ownersProposalsHint => tr(
        'Your friends share these games in the community.',
        'Tes amis partagent ces jeux dans la communauté.',
      );
  static String get ownersProposalsNone => tr('Nothing left to confirm.', 'Plus rien à confirmer.');
  static String get ownersAcceptAll => tr('Accept all', 'Tout accepter');
  static String get ownersAcceptFormat => tr('Yes, %s has %s', 'Oui, %s a %s');
  static String get ownersRefuseFormat => tr('No, %s does not have %s', "Non, %s n'a pas %s");
  static String get ownersFromCommunity => tr(
        'Shares it in the community',
        'Partagé dans la communauté',
      );
  static String get ownersAnyone => tr('All owners', 'Tous les propriétaires');
  static String get ownersPick => tr('Whose game is it?', 'À qui est ce jeu ?');
  static String get ownersYou => tr('You', 'Toi');
  static String get ownersTapToChange => tr('Tap to change.', 'Touche pour changer.');
  static String get ownersTapToAdd => tr('Tap to say who has it.', "Touche pour dire qui l'a.");
  static String get ownersByGame => tr('All together', 'Tous ensemble');
  static String get ownersByFriend => tr('By friend', 'Par ami');
  static const ownersGroupFormat = '%s (%i)';
  static String get tableBringFormat => tr('Can bring it: %s', "Peut l'apporter : %s");
  static String get tableAlsoFormat => tr('Also has it: %s', "L'a aussi : %s");
  static String get tableVotersFormat => tr('Voted for by %s', 'Votes de %s');
  static String get tableNobodyBrings => tr(
        'Nobody at the table has it yet',
        "Personne à la table ne l'a pour l'instant",
      );
  static String get tableOwnersFormat => tr('Who has it: %s', "Qui l'a : %s");
  static String get tableNoOwners => tr(
        'Nobody is known to have this game',
        'On ne connaît personne qui a ce jeu',
      );
  static const collectionTab = 'Collection';
  static String get collectionHint => tr(
        'What you noted, and what they share in your communities.',
        'Ce que tu as noté, et ce que cette personne partage dans tes communautés.',
      );
  static String get collectionEmpty => tr(
        'Nothing yet. Open a game to say that they have it, scan their shelf, or join a community where they show their games.',
        "Rien pour l'instant. Ouvre un jeu pour dire que cette personne l'a, scanne son étagère, ou rejoins une communauté où elle montre ses jeux.",
      );
  static String get collectionCountFormat => tr(
        'Games: %i, you both have: %i',
        'Jeux : %i, en commun : %i',
      );
  static String get collectionAll => tr('All games', 'Tous les jeux');
  static String get collectionCommon => tr('You both have', 'En commun');
  static String get collectionOnlyTheirs => tr("You don't have", "Que tu n'as pas");
  static String get collectionYouToo => tr('You have it too', "Tu l'as aussi");
  static String get collectionSortName => tr('Name', 'Nom');
  static String get collectionSortPlayers => tr('Most players', 'Plus de joueurs');
  static String get collectionSortShortest => tr('Shortest', 'Plus courts');
  static String get collectionSortLongest => tr('Longest', 'Plus longs');
  static String get ownersNoPlayers => tr(
        'Add your friends in All players first.',
        "Ajoute d'abord tes amis dans Joueurs.",
      );
  static String get championCrowns => tr('Crowns', 'Couronnes');
  static String get championOneCrown => tr('1 crown', '1 couronne');
  static String get championCrownsFormat => tr('%i crowns', '%i couronnes');
  static String get championAnyone => tr('Any champion', 'Tous les champions');
  static String get championNobody => tr('Crown to take', 'Couronne à prendre');
  static String get championHint => tr(
        'The crown of a game goes to whoever wins more than 60% of at least 3 plays with other members. All crowns start again on January 1st, the ones of former years stay in the history.',
        "La couronne d'un jeu va à qui gagne plus de 60 % d'au moins 3 parties avec d'autres membres. Toutes les couronnes repartent à zéro le 1er janvier, celles des années passées restent dans l'historique.",
      );
  static String get memberWhoAmI => tr('Link yourself to a player', 'Te lier à un joueur');
  static String get memberWhoIsFormat => tr('Link %s to a player', 'Lier %s à un joueur');
  static String get memberIsItFormat => tr('Is it %s?', "C'est %s ?");
  static String get memberConfirmFormat => tr(
        'Is your player %s the member %s? All your plays together will be shared with the community.',
        'Ton joueur %s est-il le membre %s ? Toutes vos parties ensemble seront partagées avec la communauté.',
      );
  static String get memberPickPlayer => tr(
        'Link to a player of this phone',
        'Lier à un joueur de ce téléphone',
      );
  static String get memberForgetPlayer => tr('Unlink from the player', 'Délier du joueur');
  static String get memberOnThisPhoneFormat => tr('%s on this phone', '%s sur ce téléphone');

  static String get mediaSortNewest => tr('Newest first', 'Plus récents');
  static String get mediaSortOldest => tr('Oldest first', 'Plus anciens');
  static String get mediaSortGame => tr('By game', 'Par jeu');

  static String get shelfPageTitle => tr('Scan my shelf', 'Scanner mon étagère');
  static String get shelfKeyTitle => tr('One thing first', "Une chose d'abord");
  static String get shelfKeyBody => tr(
        'Gemini, the AI of Google, reads the names on your photos. It is free with a key of your own, which stays on this phone. It is not the same as the BGG key.',
        "Gemini, l'IA de Google, lit les noms sur tes photos. C'est gratuit avec ta propre clé, qui reste sur ce téléphone. Ce n'est pas la même que la clé BGG.",
      );
  static String get shelfKeyGet => tr('Get a free key', 'Obtenir une clé gratuite');
  static String get shelfKeyGetHint => tr(
        'Sign in with Google, tap "Create API key" and copy it. No payment card is needed.',
        "Connecte-toi avec Google, touche « Create API key » et copie-la. Aucune carte bancaire n'est demandée.",
      );
  static String get shelfKeyLabel => tr('Paste the key here', 'Colle la clé ici');
  static String get shelfKeyChecking => tr('Checking the key...', 'Vérification de la clé...');
  static String get shelfKeyRemove => tr('Remove my Gemini key', 'Retirer ma clé Gemini');
  static String get shelfPrivacy => tr(
        'Google may keep the photos and use them to improve its products. Only show the shelf, no people or papers.',
        "Google peut garder les photos et s'en servir pour améliorer ses produits. Montre seulement l'étagère, sans personnes ni papiers.",
      );
  static String get shelfPhotos => tr('Photos of the shelf', "Photos de l'étagère");
  static String get shelfPhotosHint => tr(
        'Stand right in front of it, with enough light. Several photos from close by work better than a single one.',
        "Mets-toi juste en face, avec assez de lumière. Plusieurs photos de près marchent mieux qu'une seule.",
      );
  static String get shelfRead => tr('Find the missing games', 'Trouver les jeux manquants');
  static String get shelfReading => tr('Reading...', 'Lecture...');
  static String get shelfReadingFormat => tr(
        'Reading photo %i of %i...',
        'Lecture de la photo %i sur %i...',
      );
  static String get shelfStayHere => tr(
        'This can take up to 3 minutes per photo. Keep the app open until it is done.',
        "Cela peut prendre jusqu'à 3 minutes par photo. Garde l'app ouverte jusqu'à la fin.",
      );
  static String get shelfFailedTitle => tr('It did not work', "Ça n'a pas marché");
  static String get shelfDoneTitle => tr('Done', 'Terminé');
  static String get shelfSummaryFormat => tr(
        'Read: %i. Missing: %i. Already there: %i.',
        'Lus : %i. Manquants : %i. Déjà là : %i.',
      );
  static String get shelfErrorUnexpected => tr('Something went wrong', 'Un problème est survenu');
  static String get shelfLookingUpFormat => tr(
        'Looking up game %i of %i...',
        'Recherche du jeu %i sur %i...',
      );
  static String get shelfNothing => tr(
        'No games found on the photo. Try again from closer by, with more light.',
        'Aucun jeu trouvé sur la photo. Réessaie de plus près, avec plus de lumière.',
      );
  static String get shelfWhose => tr('Whose games are these?', 'À qui sont ces jeux ?');
  static String get shelfMine => tr('Mine', 'À moi');
  static String get shelfFriends => tr("A friend's", 'À un ami');
  static String get shelfPickFriend => tr('Which friend?', 'Quel ami ?');
  static String get shelfPlaceMine => tr('my games', 'mes jeux');
  static String get shelfPlaceFriends => tr('Friends Games', "Jeux d'amis");
  static String get shelfPlaceFriendFormat => tr('the games of %s', 'les jeux de %s');
  static String get shelfMissingFormat => tr('Not in %s', 'Absents : %s');
  static String get shelfMissingHint => tr(
        'Tick the ones to add. Tap a game when it is the wrong one or another edition.',
        "Coche ceux à ajouter. Touche un jeu si ce n'est pas le bon ou si c'est une autre édition.",
      );
  static String get shelfNothingMissing => tr(
        'All games that were recognised are in your list.',
        'Tous les jeux reconnus sont dans ta liste.',
      );
  static String get shelfPickAll => tr('Tick all', 'Tout cocher');
  static String get shelfPickNone => tr('Tick none', 'Tout décocher');
  static String get shelfUnknown => tr('Not found on BGG', 'Introuvables sur BGG');
  static String get shelfUnknownHint => tr(
        'Tap a name to correct it and search again.',
        'Touche un nom pour le corriger et relancer la recherche.',
      );
  static String get shelfOwnedFormat => tr('Already in %s', 'Déjà présents : %s');
  static String get shelfOnlyUnsure => tr('Only unsure', 'Seulement les incertains');
  static String get shelfUnsureFormat => tr('Not sure, read as "%s"', 'Pas sûr, lu « %s »');
  static String get shelfExpansion => tr('expansion', 'extension');
  static String get shelfSortYear => tr('Newest games', 'Plus récents');
  static String get shelfSortUnsure => tr('Unsure first', "Incertains d'abord");
  static String get shelfOtherName => tr('Another name', 'Un autre nom');
  static String get shelfCorrect => tr('Which game is it?', 'Quel jeu est-ce ?');
  static String get shelfCorrectLabel => tr('Name of the game', 'Nom du jeu');
  static String get shelfAddOne => tr('Add 1 game', 'Ajouter 1 jeu');
  static String get shelfAddFormat => tr('Add %i games', 'Ajouter %i jeux');
  static String get shelfAdding => tr('Adding...', 'Ajout...');
  static String get shelfAddedFormat => tr('Added to %s: %i', 'Ajoutés (%s) : %i');
  static String get shelfErrorPhoto => tr(
        'This photo can not be read.',
        'Cette photo est illisible.',
      );
  static String get shelfErrorKey => tr(
        'Google does not accept this key. Copy it again, or create another.',
        "Google n'accepte pas cette clé. Copie-la à nouveau, ou crées-en une autre.",
      );
  static String get shelfErrorCountry => tr(
        'Google does not offer free keys in your country.',
        'Google ne propose pas de clé gratuite dans ton pays.',
      );
  static String get shelfErrorLimit => tr(
        'The free limit of Google is reached. Try again later or tomorrow.',
        'La limite gratuite de Google est atteinte. Réessaie plus tard ou demain.',
      );
  static String get shelfErrorBusy => tr(
        'Gemini is busy. Try again in a few minutes.',
        'Gemini est occupé. Réessaie dans quelques minutes.',
      );
  static String get shelfErrorUnknown => tr(
        'Gemini could not read the photo.',
        "Gemini n'a pas pu lire la photo.",
      );
  static String get shelfErrorBgg => tr(
        'BGG did not answer for all games. Try again in a few minutes.',
        "BGG n'a pas répondu pour tous les jeux. Réessaie dans quelques minutes.",
      );

  static String get photosAdd => tr('Add photos', 'Ajouter des photos');
  static String get photosEmpty => tr('No photos found.', 'Aucune photo trouvée.');
  static String get photosSearchHint => tr('Game, player or caption', 'Jeu, joueur ou légende');
  static String get photosAnyGame => tr('Any game', 'Tous les jeux');
  static String get photosAnyYear => tr('Any year', 'Toutes les années');
  static String get photosAnyMonth => tr('Any month', 'Tous les mois');
  static String get photosAddedByAnyone => tr('Added by anyone', 'Ajoutées par tous');
  static String get photosByFormat => tr('added by %s', 'ajoutée par %s');
  static String get photosStorageFormat => tr(
        'Storage of all communities: %i of %i MB',
        'Stockage de toutes les communautés : %i sur %i Mo',
      );
  static String get photosNotice => tr(
        'All members will see them. A smaller copy is sent, without the place where it was taken. Your originals stay on this phone.',
        'Tous les membres les verront. Une copie plus petite est envoyée, sans le lieu de la prise de vue. Tes originaux restent sur ce téléphone.',
      );
  static String get photosFromGallery => tr('Pick from the gallery', 'Choisir dans la galerie');
  static String get photosFromCamera => tr('Take a photo', 'Prendre une photo');
  static String get photosWhichCommunity => tr('Which community?', 'Quelle communauté ?');
  static String get photosNoCommunity => tr(
        'Join or create a community first.',
        "Rejoins ou crée d'abord une communauté.",
      );
  static String get photosAbout => tr('About the play', 'À propos de la partie');
  static String get photosCaption => tr('Caption', 'Légende');
  static String get photosWho => tr('Who played?', 'Qui a joué ?');
  static String get photosUpload => tr('Send', 'Envoyer');
  static String get photosUploadingFormat => tr('Sending %i of %i', 'Envoi %i sur %i');
  static String get photosDeleteWarning => tr(
        'It disappears for all members.',
        'Elle disparaît pour tous les membres.',
      );
  static String get photosErrorFile => tr(
        'This photo is too large or not a photo.',
        "Ce fichier est trop lourd ou n'est pas une photo.",
      );
  static String get photosErrorAccess => tr(
        'The app may not use the camera or the photos.',
        "L'app n'a pas accès à l'appareil photo ou aux photos.",
      );

  static String get guidesAdd => tr('Add a guide', 'Ajouter un guide');
  static String get guidesEmpty => tr('No guides found.', 'Aucun guide trouvé.');
  static String get guidesHint => tr(
        'Links to videos that explain this game.',
        'Des liens vers des vidéos qui expliquent ce jeu.',
      );
  static String get guidesSearchHint => tr('Game, title or member', 'Jeu, titre ou membre');
  static String get guidesAnyAuthor => tr('Added by anyone', 'Ajoutés par tous');
  static String get guidesAnyLanguage => tr('Any language', 'Toutes les langues');
  static String get guidesNoLanguage => tr('No language', 'Sans langue');
  static String get guidesSortTitle => tr('By title', 'Par titre');
  static String get guidesVideo => tr('Video', 'Vidéo');
  static String get guidesLink => tr(
        'Link, for example to YouTube',
        'Lien, par exemple vers YouTube',
      );
  static String get guidesPaste => tr('Paste', 'Coller');
  static String get guidesTitle => tr('Title', 'Titre');
  static String get guidesWho => tr('Who sees it?', 'Qui le voit ?');
  static String get guidesOnlyMe => tr('Only me', 'Moi seul');
  static String get guidesNeedsLink => tr(
        'Paste the link of the video first.',
        "Colle d'abord le lien de la vidéo.",
      );

  static String get communityNewTable => tr('New table', 'Nouvelle table');
  static String get communityNoTables => tr(
        'No table here yet.',
        "Aucune table ici pour l'instant.",
      );
  static String get communityNoGames => tr('No games found.', 'Aucun jeu trouvé.');
  static String get communitySearchTables => tr('Game, player or place', 'Jeu, joueur ou lieu');
  static String get communitySearchMembers => tr('Search for a member', 'Chercher un membre');
  static String get communityUpcoming => tr('Upcoming', 'À venir');
  static String get communityPast => tr('Past', 'Passées');
  static String get communityFreeSeats => tr('Free seats', 'Places libres');
  static String get communityJoined => tr('I take part', 'Je participe');
  static String get communitySortDate => tr('By date', 'Par date');
  static String get communitySortSeats => tr('Most free seats', 'Plus de places libres');
  static String get communityAnyOwner => tr('Any owner', 'Tous les propriétaires');
  static String get communityNotMine => tr("I don't own", "Que je n'ai pas");
  static String get communityShowExpansions => tr('Show expansions', 'Afficher les extensions');
  static String get communitySortOwners => tr('Most owners', 'Plus de propriétaires');
  static String get communityAnyPlayers => tr('Any players', 'Tous les nombres de joueurs');
  static const communityMinutesFormat = '%i min';
  static String get communityOwner => tr('owner', 'propriétaire');
  static String get communityYou => tr('you', 'toi');
  static String get communityInvited => tr('invited', 'invité');
  static String get communityInviteMember => tr('Invite someone', "Inviter quelqu'un");
  static String get communityInviteFriend => tr('Invite a friend', 'Inviter un ami');
  static String get communityInviteUsername => tr(
        'Invite by username',
        "Inviter par nom d'utilisateur",
      );
  static String get communityCopyCode => tr('Copied', 'Copié');
  static String get communityRenewCode => tr('Get a new code', 'Obtenir un nouveau code');
  static String get communityShareMyGames => tr('Show my games here', 'Montrer mes jeux ici');
  static String get communityRename => tr('Rename', 'Renommer');
  static String get communityLeave => tr('Leave the community', 'Quitter la communauté');
  static String get communityLeaveWarning => tr(
        'The tables you host here will be cancelled.',
        'Les tables que tu organises ici seront annulées.',
      );
  static String get communityDelete => tr('Delete the community', 'Supprimer la communauté');
  static String get communityDeleteWarning => tr(
        'It disappears for all members, with all its tables.',
        'Elle disparaît pour tous les membres, avec toutes ses tables.',
      );
  static String get communityGive => tr('Make owner', 'Rendre propriétaire');
  static String get communityGiveWarningFormat => tr(
        '%s will run the community instead of you.',
        '%s dirigera la communauté à ta place.',
      );
  static String get communityRemoveMember => tr(
        'Remove from the community',
        'Retirer de la communauté',
      );
  static String get communityRemoveMemberWarningFormat => tr(
        '%s will not see anything here anymore. The code changes too.',
        '%s ne verra plus rien ici. Le code change aussi.',
      );
  static String get communityClosed => tr(
        'This community is not available anymore.',
        "Cette communauté n'est plus disponible.",
      );

  static const tableTitle = 'Table';
  static String get tableEditTitle => tr('Change the table', 'Modifier la table');
  static String get tableGame => tr('Game', 'Jeu');
  static String get tablePickGame => tr(
        'Pick from the games of the community',
        'Choisir dans les jeux de la communauté',
      );
  static const tableDate = 'Date';
  static String get tableTime => tr('Time', 'Heure');
  static String get tableSeats => tr('Seats, you included', 'Places, la tienne comprise');
  static String get tableMaxPlayers => tr('Maximum number of players', 'Nombre maximum de joueurs');
  static String get tableMaxPlayersHint => tr(
        'Nobody has set it for this game yet.',
        "Personne ne l'a encore indiqué pour ce jeu.",
      );
  static String get tableMaxPlayersFormat => tr(
        '%i at most for this game',
        '%i au maximum pour ce jeu',
      );
  static String get tableMaxPlayersExpansionFormat => tr(
        '%i at most, with %s (%s)',
        '%i au maximum, avec %s (%s)',
      );
  static String get tableLocation => tr('Place', 'Lieu');
  static const tableNotes = 'Notes';
  static String get tableWho => tr('Who can join?', 'Qui peut venir ?');
  static String get tableOpen => tr('Open', 'Ouverte');
  static String get tableOpenDescription => tr(
        'Any member can take a free seat.',
        'Tout membre peut prendre une place libre.',
      );
  static String get tableClosed => tr('Closed', 'Fermée');
  static String get tableClosedDescription => tr(
        'Everybody sees it, only the invited can join.',
        'Tout le monde la voit, seuls les invités peuvent venir.',
      );
  static String get tableHidden => tr('Hidden', 'Cachée');
  static String get tableHiddenDescription => tr(
        'Only the invited see it and can join.',
        'Seuls les invités la voient et peuvent venir.',
      );
  static String get tableInvite => tr('Invite', 'Inviter');
  static String get tableNeedsGame => tr(
        'Which game is it? Pick one or type its name.',
        'Quel jeu ? Choisis-en un ou tape son nom.',
      );
  static String get tableNeedsFuture => tr(
        'The table has to start in the future.',
        'La table doit commencer dans le futur.',
      );
  static String get tableHostFormat => tr('Hosted by %s', 'Organisée par %s');
  static String get tableSeatsFormat => tr('%i of %i seats taken', '%i places prises sur %i');
  static String get tableFull => tr('full', 'complète');
  static String get tableTapSeat => tr(
        'Tap a free chair to sit down.',
        "Touche une chaise libre pour t'asseoir.",
      );
  static String get tableFreeFormat => tr('%i free', '%i libres');
  static String get tablePlayers => tr('Players', 'Joueurs');
  static String get tableWaiting => tr('Waiting list', "Liste d'attente");
  static String get tableInvitedPlayers => tr('Invited', 'Invités');
  static String get tableDeclined => tr('Not coming', 'Ne viennent pas');
  static String get tableJoin => tr('Take a seat', 'Prendre une place');
  static String get tableWait => tr('Join the waiting list', "M'inscrire sur la liste d'attente");
  static String get tableLeave => tr('Give up my seat', 'Rendre ma place');
  static String get tableDecline => tr("I'm not coming", 'Je ne viens pas');
  static String get tableEdit => tr('Change', 'Modifier');
  static String get tableCancel => tr('Cancel the table', 'Annuler la table');
  static String get tableCancelWarning => tr(
        'All players will see it as cancelled.',
        'Tous les joueurs la verront comme annulée.',
      );
  static String get tableCancelled => tr('Cancelled', 'Annulée');
  static String get tableRemovePlayerFormat => tr(
        'Remove %s from the table?',
        'Retirer %s de la table ?',
      );
  static String get tablePlay => tr('Log this play', 'Noter cette partie');
  static String get tableYes => tr('Yes', 'Oui');
  static String get tableVoteDate => tr('Vote for the date', 'Vote pour la date');
  static String get tableVoteGame => tr('Vote for the game', 'Vote pour le jeu');
  static String get tableVoteHint => tr(
        'Tap everything that suits you, you can pick several.',
        'Touche tout ce qui te convient, tu peux en choisir plusieurs.',
      );
  static String get tableVoteOnlyPlayers => tr(
        'Only the players of this table can vote.',
        'Seuls les joueurs de cette table peuvent voter.',
      );
  static String get tableVoteNobody => tr('No votes yet', "Aucun vote pour l'instant");
  static String get tableVoteDateOpen => tr(
        'Vote for the date is open',
        'Le vote pour la date est ouvert',
      );
  static String get tableVoteGameOpen => tr(
        'Vote for the game is open',
        'Le vote pour le jeu est ouvert',
      );
  static String get tableVoteEnd => tr('Pick the winner', 'Choisir le gagnant');
  static String get tableVoteChange => tr('Change the options', 'Changer les options');
  static String get tableVoteStop => tr('Stop the vote', 'Arrêter le vote');
  static String get tableVoteStopWarning => tr(
        'All votes will be lost. The table stays as it is.',
        'Tous les votes seront perdus. La table reste comme elle est.',
      );
  static String get tableVoteLetVoteDate => tr(
        'Let the players vote for the date',
        'Laisser les joueurs voter pour la date',
      );
  static String get tableVoteLetVoteGame => tr(
        'Let the players vote for the game',
        'Laisser les joueurs voter pour le jeu',
      );
  static String get tableVoteAddDate => tr('Add a date', 'Ajouter une date');
  static String get tableVoteAddGame => tr(
        'Add a game of the community',
        'Ajouter un jeu de la communauté',
      );
  static String get tableVoteAddOtherGame => tr('Add another game', 'Ajouter un autre jeu');
  static String get tableVoteRemoveFormat => tr('Remove %s', 'Retirer %s');
  static String get tableVoteNeedsTwo => tr(
        'A vote needs at least two options.',
        "Un vote a besoin d'au moins deux options.",
      );
  static String get tableVoteAlreadyThere => tr(
        'This is already in the list.',
        "C'est déjà dans la liste.",
      );
  static String get tableProposeGame => tr('Propose another game', 'Proposer un autre jeu');
  static String get tableProposeDate => tr('Propose another date', 'Proposer une autre date');
  static String get tableProposeHint => tr(
        'Everybody can vote for it, and you do so right away.',
        'Tout le monde pourra voter, et ton vote compte tout de suite.',
      );
  static String get tableProposeJoin => tr(
        'Join the table to propose something yourself.',
        'Rejoins la table pour proposer quelque chose toi-même.',
      );
  static String get tableProposedByFormat => tr('Proposed by %s', 'Proposé par %s');
  static String get tableProposedByMe => tr('you', 'toi');
  static String get tableProposedFormat => tr('%s is in the vote.', '%s est dans le vote.');
  static String get newsProposalFormat => tr('%s proposes: %s', '%s propose : %s');
  static String get tableVoteFilter => tr('Vote open', 'Vote ouvert');

  static String get communityErrorOffline => tr(
        'No answer from the server. Check your connection.',
        'Le serveur ne répond pas. Vérifie ta connexion internet.',
      );
  static String get communityErrorUnknown => tr('Something went wrong', 'Un problème est survenu');
  static String get communityErrorSignInAgain => tr('Please sign in again.', 'Reconnecte-toi.');
  static String get communityErrorConfirmEmail => tr(
        'Confirm your email address with the link you received, then sign in.',
        'Confirme ton adresse email avec le lien reçu, puis connecte-toi.',
      );
  static String get communityErrorOutdated => tr(
        'The server is not ready for this yet. The owner has to update it.',
        "Le serveur n'est pas encore prêt pour ça. Son propriétaire doit le mettre à jour.",
      );
  static Map<String, String> get communityErrors => {
    'invalid_credentials': tr(
      'Wrong email or password.',
      'Email ou mot de passe incorrect.',
    ),
    'user_already_exists': tr(
      'There is already an account with this email.',
      'Il existe déjà un compte avec cet email.',
    ),
    'email_exists': tr(
      'There is already an account with this email.',
      'Il existe déjà un compte avec cet email.',
    ),
    'email_address_invalid': tr(
      'This email address is not valid.',
      "Cette adresse email n'est pas valable.",
    ),
    'email_address_not_authorized': tr(
      'The server can not send emails to this address.',
      "Le serveur ne peut pas envoyer d'email à cette adresse.",
    ),
    'email_not_confirmed': communityErrorConfirmEmail,
    'over_email_send_rate_limit': tr(
      'Too many emails were sent. Wait a minute, or an hour if it still fails.',
      "Trop d'emails ont été envoyés. Attends une minute, ou une heure si ça bloque encore.",
    ),
    'otp_expired': tr(
      'This code is wrong or too old. Ask for a new one.',
      'Ce code est faux ou trop ancien. Demandes-en un nouveau.',
    ),
    'over_request_rate_limit': tr(
      'Too many attempts. Try again in a few minutes.',
      "Trop d'essais. Réessaie dans quelques minutes.",
    ),
    'validation_failed': tr(
      'Check the email and the password.',
      "Vérifie l'email et le mot de passe.",
    ),
    'weak_password': tr(
      'This password is too weak.',
      'Ce mot de passe est trop simple.',
    ),
    'same_password': tr(
      'This is already your password.',
      "C'est déjà ton mot de passe.",
    ),
    'signup_disabled': tr(
      'New accounts are closed.',
      'Les nouveaux comptes sont fermés.',
    ),
    'no_profile': tr(
      'Pick a username first.',
      "Choisis d'abord un nom d'utilisateur.",
    ),
    'invalid_username': tr(
      'Use 3 to 20 characters: letters without accents, digits, dots and underscores.',
      '3 à 20 caractères : lettres sans accent, chiffres, points et tirets bas.',
    ),
    'username_taken': tr(
      'Somebody already has this username.',
      "Ce nom d'utilisateur est déjà pris.",
    ),
    'user_not_found': tr(
      'Nobody has this username.',
      "Personne n'a ce nom d'utilisateur.",
    ),
    'that_is_you': tr(
      'This is you.',
      "C'est toi.",
    ),
    'invalid_name': tr(
      'The name needs 2 to 40 characters.',
      'Le nom doit avoir 2 à 40 caractères.',
    ),
    'invalid_picture': tr(
      'This picture cannot be used.',
      'Cette image ne peut pas être utilisée.',
    ),
    'too_many': tr(
      'That is too many.',
      "C'est trop.",
    ),
    'wrong_code': tr(
      'This code does not work. Ask whoever invites you to send it again, or send them your username.',
      "Ce code ne marche pas. Demande à la personne qui t'invite de te le renvoyer, ou envoie-lui ton nom d'utilisateur.",
    ),
    'already_member': tr(
      'Already a member.',
      'Déjà membre.',
    ),
    'no_invite': tr(
      'This invitation is gone.',
      "Cette invitation n'existe plus.",
    ),
    'not_member': tr(
      'You are not a member of this community.',
      "Tu n'es pas membre de cette communauté.",
    ),
    'not_owner': tr(
      'Only the owner can do this.',
      'Seul le propriétaire peut le faire.',
    ),
    'still_owner': tr(
      'You own a community. Make somebody else the owner, or delete it first.',
      "Tu diriges une communauté. Donne-la à quelqu'un d'autre ou supprime-la d'abord.",
    ),
    'not_host': tr(
      'Only the host can do this.',
      "Seul l'organisateur peut le faire.",
    ),
    'host_stays': tr(
      'The host can not leave, but can cancel the table.',
      "L'organisateur ne peut pas partir, mais il peut annuler la table.",
    ),
    'invalid_token': tr(
      'This does not look like a BGG token.',
      'Ça ne ressemble pas à une clé BGG.',
    ),
    'too_few_seats': tr(
      'More players have already joined.',
      'Plus de joueurs sont déjà inscrits.',
    ),
    'invalid_options': tr(
      'These options do not work.',
      'Ces options ne marchent pas.',
    ),
    'option_gone': tr(
      'This vote has changed. Pull down to see the new options.',
      'Ce vote a changé. Tire vers le bas pour voir les nouvelles options.',
    ),
    'too_many_proposals': tr(
      'You can propose three things, and a vote has room for twenty.',
      'Tu peux proposer trois choses, et un vote en contient vingt au maximum.',
    ),
    'option_has_votes': tr(
      'Somebody else has already voted for it.',
      "Quelqu'un d'autre a déjà voté pour ça.",
    ),
    'option_past': tr(
      'This date has passed.',
      'Cette date est passée.',
    ),
    'not_at_table': tr(
      'Only the players of this table can vote.',
      'Seuls les joueurs de cette table peuvent voter.',
    ),
    'PGRST202': communityErrorOutdated,
    'PGRST205': communityErrorOutdated,
    'photos_full': tr(
      'There is no room left for photos. Delete some first.',
      "Il n'y a plus de place pour les photos. Supprimes-en d'abord.",
    ),
    'photo_not_found': tr(
      'This photo is not available anymore.',
      "Cette photo n'est plus disponible.",
    ),
    'guide_not_found': tr(
      'This guide is not available anymore.',
      "Ce guide n'est plus disponible.",
    ),
    'invite_only': tr(
      'Only invited players can join.',
      'Seuls les joueurs invités peuvent venir.',
    ),
    'table_not_found': tr(
      'This table is not available anymore.',
      "Cette table n'est plus disponible.",
    ),
    'table_over': tr(
      'This table is over.',
      'Cette table est terminée.',
    ),
  };

  static String get startAccountTitle => tr('1. Create your account', '1. Crée ton compte');
  static String get startAccount => tr(
        'You need an email, a password and a username. The username is the name that your friends look for to invite you.',
        "Il te faut un email, un mot de passe et un nom d'utilisateur. Ce nom sert à tes amis pour t'inviter.",
      );
  static String get startCommunityTitle => tr(
        '2. Join the community of your friends',
        '2. Rejoins la communauté de tes amis',
      );
  static String get startCommunityNoAccount => tr(
        'Once you have an account, send your username to the friend who told you about the app, or to whoever runs the community. They invite you, and you accept.',
        "Une fois ton compte créé, envoie ton nom d'utilisateur à l'ami qui t'a parlé de l'app, ou à la personne qui dirige la communauté. Elle t'invite, et tu acceptes.",
      );
  static String get startCommunityFormat => tr(
        'Send your username, @%s, to the friend who told you about the app, or to whoever runs the community. They invite you, then you tap "Accept" here. No need to ask for a code or a BGG key.',
        "Envoie ton nom d'utilisateur, @%s, à l'ami qui t'a parlé de l'app, ou à la personne qui dirige la communauté. Elle t'invite, puis tu touches « Accepter » ici. Pas besoin de demander un code ou une clé BGG.",
      );
  static String get startCommunityOther => tr(
        'They sent you an invitation code? Use "Join with a code". None of your friends is here yet? Create your own community.',
        "On t'a envoyé un code d'invitation ? Utilise « Rejoindre avec un code ». Aucun ami ici ? Crée ta propre communauté.",
      );
  static String get startCommunityShort => tr(
        'Send your username to a friend, who invites you',
        "Envoie ton nom d'utilisateur à un ami, qui t'invite",
      );
  static String get startBggTitle => tr('3. BGG access: automatic', '3. Accès BGG : automatique');
  static String get startBggNotSharedTitle =>
      tr('3. BGG access: not shared yet', '3. Accès BGG : pas encore partagé');
  static String get startBggWhy => tr(
        'It lets the app read BoardGameGeek (BGG), the big database of board games.',
        "Il permet à l'app de lire BoardGameGeek (BGG), la grande base de données des jeux de société.",
      );
  static String get startBggLater => tr(
        'You get it by joining the community. Nothing to do.',
        'Tu le reçois en rejoignant la communauté. Rien à faire.',
      );
  static String get startBgg => tr(
        'Your community does not share its key yet. Ask its owner to open Settings > BGG access on their phone and to switch on the community. Then open the community once. You can also add a key of your own here.',
        "Ta communauté ne partage pas encore sa clé. Demande à son propriétaire d'ouvrir Réglages > Accès BGG sur son téléphone et d'activer la communauté. Ouvre ensuite une fois la communauté. Tu peux aussi ajouter ta propre clé ici.",
      );
  static String get startBggShort => tr(
        'Not shared by your community yet: ask its owner',
        'Pas encore partagée par ta communauté : demande à son propriétaire',
      );
  static String get startWithoutTitle => tr(
        'What does not work without the key?',
        "Qu'est-ce qui ne marche pas sans la clé ?",
      );
  static String get startGamesTitle => tr('4. Add your games', '4. Ajoute tes jeux');
  static String get startGamesLater => tr(
        'With the key you can import your BGG collection in one go, or look up your games with their photos. Until then you can create them by hand.',
        "Avec la clé, tu importes ta collection BGG d'un coup, ou tu cherches tes jeux avec leurs photos. En attendant, tu peux les créer à la main.",
      );
  static String get startGames => tr(
        'You have a BGG account? Type your BGG username below and tap "Import". Otherwise look up your games with the search button, or scan your shelf from the menu.',
        'Tu as un compte BGG ? Tape ton pseudo BGG ci-dessous et touche « Importer ». Sinon, cherche tes jeux avec le bouton de recherche, ou scanne ton étagère depuis le menu.',
      );
  static String get usernameSend => tr('Send my username', "Envoyer mon nom d'utilisateur");
  static String get usernameMessageFormat => tr(
        'Can you invite me to your community on TN Dice Companion? My username: %s',
        "Tu peux m'inviter dans ta communauté sur TN Dice Companion ? Mon nom d'utilisateur : %s",
      );
  static String get usernameHowToInvite => tr(
        'To invite somebody: open your community, Members, then "Invite someone" and type their username.',
        "Pour inviter quelqu'un : ouvre ta communauté, Membres, puis « Inviter quelqu'un » et tape son nom d'utilisateur.",
      );
  static String get importNeedsKeyTitle => tr(
        'The BGG key comes first',
        "Il faut d'abord la clé BGG",
      );
  static String get importNeedsKeyNoAccount => tr(
        'Without it the app cannot read BGG, so your collection cannot be imported.\n\nYour community gives it to you: create your account, send your username to the friend who told you about the app, and accept their invitation. Then come back here.',
        "Sans elle, l'app ne peut pas lire BGG et ta collection ne peut pas être importée.\n\nC'est ta communauté qui te la donne : crée ton compte, envoie ton nom d'utilisateur à l'ami qui t'a parlé de l'app, et accepte son invitation. Puis reviens ici.",
      );
  static String get importNeedsKeyNotShared => tr(
        'Without it the app cannot read BGG, so your collection cannot be imported.\n\nYour community does not share it yet. Ask its owner to open Settings > BGG access on their phone and to switch on the community. Then open the community once and come back here.',
        "Sans elle, l'app ne peut pas lire BGG et ta collection ne peut pas être importée.\n\nTa communauté ne la partage pas encore. Demande à son propriétaire d'ouvrir Réglages > Accès BGG sur son téléphone et d'activer la communauté. Ouvre ensuite une fois la communauté et reviens ici.",
      );
  static String get importGoToCommunity => tr('Go to Community', 'Aller à Communauté');
  static String get importFailedTitle => tr('The import did not work', "L'import n'a pas marché");
  static String get importNoUsername => tr(
        'Type your BGG username first.',
        "Tape d'abord ton pseudo BGG.",
      );
  static String get importBggUsernameTitle => tr('BGG username', 'Pseudo BGG');
  static String get importBggUsernameIntro => tr(
        'If you have an account on boardgamegeek.com, type its username to import your collection.',
        "Si tu as un compte sur boardgamegeek.com, tape son nom d'utilisateur pour importer ta collection.",
      );
  static String get importBggUsernameHint => tr('Your BGG username', 'Ton pseudo BGG');
  static String get collectionsEmptyTitle => tr(
        'You have no games yet',
        "Tu n'as pas encore de jeux",
      );
  static String get collectionsEmptyHint => tr(
        'Look up a game with the search button at the bottom right, or import your BGG collection here.',
        'Cherche un jeu avec le bouton de recherche en bas à droite, ou importe ta collection BGG ici.',
      );
  static String get languageTitle => tr('Language', 'Langue');
  static String get settingsRemoveUserTitle => tr(
        'Disconnect from BGG?',
        'Se déconnecter de BGG ?',
      );
  static String get settingsRemoveUserBody => tr(
        'This deletes your imported games and the history of their plays. A backup is made first, you will find it below.',
        "Cela supprime tes jeux importés et l'historique de leurs parties. Une sauvegarde est faite avant, tu la trouveras plus bas.",
      );
  static String get playDetailsRecordedByFormat => tr(
        'Recorded by %s, on whose phone it can be changed.',
        'Notée par %s. Elle ne peut être modifiée que sur son téléphone.',
      );
  static String get playDetailsOtherPlayer => tr('Another player', 'Autre joueur');
  static String get playDetailsWentFirst => tr('Went first', 'A commencé');

  static String get historyImportTitle => tr('Your plays in the community', 'Tes parties dans la communauté');
  static String get historyImportHintFormat => tr(
        '%s with you were recorded by other members and are not on this phone. Add them to see them in your games, your history and your statistics.',
        "%s avec toi ont été notées par d'autres membres et ne sont pas sur ce téléphone. Ajoute-les pour les voir dans tes jeux, ton historique et tes statistiques.",
      );
  static String get historyImportButton => tr('Add to my history', 'Ajouter à mon historique');
  static String get historyImportConfirmFormat => tr(
        '%s will be copied to this phone (games: %i). Plays that you have already noted are left out.',
        '%s vont être copiées sur ce téléphone (jeux : %i). Celles que tu as déjà notées sont ignorées.',
      );
  static String get historyImportPlayersFormat =>
      tr('New players on this phone: %s.', 'Nouveaux joueurs sur ce téléphone : %s.');
  static String get historyImportLimits => tr(
        'Notes and expansions come along. When the one who has recorded a play corrects it, your copy is corrected as well. The notes that you add yourself are kept.',
        "Les notes et les extensions sont copiées aussi. Quand celui qui a noté une partie la corrige, ta copie est corrigée aussi. Les notes que tu ajoutes toi-même sont gardées.",
      );
  static String get historyImportProgressFormat => tr('%s added...', '%s ajoutées...');
  static String get historyImportDoneFormat =>
      tr('%s added to your history.', '%s ajoutées à ton historique.');

  // Notifications
  static const noticesTitle = 'Notifications';
  static String get noticesOpenFormat => tr('Notifications, %i unread', 'Notifications, %i non lues');
  static String get noticesEmpty => tr(
        'Nothing new. Invitations, new tables, votes and updates of the app will show up here.',
        "Rien de nouveau. Les invitations, les nouvelles tables, les votes et les mises à jour de l'app apparaîtront ici.",
      );
  static String get noticesNoResults => tr('No notification found.', 'Aucune notification trouvée.');
  static String get noticesSearch => tr('Search the notifications', 'Chercher une notification');
  static String get noticesAll => tr('All', 'Toutes');
  static String get noticesUnread => tr('Unread', 'Non lues');
  static String get noticesPlays => tr('Plays', 'Parties');
  static String get noticesApp => tr('Updates of the app', "Mises à jour de l'app");
  static String get noticesNewest => tr('Newest first', "Plus récentes d'abord");
  static String get noticesOldest => tr('Oldest first', "Plus anciennes d'abord");
  static String get noticesClear => tr('Delete all', 'Tout supprimer');
  static String get noticesClearText => tr(
        'All notifications disappear from this list. The invitations and tables stay.',
        'Toutes les notifications disparaissent de cette liste. Les invitations et les tables restent.',
      );
  static String get noticesPlaysToImport =>
      tr('Plays for your history', 'Des parties pour ton historique');
  static String get noticesPlaysToImportFormat => tr(
        '%s with you were recorded by other members. Tap to add them.',
        "%s avec toi ont été notées par d'autres membres. Touche ici pour les ajouter.",
      );
  static String get noticesCorrected => tr('Play corrected', 'Partie corrigée');
  static String get noticesCorrectedFormat => tr(
        '%s, %s. %s has corrected it, and so your copy.',
        "%s, %s. %s l'a corrigée, et ta copie aussi.",
      );

  // Updates
  static String get updateTitleFormat => tr('Version %s is available', 'La version %s est disponible');
  static String get updateNoticeText =>
      tr('Tap to update the app.', "Touche ici pour mettre à jour l'app.");
  static String get updateWhatsNew => tr("What's new", 'Les nouveautés');
  static String get updateButtonFormat => tr('Update to %s', 'Mettre à jour vers la %s');
  static String get updateLater => tr('Later', 'Plus tard');
  static String get updateDownloadingFormat =>
      tr('Downloading, %i%% of %s MB', 'Téléchargement, %i%% de %s Mo');
  static String get updateHint => tr(
        "The app closes for a moment, then open it again. Your games, plays and photos stay. If Google Play Protect suggests a scan, tap \"Scan app\".",
        "L'app se ferme un instant, rouvre-la ensuite. Tes jeux, tes parties et tes photos restent. Si Google Play Protect propose une analyse, touche « Analyser l'appli » (Scan app).",
      );
  static String get updateReady => tr(
        "Installing. If Android asks something, agree. The app closes at the end, then open it again.",
        "Installation en cours. Si Android te demande quelque chose, accepte. L'app se ferme à la fin, rouvre-la ensuite.",
      );
  static String get updateInstall => tr('Install', 'Installer');
  static String get updateRetry => tr('Try again', 'Réessayer');
  static String get updateFailed => tr(
        'The download has failed. Check your connection and try again.',
        'Le téléchargement a échoué. Vérifie ta connexion et réessaie.',
      );
  static String get updateNotInstalled => tr(
        'Android could not open the installation. Try again.',
        "Android n'a pas pu ouvrir l'installation. Réessaie.",
      );
  static const patchNotesTitleFormat = 'TN Dice Companion %s';
  static String get patchNotesSubtitle => tr('Patch notes', 'Patch note');
  static String get patchNotesClose => tr("Let's play", "C'est parti");

  // High scores
  static const highScoresTitle = 'High Scores';
  static String get highScoresHint => tr(
        'The record of every game, for everybody or one player',
        'Le record de chaque jeu, pour tous ou pour un joueur',
      );
  static String get highScoresEverybody => tr('All players', 'Tous les joueurs');
  static String get highScoresPhone => tr('This phone', 'Ce téléphone');
  static String get highScoresOnlyRecords => tr('Records held', 'Records détenus');
  static String get highScoresNone => tr('No scores found.', 'Aucun score trouvé.');
  static String get highScoresSortName => tr('Name of the game', 'Nom du jeu');
  static String get highScoresSortNewest => tr('Newest score', 'Score le plus récent');
  static String get highScoresSortPlays => tr('Most played', 'Les plus joués');
  static String get highScoresSortGap => tr('Closest to the record', 'Plus proche du record');
  static String get highScoresGamesFormat => tr('Games: %i', 'Jeux : %i');
  static String get highScoresHeldFormat =>
      tr('Records held: %i of %i', 'Records détenus : %i sur %i');
  static String get highScoresIsRecord => tr('The record', 'Le record');
  static String get highScoresGapFormat =>
      tr('Record %s by %s, %s apart', 'Record %s par %s, écart %s');
  static String get highScoresOnePerPlayer => tr('One per player', 'Un par joueur');
  static String get highScoresTop => tr('Only the top 10', 'Seulement le top 10');
  static String get highScoresAllFormat => tr('All %i scores', 'Les %i scores');
  static String get highScoresPlayersFormat => tr('players: %i', 'joueurs : %i');

  static String get memberNewPlayerFormat => tr('New player: %s', 'Nouveau joueur : %s');

  // Export for Board Game Stats
  static String get bgStatsTitle => tr('Export to BG Stats', 'Exporter vers BG Stats');
  static String get bgStatsWhich => tr('Your BG Stats', 'Ton BG Stats');
  static String get bgStatsEmpty => tr('It is still empty', 'Il est encore vide');
  static String get bgStatsEmptyHint => tr(
        'Every play is sent. Games and players are created.',
        "Toutes les parties sont envoyées. Les jeux et les joueurs sont créés.",
      );
  static String get bgStatsUsed => tr('It already has plays', 'Il a déjà des parties');
  static String get bgStatsUsedHint => tr(
        'The two apps are compared first, so that nothing is there twice.',
        "Les deux applis sont d'abord comparées, pour ne rien avoir en double.",
      );
  static String get bgStatsOnlyMine => tr('Only with me', 'Seulement avec moi');
  static String get bgStatsCountFormat =>
      tr('%s, games: %i, players: %i', '%s, jeux : %i, joueurs : %i');
  static String get bgStatsTestHint => tr(
        'Try it with a few plays first. Import the file in BG Stats, in the settings under "Export, import and backup".',
        "Essaie d'abord avec quelques parties. Importe le fichier dans BG Stats, dans les réglages, sous « Export, import and backup ».",
      );
  static String get bgStatsTestFormat =>
      tr('Try with %i plays', 'Essayer avec %i parties');
  static String get bgStatsShare => tr('Send to BG Stats', 'Envoyer à BG Stats');
  static String get bgStatsSave => tr('Save the file', 'Enregistrer le fichier');
  static String get bgStatsLimitsTitle => tr('What comes along', 'Ce qui est transféré');
  static String get bgStatsLimits => tr(
        'Plays with their date, duration, players, scores, winners, first player, expansions and notes. Photos, crowns, tables and games without plays stay here. Before a later export, make a new backup in BG Stats and pick it here.',
        "Les parties avec leur date, leur durée, les joueurs, les scores, les gagnants, le premier joueur, les extensions et les notes. Les photos, les couronnes, les tables et les jeux jamais joués restent ici. Avant un prochain export, refais une sauvegarde dans BG Stats et choisis-la ici.",
      );

  static String get bgStatsBackupTitle => tr(
        'What BG Stats has already',
        "Ce que BG Stats a déjà",
      );
  static String get bgStatsBackupHint => tr(
        'In BG Stats, open the settings, then "Export, import and backup". Make a backup, save the file on this phone and pick it here. It stays on your phone, and you can go back to it if something goes wrong.',
        "Dans BG Stats, ouvre les réglages, puis « Export, import and backup ». Fais une sauvegarde, enregistre le fichier sur ce téléphone et choisis-le ici. Il reste sur ton téléphone, et tu pourras revenir en arrière avec lui en cas de problème.",
      );
  static String get bgStatsBackupPick => tr(
        'Pick the backup',
        "Choisir la sauvegarde",
      );
  static String get bgStatsBackupPickAnother => tr(
        'Pick another backup',
        "Choisir une autre sauvegarde",
      );
  static String get bgStatsBackupWrong => tr(
        'This is not a backup of BG Stats. Its name ends with .json.',
        "Ce n'est pas une sauvegarde de BG Stats. Son nom finit par .json.",
      );
  static String get bgStatsCheck => tr(
        'Check',
        "Vérifier",
      );
  static String get bgStatsPartPlayers => tr(
        'Players',
        "Joueurs",
      );
  static String get bgStatsPartGames => tr(
        'Games',
        "Jeux",
      );
  static String get bgStatsPartPlays => tr(
        'Plays',
        "Parties",
      );
  static String get bgStatsKnownFormat => tr(
        'recognised: %i, new: %i',
        "reconnus : %i, nouveaux : %i",
      );
  static String get bgStatsToCheckFormat => tr(
        'to check: %i',
        "à vérifier : %i",
      );
  static String get bgStatsExistingFormat => tr(
        'already in BG Stats: %i',
        "déjà dans BG Stats : %i",
      );
  static String get bgStatsLeftOutFormat => tr(
        '%s to send, left out because BG Stats has them: %i',
        "%s à envoyer, laissées de côté car déjà dans BG Stats : %i",
      );
  static String get bgStatsMatchTitle => tr(
        'Who is who',
        "Qui est qui",
      );
  static String get bgStatsIsFormat => tr(
        'In BG Stats: %s',
        "Dans BG Stats : %s",
      );
  static String get bgStatsIsNew => tr(
        'New in BG Stats',
        "Nouveau dans BG Stats",
      );
  static String get bgStatsToCheck => tr(
        'To check',
        "À vérifier",
      );
  static String get bgStatsOnlyOpen => tr(
        'Only new and to check',
        "Seulement nouveaux et à vérifier",
      );
  static String get bgStatsPlayersHint => tr(
        'Tap somebody to say who it is in BG Stats.',
        "Touche quelqu'un pour dire qui c'est dans BG Stats.",
      );
  static String get bgStatsGamesHint => tr(
        'Tap a game to pick the one of BG Stats.',
        "Touche un jeu pour choisir celui de BG Stats.",
      );
  static String get bgStatsPlaysHint => tr(
        'The same game on the same day: these plays are not sent. Tick one if it is another play.',
        "Même jeu, même jour : ces parties ne sont pas envoyées. Coche celle qui est en fait une autre partie.",
      );
  static String get bgStatsPlaysNone => tr(
        'BG Stats has none of your plays.',
        "BG Stats n'a aucune de tes parties.",
      );
  static String get bgStatsSearch => tr(
        'Search',
        "Chercher",
      );
  static String get bgStatsPlayersTitle => tr(
        'Are these players right?',
        "Ces joueurs sont-ils bons ?",
      );
  static String get bgStatsPlayersNewFormat => tr(
        'BG Stats will create: %s.',
        "BG Stats va créer : %s.",
      );
  static String get bgStatsPlayersGuessedFormat => tr(
        'Recognised by their scores: %s.',
        "Reconnus par leurs scores : %s.",
      );
  static String get bgStatsPlayersOk => tr(
        'Yes, continue',
        "Oui, continuer",
      );
  static String get bgStatsPlayersCheck => tr(
        'Check the players',
        "Vérifier les joueurs",
      );

  // Playing with the games of the others, and drawing who starts
  static String get logGameFilterCommunity => tr('Community games', 'Jeux de la communauté');
  static String get logGameOwnersFormat => tr('Owned by %s', 'Chez %s');
  static String get communityPlayGame => tr('Play now', 'Lancer une partie');
  static String get fingerPickerWho => tr('Whose finger is it?', "C'est le doigt de qui ?");

  // Finishing plays, and the plays of a community
  static String get playFinish => tr(
        'Finish the game',
        "Terminer la partie",
      );
  static String get playFinishQuestion => tr(
        'Is the game over?',
        "La partie est finie ?",
      );
  static String get playFinishHint => tr(
        'Until you finish it, it is in no statistics and the community does not see it.',
        "Tant que tu ne la termines pas, elle n'est dans aucune statistique et la communauté ne la voit pas.",
      );
  static String get playFinishYes => tr(
        'Yes, finish it',
        "Oui, la terminer",
      );
  static String get playFinishNo => tr(
        'No, we play on',
        "Non, on joue encore",
      );
  static String get playOpenToFinish => tr(
        'Finish',
        "Terminer",
      );
  static String get playsUnfinishedTitle => tr(
        'Not finished yet',
        "Pas encore terminé",
      );
  static String get playsUnfinishedHint => tr(
        'These plays are running or paused, so they do not count anywhere yet.',
        "Ces parties sont en cours ou en pause, elles ne comptent donc encore nulle part.",
      );
  static String get playsUnfinishedFormat => tr(
        '%s, %s',
        "%s, %s",
      );
  static String get communityPlays => tr(
        'History',
        "Historique",
      );
}
