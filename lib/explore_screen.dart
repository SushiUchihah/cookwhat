import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/auto_refresh.dart';
import 'package:cookwhat/posts/post_widgets.dart';
import 'package:cookwhat/posts/post_composer.dart';
import 'package:cookwhat/posts/post_screen.dart';

/// Explore = the community feed. Students share posts (text + photo) with #hashtags,
/// like ❤️ and comment 💬. Search by text or #hashtag.
class ExploreScreen extends StatefulWidget {
  /// Hashtags to start with (from Home: the student's ingredients, e.g. egg, mama)
  final List<String> initialTags;
  final VoidCallback? onTagsCleared;
  const ExploreScreen({super.key, this.initialTags = const [], this.onTagsCleared});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  List<dynamic> _posts = [];
  List<String> _popular = [];
  String? _tag; // active #hashtag filter
  late List<String> _tags = widget.initialTags; // "posts about your ingredients" (any of these)
  int _page = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  late final AutoRefresher _auto;

  @override
  void initState() {
    super.initState();
    _auto = AutoRefresher(
      every: const Duration(seconds: 20),
      refresh: _refreshTop,
      // don't move the feed while the student is scrolling further down
      isVisible: () =>
          isOnTop(this) && !_loading && !_loadingMore && _page == 0 &&
          (!_scroll.hasClients || _scroll.offset < 300),
    );
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _more();
    });
    _load();
  }

  @override
  void dispose() {
    _auto.dispose();
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _query(int page) {
    final q = Uri.encodeQueryComponent(_search.text.trim());
    final tag = _tag != null
        ? '&tag=${Uri.encodeQueryComponent(_tag!)}'
        : _tags.isNotEmpty
            ? '&tags=${_tags.map(Uri.encodeQueryComponent).join(',')}'
            : '';
    return '/posts?page=$page&q=$q$tag';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([api('GET', _query(0)), api('GET', '/posts/tags')]);
      if (!mounted) return;
      setState(() {
        _posts = res[0] as List;
        _popular = (res[1] as List).map((t) => '${t['tag']}').toList();
        _page = 0;
        _hasMore = _posts.length == 30;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Background refresh of the first page (new posts, likes, comments).
  Future<void> _refreshTop() async {
    final res = await Future.wait([api('GET', _query(0)), api('GET', '/posts/tags')]);
    if (!mounted) return;
    setState(() {
      _posts = res[0] as List;
      _popular = (res[1] as List).map((t) => '${t['tag']}').toList();
      _hasMore = _posts.length == 30;
    });
  }

  Future<void> _more() async {
    if (_loading || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final next = await api('GET', _query(_page + 1)) as List;
      if (!mounted) return;
      setState(() {
        _posts.addAll(next);
        _page++;
        _hasMore = next.length == 30;
      });
    } on ApiError {
      // try again on next scroll
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _clearIngredientTags() {
    setState(() => _tags = []);
    widget.onTagsCleared?.call();
    _load();
  }

  void _filterTag(String? tag) {
    if (_tags.isNotEmpty) {
      _tags = [];
      widget.onTagsCleared?.call();
    }
    _search.clear();
    setState(() => _tag = tag);
    _load();
  }

  Future<void> _write([Map? post]) async {
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => PostComposer(post: post)));
    if (ok == true) _load();
  }

  Future<void> _open(Map post) async {
    final changed = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => PostScreen(post: post, onTag: _filterTag)));
    if (changed == true) {
      _load();
    } else if (mounted) {
      setState(() {}); // like/comment counts may have changed
    }
  }

  Future<void> _delete(Map post) async {
    if (!await confirmDeletePost(context)) return;
    try {
      await api('DELETE', '/posts/${post['id']}');
      setState(() => _posts.remove(post));
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _write(),
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Post', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text('Explore 🍽️', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text('What other students are cooking. Share yours with #hashtags!'),
            ),
            TextField(
              controller: _search,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () {
                  if (_tag != null) setState(() => _tag = null);
                  _load();
                });
              },
              decoration: InputDecoration(
                hintText: 'Search posts or #hashtag',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            if (_tags.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: AppColors.butter,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  const Icon(Icons.kitchen_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Posts about your ingredients: ${_tags.where((t) => !t.contains('_')).map((t) => '#$t').take(6).join(' ')}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Show all posts',
                    icon: const Icon(Icons.close),
                    onPressed: _clearIngredientTags,
                  ),
                ]),
              ),
            if (_popular.isNotEmpty || _tag != null)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  if (_tag != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        label: Text('#$_tag'),
                        selected: true,
                        showCheckmark: false,
                        onDeleted: () => _filterTag(null),
                      ),
                    ),
                  for (final t in _popular.where((t) => t != _tag))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text('#$t'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _filterTag(t),
                      ),
                    ),
                ]),
              ),
            const SizedBox(height: 6),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Column(children: [
                  Text(_error!),
                  TextButton(onPressed: _load, child: const Text('Try again')),
                ]),
              )
            else if (_posts.isEmpty)
              _empty()
            else ...[
              for (final p in _posts.cast<Map>())
                PostCard(
                  key: ValueKey(p['id']),
                  post: p,
                  onTag: _filterTag,
                  onOpen: () => _open(p),
                  onEdit: () => _write(p),
                  onDelete: () => _delete(p),
                ),
              if (_loadingMore)
                const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            ],
          ],
        ),
      ),
    );
  }

  Widget _empty() => Container(
        margin: const EdgeInsets.only(top: 24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: AppColors.butter, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          const Text('🍳', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 8),
          Text(
            _tag != null || _tags.isNotEmpty || _search.text.isNotEmpty
                ? 'No posts found. Try another word or #hashtag.'
                : 'No posts yet. Be the first to share what you cooked!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (_tag == null && _search.text.isEmpty) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _write(),
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Write a post'),
            ),
          ],
        ]),
      );
}
