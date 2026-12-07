
import 'package:flutter_test/flutter_test.dart';
import 'package:swansic/updates.dart';
import 'package:swansic/global_search.dart';

void main() {
  test('Semantic release ordering', () {
    expect(newerVersion('v0.4.0', '0.3.0'), isTrue);
    expect(newerVersion('v0.10.0', '0.4.0'), isTrue);
    expect(newerVersion('v0.4.0', '0.4.0'), isFalse);
    expect(newerVersion('v0.3.0', '0.4.0'), isFalse);
    expect(newerVersion('v0.5.0-beta', '0.4.0'), isFalse);
  });

  test('Repository validation', () {
    expect(
      normalizeRepo('https://github.com/SwanWira088/swansic.git'),
      'SwanWira088/swansic',
    );

    expect(normalizeRepo('https://example.com/swansic'), isNull);
    expect(normalizeRepo('../swansic'), isNull);
  });

  test('YouTube video URL validation', () {
    expect(
      youtubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );

    expect(
      youtubeId('https://youtu.be/dQw4w9WgXcQ'),
      'dQw4w9WgXcQ',
    );

    expect(
      youtubeId('https://example.com/watch?v=dQw4w9WgXcQ'),
      isNull,
    );
  });
}
