import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cookwhat/steps.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/youtube.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/rating.dart';
import 'package:cookwhat/auto_refresh.dart';
import 'package:cookwhat/admin/meal_editor.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/utils.dart';
import 'package:cookwhat/matcher.dart';
import 'package:cookwhat/recipe_image.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Map recipe;
  final Set<String> have;
  const RecipeDetailScreen({super.key, required this.recipe, required this.have});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  // Seasoning name -> true (have it) / false (don't). Asked every time,
  // because a student can run out of soy sauce since last time.
  final Map<String, bool> _answers = {};

  // Cooking mode
  late final List<String> _steps = parseSteps('${widget.recipe['steps'] ?? ''}');
  final Set<int> _doneSteps = {};
  final Map<int, _StepTimer> _timers = {}; // step index -> its timer

  Map get _r => widget.recipe;

  // Shopping list items already bought (ticked)
  final Set<String> _bought = {};

  // Ratings & comments
  List<dynamic> _reviews = [];
  bool _reviewsLoading = true;
  int _myRating = 0;
  final _myComment = TextEditingController();
  bool _posting = false;

  late final AutoRefresher _auto;

  @override
  void initState() {
    super.initState();
    _loadReviews();
    _auto = AutoRefresher(
      every: const Duration(seconds: 20),
      refresh: _refreshMeal,
      isVisible: () => isOnTop(this) && !_posting && !_liking,
    );
  }

  /// Background refresh: new photo / name / video / likes from the server, plus reviews.
  /// Steps are not replaced while cooking, so running timers stay on the right step.
  Future<void> _refreshMeal() async {
    final fresh = await api('GET', '/recipes/${_r['id']}') as Map;
    if (!mounted) return;
    setState(() {
      for (final k in ['name', 'image_url', 'video_url', 'cook_minutes', 'difficulty',
          'categories', 'items', 'like_count', 'liked']) {
        if (fresh.containsKey(k)) _r[k] = fresh[k];
      }
    });
    await _loadReviews();
  }

  bool get _anyTimerRunning => _timers.values.any((t) => t.running);

  @override
  void dispose() {
    _auto.dispose();
    _myComment.dispose();
    for (final t in _timers.values) {
      t.ticker?.cancel();
    }
    super.dispose();
  }

  void _startOrPause(int i, Duration d) {
    final t = _timers.putIfAbsent(i, () => _StepTimer(d.inSeconds));
    if (t.running) {
      t.ticker!.cancel();
      t.ticker = null;
    } else {
      if (t.left <= 0) t.left = t.total;
      t.ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => t.left--);
        if (t.left <= 0) {
          t.ticker?.cancel();
          t.ticker = null;
          _ring(i);
        }
      });
    }
    setState(() {});
  }

  void _resetTimer(int i) {
    _timers[i]?.ticker?.cancel();
    setState(() => _timers.remove(i));
  }

  Future<void> _ring(int i) async {
    SystemSound.play(SystemSoundType.alert);
    for (var k = 0; k < 4; k++) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 350));
    }
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('⏰ Step ${i + 1}: time\'s up!'),
        content: Text(_steps[i]),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _doneSteps.add(i));
              Navigator.pop(c);
            },
            child: const Text('Mark step done'),
          ),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('A timer is still running'),
        content: const Text('If you leave this page the timer stops.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Leave')),
          FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stay')),
        ],
      ),
    );
    if (leave == true && mounted) {
      for (final t in _timers.values) {
        t.ticker?.cancel();
      }
      _timers.clear();
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this recipe?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await api('DELETE', '/recipes', body: {'id': _r['id']});
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  /// Admins edit meals with the full meal editor.
  Future<void> _edit() async {
    final ok = await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MealEditor(recipe: _r)),
    );
    if (ok == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final have = widget.have;
    final items = recipeItems(_r);
    final slots = requiredSlots(items);
    final extras = items.where((i) => !i.seasoning && i.isOptional).toList();
    final seasonings = items.where((i) => i.seasoning).toList();
    final cats = ((_r['categories'] as List?) ?? []).map((c) => '$c').toList();
    final isMine = isAdmin; // only admins edit or delete meals

    final buyFood = slots
        .where((s) => !s.any((i) => have.contains(i.name)))
        .map(slotLabel)
        .toList();
    final buySeasoning = seasonings
        .where((s) => _answers[s.name] == false && !s.isOptional && s.substitute == null)
        .map((s) => cap(s.name))
        .toList();
    final unanswered = seasonings.where((s) => !_answers.containsKey(s.name)).length;
    final shopping = [...buyFood, ...buySeasoning];

    return PopScope(
      canPop: !_anyTimerRunning,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
      bottomNavigationBar: _timers.isEmpty ? null : _timerBar(),
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 280,
          backgroundColor: AppColors.cream,
          leading: Padding(
            padding: const EdgeInsets.all(6),
            child: CircleAvatar(
              backgroundColor: Colors.white.withValues(alpha: 0.92),
              child: const BackButton(color: AppColors.brown),
            ),
          ),
          actions: [
            _likeButton(),
            if (isMine) ...[
              _roundButton(Icons.edit_outlined, 'Edit', _edit),
              _roundButton(Icons.delete_outline, 'Delete', _delete),
            ],
            const SizedBox(width: 8),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: recipeImage(_r, width: double.infinity, height: 330),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          sliver: SliverList(
              delegate: SliverChildListDelegate([
          Text('${_r['name']}',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.15)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _infoChip(Icons.timer_outlined, '${_r['cook_minutes']} min'),
            _infoChip(Icons.local_fire_department_outlined, '${_r['difficulty']}'),
            _ratingChip(),
            for (final c in cats) _infoChip(Icons.sell_outlined, c, light: true),
          ]),

          _title('Ingredients'),
          for (final s in slots) _slotRow(s, have),

          if (extras.isNotEmpty) ...[
            _title('Optional extras'),
            Text('Add them if you have them, skip if you don\'t.',
                style: Theme.of(context).textTheme.bodySmall),
            for (final e in extras)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  have.contains(e.name) ? Icons.check_circle : Icons.add_circle_outline,
                  color: have.contains(e.name) ? AppColors.herb : Colors.grey,
                ),
                title: Text(cap(e.name)),
                trailing: Text(have.contains(e.name) ? 'you have it' : 'optional'),
              ),
          ],

          if (seasonings.isNotEmpty) ...[
            _title('Seasoning check'),
            Text('Do you have these right now?',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            for (final s in seasonings) _seasoningRow(s),
          ],

          const SizedBox(height: 16),
          _summary(shopping, unanswered),

          if (youtubeId('${_r['video_url'] ?? ''}') != null) ...[
            _title('Video'),
            YoutubeCard(url: '${_r['video_url']}'),
          ],

          _title('Steps'),
          Text('Tap ⏱ to start a step timer. Tap a step number to tick it off.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          for (var i = 0; i < _steps.length; i++) _stepCard(i),

          _title('Ratings & comments'),
          _reviewsSection(),
        ])),
        ),
      ]),
      ),
    );
  }

  /// ❤️ like / unlike this meal (one per account). Liked meals appear in Favorites.
  bool _liking = false;
  Future<void> _toggleLike() async {
    if (_liking || currentUser == null) return;
    final before = (_r['liked'] == true, (_r['like_count'] as num?)?.toInt() ?? 0);
    setState(() {
      _liking = true;
      _r['liked'] = !before.$1;
      _r['like_count'] = before.$2 + (before.$1 ? -1 : 1);
    });
    try {
      final res = await api('POST', '/recipes/${_r['id']}/like');
      setState(() {
        _r['liked'] = res['liked'];
        _r['like_count'] = res['like_count'];
      });
      _toast(res['liked'] == true ? 'Saved to Favorites ❤️' : 'Removed from Favorites');
    } on ApiError catch (e) {
      setState(() {
        _r['liked'] = before.$1;
        _r['like_count'] = before.$2;
      });
      _toast(e.status == 401 ? 'Please log out and log in again' : e.message);
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  Widget _likeButton() {
    final liked = _r['liked'] == true;
    final count = (_r['like_count'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Material(
        color: Colors.white.withValues(alpha: 0.92),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: _toggleLike,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: liked ? AppColors.tomato : AppColors.brown, size: 22),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Text('$count', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.brown)),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _roundButton(IconData icon, String tip, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: CircleAvatar(
          backgroundColor: Colors.white.withValues(alpha: 0.92),
          child: IconButton(
              tooltip: tip, icon: Icon(icon, color: AppColors.brown), onPressed: onTap),
        ),
      );

  Widget _infoChip(IconData icon, String text, {bool light = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: light ? Colors.white : AppColors.butter,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFEFDDB8)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: const Color(0xFFB45309)),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _ratingChip() {
    final avg = (_r['avg_rating'] as num?)?.toDouble();
    final count = (_r['rating_count'] as num?)?.toInt() ?? 0;
    return _infoChip(Icons.star_rounded,
        avg == null ? 'No ratings yet' : '${avg.toStringAsFixed(1)}  ($count)');
  }

  // ---------------- Ratings & comments ----------------

  Future<void> _loadReviews() async {
    try {
      final list = await api('GET', '/recipes/${_r['id']}/reviews') as List;
      if (!mounted) return;
      final mine = list.cast<Map>().where((v) => v['user_id'] == currentUser?['id']);
      setState(() {
        _reviews = list;
        _reviewsLoading = false;
        if (mine.isNotEmpty && _myRating == 0) {
          _myRating = (mine.first['rating'] as num).toInt();
          _myComment.text = '${mine.first['comment'] ?? ''}';
        }
        // keep the meal's average up to date (Home shows it on the card)
        final ratings = list.map((v) => (v['rating'] as num).toDouble()).toList();
        _r['rating_count'] = ratings.length;
        _r['avg_rating'] = ratings.isEmpty
            ? null
            : double.parse((ratings.reduce((a, b) => a + b) / ratings.length).toStringAsFixed(1));
      });
    } on ApiError {
      if (mounted) setState(() => _reviewsLoading = false);
    }
  }

  Future<void> _postReview() async {
    if (_myRating == 0) return _toast('Tap the stars to rate first');
    setState(() => _posting = true);
    try {
      await api('POST', '/recipes/${_r['id']}/reviews',
          body: {'rating': _myRating, 'comment': _myComment.text.trim()});
      _toast('Thanks for your review!');
      if (mounted) FocusScope.of(context).unfocus();
      await _loadReviews();
    } on ApiError catch (e) {
      _toast(e.status == 401 ? 'Please log out and log in again' : e.message);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _deleteReview(Map v) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this review?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await api('DELETE', '/reviews/${v['id']}');
      if (v['user_id'] == currentUser?['id']) {
        _myRating = 0;
        _myComment.clear();
      }
      await _loadReviews();
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Widget _reviewsSection() {
    final avg = (_r['avg_rating'] as num?)?.toDouble();
    final count = (_r['rating_count'] as num?)?.toInt() ?? 0;
    final hasMine = _reviews.any((v) => v['user_id'] == currentUser?['id']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // summary
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Text(avg == null ? '–' : avg.toStringAsFixed(1),
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
            const SizedBox(width: 14),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stars(avg ?? 0, size: 22),
              const SizedBox(height: 2),
              Text(count == 0 ? 'Be the first to rate it!' : '$count rating${count == 1 ? '' : 's'}'),
            ]),
          ]),
        ),
      ),
      // your review
      if (currentUser != null)
        Card(
          color: AppColors.butter,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(hasMine ? 'Your review' : 'Cooked it? Rate it!',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              StarPicker(value: _myRating, onChanged: (v) => setState(() => _myRating = v)),
              const SizedBox(height: 10),
              TextField(
                controller: _myComment,
                maxLines: 3,
                minLines: 2,
                maxLength: 1000,
                decoration: const InputDecoration(
                  hintText: 'Tell others how it went, tips, changes… (optional)',
                ),
              ),
              Row(children: [
                if (hasMine)
                  TextButton(
                    onPressed: () => _deleteReview(
                        _reviews.firstWhere((v) => v['user_id'] == currentUser?['id'])),
                    child: const Text('Remove my rating'),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _posting ? null : _postReview,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(hasMine ? 'Update' : 'Post review'),
                ),
              ]),
            ]),
          ),
        ),
      const SizedBox(height: 6),
      if (_reviewsLoading)
        const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
      else
        for (final v in _reviews.cast<Map>()) _reviewTile(v),
      const SizedBox(height: 24),
    ]);
  }

  Widget _reviewTile(Map v) {
    final mine = v['user_id'] == currentUser?['id'];
    final author = '${v['author'] ?? 'Someone'}';
    final date = '${v['updated_at'] ?? v['created_at'] ?? ''}';
    final comment = '${v['comment'] ?? ''}'.trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: mine ? AppColors.yellow : AppColors.butter,
            child: Text(author.isEmpty ? '?' : author[0].toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.brown)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(mine ? '$author (you)' : author,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 8),
                Text(date.length >= 10 ? date.substring(0, 10) : date,
                    style: Theme.of(context).textTheme.bodySmall),
              ]),
              const SizedBox(height: 2),
              Stars((v['rating'] as num).toDouble(), size: 16),
              if (comment.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(comment, style: const TextStyle(height: 1.4)),
              ],
            ]),
          ),
          if (mine || isAdmin)
            IconButton(
              tooltip: 'Delete review',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _deleteReview(v),
            ),
        ]),
      ),
    );
  }

  Widget _stepCard(int i) {
    final text = _steps[i];
    final d = stepDuration(text);
    final t = _timers[i];
    final done = _doneSteps.contains(i);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: done ? scheme.surfaceContainerHighest : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => setState(() => done ? _doneSteps.remove(i) : _doneSteps.add(i)),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: done ? AppColors.herb : scheme.primaryContainer,
              child: done
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    color: done ? scheme.onSurfaceVariant : null,
                    decoration: done ? TextDecoration.lineThrough : null,
                  )),
              if (d != null) ...[
                const SizedBox(height: 8),
                Row(children: [
                  t == null
                      ? OutlinedButton.icon(
                          onPressed: () => _startOrPause(i, d),
                          icon: const Icon(Icons.timer_outlined, size: 18),
                          label: Text(shortDuration(d)),
                        )
                      : FilledButton.icon(
                          onPressed: () => _startOrPause(i, d),
                          icon: Icon(t.running ? Icons.pause : Icons.play_arrow, size: 18),
                          label: Text(t.left <= 0 ? 'Done!' : clock(t.left)),
                        ),
                  if (t != null)
                    IconButton(
                      tooltip: 'Reset timer',
                      onPressed: () => _resetTimer(i),
                      icon: const Icon(Icons.restart_alt),
                    ),
                ]),
                if (t != null && t.total > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: LinearProgressIndicator(value: 1 - t.left / t.total),
                  ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  /// Bar at the bottom so running timers stay visible while scrolling.
  Widget _timerBar() {
    final entries = _timers.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return SafeArea(
      child: Material(
        elevation: 8,
        color: Theme.of(context).colorScheme.primaryContainer,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            const Icon(Icons.timer, size: 20),
            const SizedBox(width: 8),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: Icon(e.value.running ? Icons.pause : Icons.play_arrow, size: 18),
                  label: Text('Step ${e.key + 1}  '
                      '${e.value.left <= 0 ? 'done' : clock(e.value.left)}'),
                  onPressed: () =>
                      _startOrPause(e.key, Duration(seconds: e.value.total)),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      );

  Widget _slotRow(List<RecipeItem> slot, Set<String> have) {
    final has = slot.any((i) => have.contains(i.name));
    final isMain = slot.any((i) => i.isMain);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        has ? Icons.check_circle : Icons.shopping_cart_outlined,
        color: has ? AppColors.herb : AppColors.tomato,
      ),
      title: Text(slotLabel(slot),
          style: TextStyle(fontWeight: isMain ? FontWeight.bold : null)),
      subtitle: Text([
        if (isMain) 'main ingredient',
        if (slot.length > 1) 'any one of these',
      ].join(' • ')),
      trailing: has ? null : const Text('need to buy'),
    );
  }

  Widget _seasoningRow(RecipeItem s) {
    final answer = _answers[s.name];
    final String hint;
    if (s.isOptional) {
      hint = 'Optional, you can skip it';
    } else if (s.substitute != null) {
      hint = 'Needed, or use ${s.substitute}';
    } else {
      hint = 'Needed';
    }

    String? note;
    Color? noteColor;
    if (answer == false) {
      if (s.isOptional) {
        note = 'No problem, just skip it.';
        noteColor = AppColors.herb;
      } else if (s.substitute != null) {
        note = 'Use ${s.substitute} instead.';
        noteColor = const Color(0xFF1E6FB8);
      } else {
        note = 'You need this, added to your shopping list.';
        noteColor = AppColors.tomato;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cap(s.name), style: const TextStyle(fontSize: 16)),
                Text(hint, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            ChoiceChip(
              label: const Text('Yes'),
              selected: answer == true,
              onSelected: (_) => setState(() => _answers[s.name] = true),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('No'),
              selected: answer == false,
              onSelected: (_) => setState(() => _answers[s.name] = false),
            ),
          ]),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(note, style: TextStyle(color: noteColor)),
            ),
        ],
      ),
    );
  }

  Widget _summary(List<String> shopping, int unanswered) {
    if (shopping.isNotEmpty) {
      return Card(
        color: AppColors.butter,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('🛒 Shopping list',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Tick items as you buy them', style: TextStyle(fontSize: 12)),
            for (final s in shopping)
              Row(children: [
                Checkbox(
                  value: _bought.contains(s),
                  onChanged: (v) => setState(() => v == true ? _bought.add(s) : _bought.remove(s)),
                ),
                Expanded(
                  child: Text(s,
                      style: TextStyle(
                        decoration: _bought.contains(s) ? TextDecoration.lineThrough : null,
                        color: _bought.contains(s) ? Colors.grey : null,
                      )),
                ),
              ]),
            if (shopping.isNotEmpty && shopping.every(_bought.contains))
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('✅ Got everything, time to cook!',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            if (unanswered > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Answer the seasoning check to finish the list.',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
          ]),
        ),
      );
    }
    if (unanswered > 0) {
      return Text('Answer the seasoning check to see if you can cook this now.',
          style: Theme.of(context).textTheme.bodyMedium);
    }
    return Card(
      color: const Color(0xFFE6F4E1),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Text('✅ You\'re ready to cook!',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class _StepTimer {
  final int total; // seconds
  int left;
  Timer? ticker;
  _StepTimer(this.total) : left = total;
  bool get running => ticker != null;
}
