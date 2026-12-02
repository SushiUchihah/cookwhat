import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/recipe_image.dart';
import 'package:cookwhat/posts/user_profile_screen.dart';

/// #hashtags in any language (keeps Thai vowel/tone marks). Same rule as the server.
final hashtagPattern = RegExp(r'#[\p{L}\p{M}\p{N}_]+', unicode: true);

/// "just now", "5 min ago", "3 h ago", "2 d ago", or a date.
String timeAgo(dynamic iso) {
  final t = DateTime.tryParse('${iso ?? ''}');
  if (t == null) return '';
  final d = DateTime.now().toUtc().difference(t.toUtc());
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  final l = t.toLocal();
  return '${l.day}/${l.month}/${l.year}';
}

/// Post text where #hashtags are highlighted and tappable.
class HashtagText extends StatelessWidget {
  final String text;
  final ValueChanged<String>? onTag; // gets the tag without '#', lowercase
  final int? maxLines;
  final TextStyle? style;
  const HashtagText(this.text, {super.key, this.onTag, this.maxLines, this.style});

  @override
  Widget build(BuildContext context) {
    final base = style ?? const TextStyle(fontSize: 15, height: 1.4, color: AppColors.brown);
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in hashtagPattern.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      final tag = m.group(0)!;
      spans.add(TextSpan(
        text: tag,
        style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700),
        recognizer: onTag == null
            ? null
            : (TapGestureRecognizer()..onTap = () => onTag!(tag.substring(1).toLowerCase())),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(style: base, children: spans),
        maxLines: maxLines, overflow: maxLines == null ? null : TextOverflow.ellipsis);
  }
}

Widget avatar(String name, {double radius = 20, bool highlight = false}) => CircleAvatar(
      radius: radius,
      backgroundColor: highlight ? AppColors.yellow : AppColors.butter,
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
          style: TextStyle(
              fontWeight: FontWeight.w800, color: AppColors.brown, fontSize: radius * 0.8)),
    );

/// A post in the feed: author, text with #tags, photo, ❤️ like and 💬 comments.
class PostCard extends StatefulWidget {
  final Map post;
  final ValueChanged<String>? onTag;
  final VoidCallback? onOpen; // open comments
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool openAuthor; // tap the name/avatar to open their profile
  const PostCard({
    super.key,
    required this.post,
    this.onTag,
    this.onOpen,
    this.onEdit,
    this.onDelete,
    this.openAuthor = true,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _busy = false;
  Map get p => widget.post;

  Future<void> _like() async {
    if (_busy) return;
    // update straight away, then confirm with the server
    final before = (p['liked'] == true, (p['like_count'] as num?)?.toInt() ?? 0);
    setState(() {
      _busy = true;
      p['liked'] = !before.$1;
      p['like_count'] = before.$2 + (before.$1 ? -1 : 1);
    });
    try {
      final res = await api('POST', '/posts/${p['id']}/like');
      setState(() {
        p['liked'] = res['liked'];
        p['like_count'] = res['like_count'];
      });
    } on ApiError catch (e) {
      setState(() {
        p['liked'] = before.$1;
        p['like_count'] = before.$2;
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final author = '${p['author'] ?? 'Someone'}';
    final mine = p['user_id'] == currentUser?['id'];
    final body = '${p['body'] ?? ''}';
    final image = '${p['image_url'] ?? ''}';
    final liked = p['liked'] == true;
    final canManage = mine || isAdmin;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 6),
          child: Row(children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: !widget.openAuthor || p['user_id'] == null
                    ? null
                    : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UserProfileScreen(
                                userId: (p['user_id'] as num).toInt(), name: author),
                          ),
                        ),
                child: Row(children: [
                  avatar(author, highlight: mine),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(mine ? '$author (you)' : author,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(timeAgo(p['created_at']), style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  ),
                ]),
              ),
            ),
            if (canManage && (widget.onEdit != null || widget.onDelete != null))
              PopupMenuButton<String>(
                onSelected: (v) => v == 'edit' ? widget.onEdit?.call() : widget.onDelete?.call(),
                itemBuilder: (_) => [
                  if (widget.onEdit != null)
                    const PopupMenuItem(value: 'edit', child: Text('Edit post')),
                  if (widget.onDelete != null)
                    const PopupMenuItem(value: 'delete', child: Text('Delete post')),
                ],
              ),
          ]),
        ),
        if (body.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: HashtagText(body, onTag: widget.onTag),
          ),
        if (image.isNotEmpty)
          GestureDetector(
            onTap: widget.onOpen,
            onDoubleTap: liked ? null : _like, // double-tap the photo to like
            child: recipeImage({'image_url': image}, width: double.infinity, height: 260),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(children: [
            TextButton.icon(
              onPressed: _like,
              icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: liked ? AppColors.tomato : AppColors.brown),
              label: Text('${p['like_count'] ?? 0}',
                  style: const TextStyle(color: AppColors.brown, fontWeight: FontWeight.w700)),
            ),
            TextButton.icon(
              onPressed: widget.onOpen,
              icon: const Icon(Icons.mode_comment_outlined, color: AppColors.brown),
              label: Text('${p['comment_count'] ?? 0}',
                  style: const TextStyle(color: AppColors.brown, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ]),
    );
  }
}
