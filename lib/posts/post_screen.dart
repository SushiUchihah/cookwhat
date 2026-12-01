import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/posts/post_widgets.dart';
import 'package:cookwhat/posts/post_composer.dart';
import 'package:cookwhat/auto_refresh.dart';

/// One post with its comments. Returns true when the post was edited or deleted.
class PostScreen extends StatefulWidget {
  final Map post;
  final ValueChanged<String>? onTag;
  const PostScreen({super.key, required this.post, this.onTag});

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _comment = TextEditingController();
  List<dynamic> _comments = [];
  bool _loading = true;
  bool _sending = false;

  Map get p => widget.post;

  late final AutoRefresher _auto;

  @override
  void initState() {
    super.initState();
    _load();
    _auto = AutoRefresher(
      every: const Duration(seconds: 15),
      refresh: _load,
      isVisible: () => isOnTop(this) && !_sending,
    );
  }

  @override
  void dispose() {
    _auto.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _load() async {
    try {
      final list = await api('GET', '/posts/${p['id']}/comments') as List;
      if (!mounted) return;
      setState(() {
        _comments = list;
        p['comment_count'] = list.length;
      });
    } on ApiError catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await api('POST', '/posts/${p['id']}/comments', body: {'body': text});
      _comment.clear();
      if (mounted) FocusScope.of(context).unfocus();
      await _load();
    } on ApiError catch (e) {
      _toast(e.status == 401 ? 'Please log out and log in again' : e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _editComment(Map c) async {
    final ctrl = TextEditingController(text: '${c['body']}');
    final text = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Edit comment'),
        content: TextField(controller: ctrl, autofocus: true, minLines: 1, maxLines: 5, maxLength: 1000),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (text == null || text.isEmpty || text == '${c['body']}') return;
    try {
      await api('PUT', '/post-comments/${c['id']}', body: {'body': text});
      await _load();
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _deleteComment(Map c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete this comment?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await api('DELETE', '/post-comments/${c['id']}');
      await _load();
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _edit() async {
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => PostComposer(post: p)));
    if (ok == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (!await confirmDeletePost(context)) return;
    try {
      await api('DELETE', '/posts/${p['id']}');
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final postOwner = p['user_id'] == currentUser?['id'];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, false);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Post')),
        body: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(12), children: [
              PostCard(
                post: p,
                onTag: widget.onTag == null
                    ? null
                    : (t) {
                        Navigator.pop(context, false);
                        widget.onTag!(t);
                      },
                onEdit: _edit,
                onDelete: _delete,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                child: Text('Comments (${_comments.length})',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
              else if (_comments.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: Text('No comments yet. Say something nice! 😋')),
                ),
              for (final c in _comments.cast<Map>())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    avatar('${c['author']}', radius: 16, highlight: c['user_id'] == currentUser?['id']),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFEFDDB8)),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(
                              child: Text('${c['author']}',
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                            ),
                            Text(
                                '${timeAgo(c['created_at'])}${c['updated_at'] != null ? ' · edited' : ''}',
                                style: Theme.of(context).textTheme.bodySmall),
                          ]),
                          const SizedBox(height: 2),
                          HashtagText('${c['body']}', style: const TextStyle(height: 1.35, color: AppColors.brown)),
                        ]),
                      ),
                    ),
                    // writer: edit + delete. Post owner / admin: delete only.
                    if (c['user_id'] == currentUser?['id'])
                      PopupMenuButton<String>(
                        tooltip: 'Your comment',
                        onSelected: (v) => v == 'edit' ? _editComment(c) : _deleteComment(c),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit comment')),
                          PopupMenuItem(value: 'delete', child: Text('Delete comment')),
                        ],
                      )
                    else if (postOwner || isAdmin)
                      IconButton(
                        tooltip: 'Delete comment',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => _deleteComment(c),
                      ),
                  ]),
                ),
            ]),
          ),
          if (currentUser != null)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                color: Colors.white,
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _comment,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Write a comment…', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.yellow, foregroundColor: AppColors.brown),
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

Future<bool> confirmDeletePost(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text('Its photo, likes and comments will be deleted too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    ) ==
    true;
