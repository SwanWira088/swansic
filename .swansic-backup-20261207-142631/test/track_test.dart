import 'package:flutter_test/flutter_test.dart';
import 'package:swansic/music.dart';

void main() {
  test('Audius metadata decodes and survives local storage', () {
    final t = Track.fromJson({
      'id': 'example',
      'title': 'Example',
      'user': {'name': 'Artist'},
      'duration': 120.0,
      'artwork': {'480x480': 'https://example.com/art.jpg'},
    });
    expect(t.artist, 'Artist');
    expect(t.seconds, 120);
    expect(Track.fromJson(t.toJson()).art, t.art);
  });
  test('Search URI safely encodes query', () {
    expect(
      audiusUri('tracks/search', {
        'query': 'lo fi & jazz',
      }).queryParameters['query'],
      'lo fi & jazz',
    );
  });
}
