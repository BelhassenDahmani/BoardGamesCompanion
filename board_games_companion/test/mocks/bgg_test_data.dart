import 'package:board_games_companion/services/bgg_sync_service.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';

import 'temporary_file_service.dart';

class FakeBggTokenService extends BggTokenService {
  FakeBggTokenService() : super(TemporaryFileService());

  @override
  bool get hasToken => true;

  @override
  Map<String, String> get headers => {'authorization': 'Bearer test'};
}

BggSyncService bggSyncService(String playsXml, {String ownedXml = '<items totalitems="0"/>'}) =>
    BggSyncService(FakeBggTokenService())
      ..delayBetweenRequests = Duration.zero
      ..client = MockClient((request) async => Response(
            request.url.path.endsWith('collection') ? ownedXml : playsXml,
            200,
            headers: {'content-type': 'text/xml; charset=utf-8'},
          ));

/// Plays of blake_bgg: one with Alex and two without.
const friendPlaysXml = '''
<?xml version="1.0" encoding="utf-8"?>
<plays username="blake_bgg" userid="1" total="3" page="1">
  <play id="1" date="2020-05-01" quantity="1" length="90" incomplete="0" nowinstats="0" location="">
    <item name="Brass" objecttype="thing" objectid="224517"/>
    <players>
      <player username="blake_bgg" userid="1" name="Blake L." score="120" win="0"/>
      <player username="alex_bgg" userid="2" name="A." score="131" win="1"/>
    </players>
  </play>
  <play id="2" date="2020-05-02" quantity="2" length="60" incomplete="0" nowinstats="0" location="">
    <item name="Pandemic" objecttype="thing" objectid="30549"/>
    <players>
      <player username="blake_bgg" userid="1" name="Blake" score="" win="1"/>
      <player username="" userid="0" name="Dana" score="" win="1"/>
    </players>
  </play>
  <play id="3" date="2020-05-03" quantity="1" length="0" incomplete="0" nowinstats="0" location="">
    <item name="Azul" objecttype="thing" objectid="230802"/>
    <players>
      <player username="blake_bgg" userid="1" name="Blake" score="" win="1"/>
      <player username="" userid="0" name="Dana" score="" win="0"/>
    </players>
  </play>
</plays>''';
