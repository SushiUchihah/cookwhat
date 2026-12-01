import 'package:flutter_test/flutter_test.dart';
import 'package:cookwhat/posts/post_widgets.dart';

void main() {
  test('finds hashtags, including Thai with tone marks', () {
    final tags = hashtagPattern
        .allMatches('Dinner! #Egg #fried_rice #ไข่ email@test.com #5min')
        .map((m) => m.group(0))
        .toList();
    expect(tags, ['#Egg', '#fried_rice', '#ไข่', '#5min']);
  });

  test('time ago', () {
    final now = DateTime.now().toUtc();
    expect(timeAgo(now.toIso8601String()), 'just now');
    expect(timeAgo(now.subtract(const Duration(minutes: 5)).toIso8601String()), '5 min ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)).toIso8601String()), '3 h ago');
    expect(timeAgo(now.subtract(const Duration(days: 2)).toIso8601String()), '2 d ago');
    expect(timeAgo(null), '');
  });
}
