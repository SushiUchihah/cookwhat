import 'package:flutter_test/flutter_test.dart';
import 'package:cookwhat/youtube.dart';

void main() {
  test('reads the video id from YouTube links', () {
    expect(youtubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
    expect(youtubeId('https://youtu.be/dQw4w9WgXcQ?si=abc'), 'dQw4w9WgXcQ');
    expect(youtubeId('https://m.youtube.com/watch?feature=share&v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
    expect(youtubeId('https://youtube.com/shorts/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
    expect(youtubeId('  https://www.youtube.com/embed/dQw4w9WgXcQ  '), 'dQw4w9WgXcQ');
  });

  test('rejects links that are not YouTube videos', () {
    expect(youtubeId(''), isNull);
    expect(youtubeId('https://vimeo.com/123456'), isNull);
    expect(youtubeId('https://www.youtube.com/@somechannel'), isNull);
    expect(youtubeId('youtube'), isNull);
  });
}
