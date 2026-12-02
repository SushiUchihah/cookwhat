import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/posts/post_widgets.dart';
import 'package:cookwhat/posts/post_screen.dart';
import 'package:cookwhat/posts/post_composer.dart';

/// Someone's public profile: their name and all their Explore posts.
/// Opened by tapping a post's author.
class UserProfileScreen extends StatefulWidget {
  final int userId;
  final String name;
  const UserProfileScreen({super.key, required this.userId, required this.name});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  List<dynamic> _posts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await api('GET', '/posts?user=${widget.userId}') as List;
      if (mounted) setState(() => _posts = list);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Map p) async {
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => PostComposer(post: p)));
    if (ok == true) _load();
  }

  Future<void> _delete(Map p) async {
    if (!await confirmDeletePost(context)) return;
    try {
      await api('DELETE', '/posts/${p['id']}');
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.userId == currentUser?['id'];
    final likes = _posts.fold<int>(0, (sum, p) => sum + ((p['like_count'] as num?)?.toInt() ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text(me ? 'My posts' : widget.name)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(gradient: AppColors.sunrise, borderRadius: BorderRadius.circular(24)),
            child: Row(children: [
              avatar(widget.name, radius: 32, highlight: false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(me ? '${widget.name} (you)' : widget.name,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('${_posts.length} post${_posts.length == 1 ? '' : 's'}  ·  ❤️ $likes like${likes == 1 ? '' : 's'} received'),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Padding(padding: const EdgeInsets.all(24), child: Text(_error!))
          else if (_posts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No posts yet.')),
            )
          else
            for (final p in _posts.cast<Map>())
              PostCard(
                key: ValueKey(p['id']),
                post: p,
                openAuthor: false, // already on their profile
                onOpen: () async {
                  final changed = await Navigator.push<bool>(
                      context, MaterialPageRoute(builder: (_) => PostScreen(post: p)));
                  if (changed == true) {
                    _load();
                  } else if (mounted) {
                    setState(() {});
                  }
                },
                onEdit: () => _edit(p),
                onDelete: () => _delete(p),
              ),
        ]),
      ),
    );
  }
}
