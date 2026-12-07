import 'package:flutter_test/flutter_test.dart';
import 'package:swansic/music.dart';
import 'package:swansic/global_search.dart';
import 'package:swansic/updates.dart';

void main(){
  test('Audius legacy library remains readable',(){
    final t=Track.fromJson({'id':'abc','title':'Song','artist':'Artist','duration':120});
    expect(t.provider,'Audius');expect(t.audioUri.host,'api.audius.co');
  });
  test('Jamendo source roundtrips and restricts hosts',(){
    const t=Track(id:'jamendo-42',title:'Track',artist:'Artist',art:'',seconds:42,genre:'',provider:'Jamendo',media:'https://prod-1.storage.jamendo.com/stream/track/42/mp32/',license:'http://creativecommons.org/licenses/by/3.0/');
    expect(Track.fromJson(t.toJson()).audioUri,t.audioUri);expect(t.licenseUri!.scheme,'https');
    final bad=Track.fromJson({...t.toJson(),'media':'https://jamendo.com.example.invalid/audio'});
    expect(()=>bad.audioUri,throwsFormatException);
  });
  test('Video URLs do not accept lookalike domains',(){
    expect(youtubeId('https://music.youtube.com/watch?v=dQw4w9WgXcQ'),'dQw4w9WgXcQ');
    expect(youtubeId('https://youtu.be/dQw4w9WgXcQ'),'dQw4w9WgXcQ');
    expect(youtubeId('https://youtube.com.example.invalid/watch?v=dQw4w9WgXcQ'),isNull);
  });
  test('Release version progresses from old builds',(){
    expect(newerVersion('v0.4.0','0.3.0'),isTrue);
    expect(newerVersion('V0.0.4','0.3.0'),isFalse);
  });
}
