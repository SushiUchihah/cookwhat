List<String> parseSteps(String? text) => (text ?? '')
    .split(RegExp(r'\r?\n'))
    .map((s) => s.replaceFirst(RegExp(r'^\s*\d+[.)]\s*'), '').trim())
    .where((s) => s.isNotEmpty)
    .toList();

final _time = RegExp(
  r'(\d+(?:\.\d+)?)(?:\s*(?:-|–|to)\s*\d+(?:\.\d+)?)?\s*(hours?|hrs?|minutes?|mins?|seconds?|secs?)\b',
  caseSensitive: false,
);

Duration? stepDuration(String step) {
  final m = _time.firstMatch(step);
  if (m == null) return null;
  final n = double.parse(m.group(1)!);
  final unit = m.group(2)!.toLowerCase();
  final seconds = unit.startsWith('h')
      ? n * 3600
      : unit.startsWith('m')
          ? n * 60
          : n;
  return seconds <= 0 ? null : Duration(seconds: seconds.round());
}

String clock(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

String shortDuration(Duration d) {
  final s = d.inSeconds;
  if (s < 60) return '$s sec';
  if (s % 3600 == 0) return '${s ~/ 3600} h';
  return s % 60 == 0 ? '${s ~/ 60} min' : clock(s);
}
