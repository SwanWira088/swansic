import 'package:flutter_test/flutter_test.dart';
import 'package:swansic/updates.dart';
import 'package:swansic/global_search.dart';
void main(){
  test('semantic release ordering',(){expect(newerVersion('V0.3.0','0.2.0'),isTrue);expect(newerVersion('v0.10.0','0.2.0'),isTrue);expect(newerVersion('v0.2.0','0.2.0'),isFalse);expect(newerVersion('v0.1.9','0.2.0'),isFalse);expect(newerVersion('v0.3.0-beta','0.2.0'),isFalse);});
  test('repository validation',(){expect(normalizeRepo('https://github.com/owner/swansic.git'),'owner/swansic');expect(normalizeRepo('https://example.com/owner/swansic'),isNull);expect(normalizeRepo('../swansic'),isNull);});
  test('external search encoding',(){expect(providerSearch('YouTube Music','lagu & artis').queryParameters['q'],'lagu & artis');expect(providerSearch('Spotify','lagu & artis').host,'open.spotify.com');expect(providerSearch('Apple Music','lagu',country:'ID').path,'/id/search');});
}
