import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cookwhat/config.dart';
import 'package:cookwhat/utils.dart';
import 'package:cookwhat/matcher.dart';
import 'package:cookwhat/recipe_detail_screen.dart';
import 'package:cookwhat/meal_card.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/auto_refresh.dart';
import 'package:cookwhat/api.dart';

class HomeScreen extends StatefulWidget {
  /// Opens Explore showing posts tagged with these ingredients (#egg, #mama…)
  final void Function(List<String> tags)? onSeePosts;
  const HomeScreen({super.key, this.onSeePosts});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Things students usually have from a convenience store
  static const _quickPicks = [
    'egg',
    'instant noodles',
    'rice',
    'bread',
    'sausage',
    'tuna',
    'chicken',
    'pork',
    'cheese',
    'tomato',
    'potato',
    'morning glory',
  ];
  static final _separators = RegExp(r'[,،、;]');

  List<dynamic> _recipes = [];
  List<dynamic> _foods = []; // ingredients a student can type (no seasonings)
  Map<String, Set<String>> _family =
      {}; // chicken breast <-> chicken, see buildFamilies
  List<String> _categories = [];
  final Set<String> _have = {};
  final _search = TextEditingController();
  final _focus = FocusNode();
  // Quick add panel. It is NOT tied to "search box has focus" at the moment of the tap:
  // in a web browser any tap on the page first drops the focus, which used to hide the
  // chips before the tap landed (quick add did nothing). Now it opens with the search box,
  // stays open while chips are tapped, and closes with "Done" or when the list is scrolled.
  bool _helpOpen = false;
  bool _chipTapped = false;
  DateTime _closedAt = DateTime(2000); // when "Done" was tapped
  bool _loading = true;
  String? _error;
  late final AutoRefresher _auto;

  // How many Explore posts use the student's ingredients (shown as a small link, not a list)
  int _communityCount = 0;
  String _communityKey = '';

  // Filters (behind the filter button)
  String _category = 'All';
  bool _nothingToBuy = false;
  int? _maxMinutes; // null = any time
  String _sort = 'best'; // see _sorts

  static const _sorts = {
    'best': 'Best match',
    'ready': 'Ready to cook',
    'easy': 'Easiest',
    'quick': 'Quickest',
    'rating': 'Top rated',
  };

  int get _activeFilters =>
      (_category != 'All' ? 1 : 0) +
      (_nothingToBuy ? 1 : 0) +
      (_maxMinutes != null ? 1 : 0) +
      (_sort != 'best' ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _auto = AutoRefresher(
      every: const Duration(seconds: 30),
      refresh: () => _load(silent: true),
      isVisible: () => isOnTop(this) && !_loading,
    );
    _focus.addListener(() {
      if (_focus.hasFocus) {
        // don't reopen right after "Done" (the browser may hand the focus straight back)
        if (DateTime.now().difference(_closedAt).inMilliseconds > 800) {
          setState(() => _helpOpen = true);
        }
      } else {
        // wait a moment: if the focus was lost because a chip was tapped, stay open
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          if (!_focus.hasFocus && !_chipTapped) {
            setState(() => _helpOpen = false);
          }
          _chipTapped = false;
        });
      }
    });
    _load();
  }

  @override
  void dispose() {
    _auto.dispose();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// [silent] = background refresh: no spinner, and keep the old data if it fails.
  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await Future.wait(
        [
          http.get(
            Uri.parse('$baseUrl/recipes?source=system'),
            headers: authHeaders(json: false),
          ),
          http.get(Uri.parse('$baseUrl/ingredients')),
          http.get(Uri.parse('$baseUrl/categories')),
        ].map((f) => f.timeout(const Duration(seconds: 15))),
      );
      if (r.any((x) => x.statusCode != 200)) throw Exception('server error');
      setState(() {
        _recipes = json.decode(r[0].body);
        _foods = (json.decode(r[1].body) as List)
            .where((i) => i['is_staple'] == 0)
            .toList();
        _family = buildFamilies(_foods);
        _categories = (json.decode(r[2].body) as List)
            .map((c) => '${c['name']}')
            .toList();
        _loading = false;
        _error = null;
        if (silent) _communityKey = ''; // also refresh "From the community"
      });
    } catch (e) {
      if (silent || !mounted) return;
      setState(() {
        _error = 'Cannot load data. Is the server running?';
        _loading = false;
      });
    }
  }

  // ---------- Search ----------

  /// Ingredients matching a typed word (name or other names like "mama").
  List<String> _matches(String text) {
    final q = text.trim().toLowerCase();
    if (q.isEmpty) return [];
    final hits = <String>[];
    for (final i in _foods) {
      final name = '${i['name']}';
      if (_have.contains(name)) continue;
      final words = [name, ...'${i['aliases'] ?? ''}'.split(',')];
      if (words.any((w) => w.trim().isNotEmpty && w.contains(q))) {
        hits.add(name);
      }
    }
    hits.sort((a, b) {
      final c = (a.startsWith(q) ? 0 : 1).compareTo(b.startsWith(q) ? 0 : 1);
      return c != 0 ? c : a.length.compareTo(b.length);
    });
    return hits.take(8).toList();
  }

  /// Best ingredient for one typed word: exact name or other name first, else the top suggestion.
  String? _bestMatch(String term) {
    final q = term.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final i in _foods) {
      final words = ['${i['name']}', ...'${i['aliases'] ?? ''}'.split(',')];
      if (words.any((w) => w.trim() == q)) return '${i['name']}';
    }
    final hits = _matches(q);
    return hits.isEmpty ? null : hits.first;
  }

  void _add(String name) => setState(() {
    _have.add(name);
    _search.clear();
  });

  /// Handles typed lists like "chicken, egg, mushroom".
  /// Every finished word (before a comma) becomes a chip; with [all] the last word too.
  void _addTyped({bool all = false}) {
    final parts = _search.text.split(_separators);
    final rest = all ? '' : parts.removeLast();
    final notFound = <String>[];
    for (final p in parts) {
      if (p.trim().isEmpty) continue;
      final m = _bestMatch(p);
      m == null ? notFound.add(p.trim()) : _have.add(m);
    }
    setState(() => _search.text = rest.trimLeft());
    if (notFound.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Not in our list yet: ${notFound.join(', ')}')),
      );
    }
  }

  // ---------- Filters ----------

  bool _inCategory(Map r) =>
      _category == 'All' ||
      ((r['categories'] as List?) ?? []).contains(_category);

  bool _inTime(Map r) =>
      _maxMinutes == null || ((r['cook_minutes'] ?? 0) as num) <= _maxMinutes!;

  void _openFilters() {
    _focus.unfocus();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void update(VoidCallback f) {
            setState(f);
            setSheet(() {});
          }

          final label = Theme.of(ctx).textTheme.titleSmall;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Filters',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _activeFilters == 0
                            ? null
                            : () => update(() {
                                _category = 'All';
                                _nothingToBuy = false;
                                _maxMinutes = null;
                                _sort = 'best';
                              }),
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Sort by', style: label),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final e in _sorts.entries)
                        ChoiceChip(
                          label: Text(e.value),
                          selected: _sort == e.key,
                          onSelected: (_) => update(() => _sort = e.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Category', style: label),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final c in ['All', ..._categories])
                        ChoiceChip(
                          label: Text(c),
                          selected: _category == c,
                          onSelected: (_) => update(() => _category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Cooking time', style: label),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final t in const [null, 10, 15, 20])
                        ChoiceChip(
                          label: Text(t == null ? 'Any' : '≤ $t min'),
                          selected: _maxMinutes == t,
                          onSelected: (_) => update(() => _maxMinutes = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Nothing to buy'),
                    subtitle: const Text(
                      'Only meals I can cook with what I have',
                    ),
                    value: _nothingToBuy,
                    onChanged: (v) => update(() => _nothingToBuy = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Show meals'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }

    _refreshCommunity();
    return RefreshIndicator(
      onRefresh: _load,
      child: NotificationListener<ScrollStartNotification>(
        // scrolling the meals closes the quick add panel
        onNotification: (n) {
          if (n.dragDetails != null && _helpOpen && _search.text.isEmpty) {
            setState(() => _helpOpen = false);
          }
          return false;
        },
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _banner(),
            if (_helpOpen || _search.text.isNotEmpty) _searchHelp(),
            if (_have.isNotEmpty) _kitchenRow(),
            if (_activeFilters > 0) _activeFilterRow(),
            if (_have.isNotEmpty &&
                _communityCount > 0 &&
                widget.onSeePosts != null)
              _communityLink(),
            const SizedBox(height: 12),
            ..._results(),
          ],
        ),
      ),
    );
  }

  /// Sunny greeting banner with the search bar inside.
  Widget _banner() {
    final name = '${currentUser?['fname'] ?? ''}'.trim();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.sunrise,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40F59E0B),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name.isEmpty ? 'Hi there 👋' : 'Hi, $name 👋',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.brown,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            "What's in your kitchen today?",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.brown,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          _searchBar(),
        ],
      ),
    );
  }

  Widget _searchBar() => Row(
    children: [
      Expanded(
        child: TextField(
          controller: _search,
          focusNode: _focus,
          onChanged: (text) =>
              text.contains(_separators) ? _addTyped() : setState(() {}),
          onSubmitted: (_) => _addTyped(all: true),
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: 'What do you have? egg, mama…',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _search.clear()),
                  ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Badge(
        isLabelVisible: _activeFilters > 0,
        label: Text('$_activeFilters'),
        child: IconButton.filledTonal(
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.brown,
            minimumSize: const Size(52, 52),
          ),
          iconSize: 26,
          tooltip: 'Filters',
          onPressed: _openFilters,
          icon: const Icon(Icons.tune),
        ),
      ),
    ],
  );

  /// While typing: suggestions. While the box is focused but empty: quick add.
  Widget _searchHelp() {
    final typing = _search.text.trim().isNotEmpty;
    final foodNames = _foods.map((i) => '${i['name']}').toSet();
    final items = typing
        ? _matches(_search.text)
        : _quickPicks
              .where((n) => foodNames.contains(n) && !_have.contains(n))
              .toList();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  typing
                      ? (items.isEmpty ? 'No ingredient found' : 'Tap to add')
                      : 'Quick add  ·  tip: type several, separated by commas',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              if (!typing)
                TextButton(
                  onPressed: () {
                    _closedAt = DateTime.now();
                    _focus.unfocus();
                    setState(() => _helpOpen = false);
                  },
                  child: const Text('Done'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final s in items)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(cap(s)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _chipTapped = true; // keep the panel open for more taps
                    _add(s);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// One compact, scrollable line of what the student has.
  /// What the student has: one line that scrolls sideways (swipe or drag),
  /// with "Clear" pinned on the right so it never slides off the screen.
  Widget _kitchenRow() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final h in _have)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InputChip(
                      label: Text(cap(h)),
                      selected: true,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onDeleted: () => setState(() => _have.remove(h)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _have.clear()),
          child: Text('Clear (${_have.length})'),
        ),
      ],
    ),
  );

  /// Small removable chips so hidden filters never surprise the student.
  Widget _activeFilterRow() => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Wrap(
      spacing: 6,
      children: [
        if (_category != 'All') _filterChip(_category, () => _category = 'All'),
        if (_maxMinutes != null)
          _filterChip('≤ $_maxMinutes min', () => _maxMinutes = null),
        if (_nothingToBuy)
          _filterChip('Nothing to buy', () => _nothingToBuy = false),
        if (_sort != 'best')
          _filterChip('Sort: ${_sorts[_sort]}', () => _sort = 'best'),
      ],
    ),
  );

  Widget _filterChip(String text, VoidCallback clear) => Chip(
    avatar: const Icon(Icons.tune, size: 16),
    label: Text(text),
    visualDensity: VisualDensity.compact,
    onDeleted: () => setState(clear),
  );

  /// Hashtags that mean the student's ingredients: "instant noodles" -> instantnoodles, instant_noodles, mama…
  List<String> _tagsFor(Set<String> have) {
    final tags = <String>{};
    for (final h in have) {
      final words = [h];
      for (final i in _foods) {
        if ('${i['name']}' == h) {
          words.addAll('${i['aliases'] ?? ''}'.split(','));
        }
      }
      for (final w
          in words
              .map((w) => w.trim().toLowerCase())
              .where((w) => w.isNotEmpty)) {
        tags.add(w.replaceAll(' ', ''));
        tags.add(w.replaceAll(' ', '_'));
      }
    }
    return tags.toList();
  }

  /// Called from build: reloads community posts only when the ingredients change.
  void _refreshCommunity() {
    final key = (_have.toList()..sort()).join(',');
    if (key == _communityKey) return;
    _communityKey = key;
    if (_have.isEmpty) {
      _communityCount = 0;
      return;
    }
    final tags = _tagsFor(_have).map(Uri.encodeQueryComponent).join(',');
    api('GET', '/posts?tags=$tags')
        .then((list) {
          if (mounted && key == _communityKey) {
            setState(() => _communityCount = (list as List).length);
          }
        })
        .catchError((_) {});
  }

  /// One slim line under the ingredients. Meals stay first; posts live in Explore.
  Widget _communityLink() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Material(
      color: AppColors.butter,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => widget.onSeePosts!(_tagsFor(_have)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const Text('💬'),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_communityCount >= 30 ? '30+' : _communityCount} community '
                  'post${_communityCount == 1 ? '' : 's'} about '
                  '${_have.map((h) => '#${h.replaceAll(' ', '')}').join(' ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Text(
                'Explore',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _results() {
    final pool = _recipes
        .cast<Map>()
        .where((r) => _inCategory(r) && _inTime(r))
        .toList();

    // Nothing typed yet: browse (default: easiest and quickest first)
    if (_have.isEmpty) {
      final browse = pool.map((r) => matchRecipe(r, const {})!).toList()
        ..sort(_sort == 'best' ? _bySort('easy') : _bySort(_sort));
      return [
        _header(
          _category == 'All' ? 'Quick meals' : '$_category meals',
          browse.length,
          sub: _sort != 'best'
              ? 'Sorted: ${_sorts[_sort]}'
              : _category == 'All'
              ? 'Tell us what you have to get suggestions'
              : null,
        ),
        if (browse.isEmpty) _empty('No meals match these filters yet'),
        for (final m in browse) _card(m.recipe, null),
      ];
    }

    final matches =
        pool
            .map((r) => matchRecipe(r, _have, _family))
            .whereType<RecipeMatch>()
            .where((m) => !_nothingToBuy || m.missing.isEmpty)
            .toList()
          ..sort(compareMatches);
    if (matches.isEmpty) {
      return [
        _empty(
          _activeFilters > 0
              ? 'Nothing matches these filters. Try turning some off.'
              : 'No meal uses these ingredients yet. Try adding more.',
        ),
      ];
    }
    // A chosen sort shows one simple list instead of the match groups
    if (_sort != 'best') {
      matches.sort(_bySort(_sort));
      return [
        _header(
          'Sorted: ${_sorts[_sort]}',
          matches.length,
          sub: 'Meals using your ingredients',
        ),
        for (final m in matches) _card(m.recipe, m),
      ];
    }
    const titles = {
      Tier.perfect: (
        '⭐ Perfect match',
        'Uses everything you have, nothing to buy',
      ),
      Tier.cookNow: ('🍳 Cook now', 'Nothing to buy'),
      Tier.usesAllBuyMore: (
        '🛒 Uses all yours, buy a little',
        'Uses everything you have',
      ),
      Tier.partial: (
        '🛍️ Uses some of yours',
        'Most of your ingredients first',
      ),
    };
    final out = <Widget>[];
    for (final t in Tier.values) {
      final list = matches.where((m) => m.tier == t).toList();
      if (list.isEmpty) continue;
      out.add(_header(titles[t]!.$1, list.length, sub: titles[t]!.$2));
      out.addAll(list.map((m) => _card(m.recipe, m)));
      out.add(const SizedBox(height: 8));
    }
    return out;
  }

  /// Sort orders for the "Sort by" filter.
  Comparator<RecipeMatch> _bySort(String sort) {
    double rating(RecipeMatch m) =>
        ((m.recipe['avg_rating'] as num?) ?? -1).toDouble();
    int ratings(RecipeMatch m) =>
        ((m.recipe['rating_count'] as num?) ?? 0).toInt();
    return switch (sort) {
      // fewest things to buy, then uses more of yours, then easier/quicker
      'ready' =>
        (a, b) => a.missing.length != b.missing.length
            ? a.missing.length.compareTo(b.missing.length)
            : b.used.length != a.used.length
            ? b.used.length.compareTo(a.used.length)
            : a.difficulty != b.difficulty
            ? a.difficulty.compareTo(b.difficulty)
            : a.minutes.compareTo(b.minutes),
      'easy' =>
        (a, b) => a.difficulty != b.difficulty
            ? a.difficulty.compareTo(b.difficulty)
            : a.minutes.compareTo(b.minutes),
      'quick' =>
        (a, b) => a.minutes != b.minutes
            ? a.minutes.compareTo(b.minutes)
            : a.difficulty.compareTo(b.difficulty),
      'rating' =>
        (a, b) => rating(a) != rating(b)
            ? rating(b).compareTo(rating(a))
            : ratings(b).compareTo(ratings(a)),
      _ => compareMatches,
    };
  }

  Widget _header(String text, int count, {String? sub}) => Padding(
    padding: const EdgeInsets.only(bottom: 4, top: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$text ($count)',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (sub != null)
          Text(sub, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(child: Text(text, textAlign: TextAlign.center)),
  );

  Widget _card(Map r, RecipeMatch? m) {
    final items = recipeItems(r);
    final mains = items
        .where((i) => i.isMain)
        .map((i) => cap(i.name))
        .join(', ');
    Widget? info;
    if (m == null) {
      final needs = requiredSlots(items).map(slotLabel).join(', ');
      if (needs.isNotEmpty) {
        info = Text(
          'Needs: $needs',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
      }
    } else {
      info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Uses ${m.used.length} of your ${m.haveCount}: ${m.used.map(cap).join(', ')}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          m.missing.isEmpty
              ? infoPill(
                  Icons.check_circle_rounded,
                  'Nothing to buy',
                  AppColors.herb,
                )
              : infoPill(
                  Icons.shopping_basket_outlined,
                  'Buy: ${m.missing.map(slotLabel).join(', ')}',
                  AppColors.tomato,
                ),
        ],
      );
    }

    return MealCard(
      recipe: r,
      subtitle: '${r['difficulty']}${mains.isEmpty ? '' : ' • $mains'}',
      info: info,
      onTap: () async {
        _focus.unfocus();
        final changed = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RecipeDetailScreen(recipe: r, have: expandHave(_have, _family)),
          ),
        );
        if (!mounted) return;
        if (changed == true) {
          _load(); // meal was edited or deleted (e.g. new photo): get the fresh data
        } else {
          setState(() {}); // show a new rating / like right away
        }
      },
    );
  }
}
