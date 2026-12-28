import '../models/community/community_models.dart';
import 'community_client.dart';

/// Loads planned tables together with what their players vote for.
extension CommunityTables on CommunityClient {
  Future<List<Json>> selectTables(Map<String, String> query) async {
    final tables = await select('game_tables', {
      ...query,
      'order': 'starts_at',
      'select': '*,community:communities(name),'
          'players:table_players(user_id,status,profile:profiles(*))',
    });
    final now = DateTime.now();
    final upcomingIds = [
      for (final table in tables)
        if (!GameTable.fromJson(table).isOver(now)) table['id'] as String,
    ];
    if (upcomingIds.isEmpty) {
      return tables;
    }

    final options = await _selectOptions(upcomingIds);
    return [
      for (final table in tables)
        {
          ...table,
          'options': [
            for (final option in options)
              if (option['table_id'] == table['id']) option,
          ],
        },
    ];
  }

  Future<List<Json>> _selectOptions(List<String> tableIds) async {
    try {
      return await select('table_options', {
        'table_id': 'in.(${tableIds.join(',')})',
        'order': 'starts_at,game_name',
        'select': '*,votes:table_votes(user_id,profile:profiles(*))',
      });
    } on CommunityException catch (e) {
      if (e.isServerOutdated) {
        return const [];
      }
      rethrow;
    }
  }
}
