import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';

/// Searchable admin list: search box, results, tap to edit, 🗑 to delete, + to add.
class AdminList extends StatefulWidget {
  final String path; // e.g. '/admin/users'
  final String searchHint;
  final Map<String, String> filters; // extra filter chips: label -> query string ('' = none)
  final Widget? Function(Map item)? leading;
  final String Function(Map item) title;
  final String? Function(Map item)? subtitle;
  final Widget? Function(Map item)? badge;

  /// Open the add (item == null) or edit form. Return true when something was saved.
  final Future<bool?> Function(BuildContext context, Map? item) onEdit;

  /// Confirmation text, or null if this item can't be deleted (e.g. yourself).
  final String? Function(Map item) deleteQuestion;
  final String Function(Map item) deletePath;

  const AdminList({
    super.key,
    required this.path,
    required this.searchHint,
    required this.title,
    required this.onEdit,
    required this.deleteQuestion,
    required this.deletePath,
    this.filters = const {},
    this.leading,
    this.subtitle,
    this.badge,
  });

  @override
  State<AdminList> createState() => _AdminListState();
}

class _AdminListState extends State<AdminList> with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  Timer? _debounce;
  List<dynamic> _items = [];
  bool _loading = true;
  String? _error;
  String _filter = '';

  @override
  bool get wantKeepAlive => true; // keep the list when switching tabs

  @override
  void initState() {
    super.initState();
    if (widget.filters.isNotEmpty) _filter = widget.filters.values.first;
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = Uri.encodeQueryComponent(_search.text.trim());
      final data = await api('GET', '${widget.path}?q=$q${_filter.isEmpty ? '' : '&$_filter'}');
      if (mounted) setState(() => _items = data as List);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _edit(Map? item) async {
    final saved = await widget.onEdit(context, item);
    if (saved == true) {
      _snack(item == null ? 'Added' : 'Saved');
      _load();
    }
  }

  Future<void> _delete(Map item) async {
    final question = widget.deleteQuestion(item);
    if (question == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete "${widget.title(item)}"?'),
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await api('DELETE', widget.deletePath(item));
      _snack('Deleted');
      _load();
    } on ApiError catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: widget.path,
        onPressed: () => _edit(null),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _search,
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), _load);
            },
            decoration: InputDecoration(
              hintText: widget.searchHint,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              filled: true,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (widget.filters.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              for (final f in widget.filters.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.key),
                    selected: _filter == f.value,
                    onSelected: (_) {
                      setState(() => _filter = f.value);
                      _load();
                    },
                  ),
                ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            Text(_loading ? 'Loading…' : '${_items.length} found',
                style: Theme.of(context).textTheme.labelMedium),
          ]),
        ),
        Expanded(
          child: _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!),
                  TextButton(onPressed: _load, child: const Text('Try again')),
                ]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final item = _items[i] as Map;
                      final sub = widget.subtitle?.call(item);
                      final canDelete = widget.deleteQuestion(item) != null;
                      return ListTile(
                        leading: widget.leading?.call(item),
                        title: Row(children: [
                          Flexible(
                              child: Text(widget.title(item), overflow: TextOverflow.ellipsis)),
                          if (widget.badge?.call(item) case final b?) ...[
                            const SizedBox(width: 6),
                            b,
                          ],
                        ]),
                        subtitle: sub == null
                            ? null
                            : Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => _edit(item),
                        trailing: canDelete
                            ? IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(item),
                              )
                            : null,
                      );
                    },
                  ),
                ),
        ),
      ]),
    );
  }
}

/// Small coloured label, e.g. ADMIN or SEASONING.
Widget tag(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
    );
