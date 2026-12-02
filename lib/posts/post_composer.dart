import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/photo_field.dart';
import 'package:cookwhat/posts/post_widgets.dart';

/// Write or edit a post: text with #hashtags + optional photo.
class PostComposer extends StatefulWidget {
  final Map? post; // null = new post
  const PostComposer({super.key, this.post});

  @override
  State<PostComposer> createState() => _PostComposerState();
}

class _PostComposerState extends State<PostComposer> {
  late final _text = TextEditingController(text: '${widget.post?['body'] ?? ''}');
  late String _image = '${widget.post?['image_url'] ?? ''}';
  bool _uploading = false;
  bool _saving = false;
  List<String> _popular = [];

  // Handy tags so students know what to write
  static const _starter = ['egg', 'mama', 'rice', 'chicken', 'tuna', 'sausage', 'bread', '5min', 'microwave', 'cheap'];

  bool get _isEdit => widget.post != null;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    api('GET', '/posts/tags').then((list) {
      if (mounted) setState(() => _popular = (list as List).map((t) => '${t['tag']}').toList());
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _addTag(String tag) {
    final t = _text.text;
    final add = '${t.isEmpty || t.endsWith(' ') || t.endsWith('\n') ? '' : ' '}#$tag ';
    _text.text = t + add;
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
  }

  Future<void> _save() async {
    if (_text.text.trim().isEmpty && _image.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Write something or add a photo')));
      return;
    }
    setState(() => _saving = true);
    try {
      final body = {'body': _text.text.trim(), 'image_url': _image};
      await api(_isEdit ? 'PUT' : 'POST', _isEdit ? '/posts/${widget.post!['id']}' : '/posts', body: body);
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.status == 401 ? 'Please log out and log in again' : e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final used = hashtagPattern
        .allMatches(_text.text)
        .map((m) => m.group(0)!.substring(1).toLowerCase())
        .toSet();
    final suggestions = {..._popular, ..._starter}.where((t) => !used.contains(t)).take(14);
    final name = _isEdit ? '${widget.post!['author'] ?? ''}' : '${currentUser?['fname'] ?? ''}';

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit post' : 'New post'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _saving || _uploading ? null : _save,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18)),
              child: Text(_saving ? 'Posting…' : (_isEdit ? 'Save' : 'Post')),
            ),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          avatar(name, highlight: true),
          const SizedBox(width: 10),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          autofocus: !_isEdit,
          minLines: 4,
          maxLines: 12,
          maxLength: 3000,
          decoration: const InputDecoration(
            hintText: 'What did you cook today? Share tips, a quick recipe, a photo…\n'
                'Add #hashtags like #egg #mama so others can find it.',
            hintMaxLines: 4,
          ),
        ),
        Text('Add hashtags', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final t in suggestions)
            ActionChip(
              label: Text('#$t'),
              visualDensity: VisualDensity.compact,
              onPressed: () => _addTag(t),
            ),
        ]),
        const SizedBox(height: 18),
        Text('Photo (optional)', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        PhotoField(
          url: _image,
          onChanged: (u) => setState(() => _image = u),
          onUploading: (v) => setState(() => _uploading = v),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.butter, borderRadius: BorderRadius.circular(14)),
          child: const Text(
            '💡 Tip: use the ingredient as a hashtag (#egg, #tuna, #mama). '
            'Students who search those ingredients on Home will see your post!',
          ),
        ),
      ]),
    );
  }
}
