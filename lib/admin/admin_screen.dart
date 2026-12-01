import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/utils.dart';
import 'package:cookwhat/recipe_image.dart';
import 'package:cookwhat/admin/admin_list.dart';
import 'package:cookwhat/admin/meal_editor.dart';
import 'package:cookwhat/posts/post_screen.dart';

/// Admin panel: search, add, edit and delete meals, ingredients, categories, users and photos.
/// Only shown to admins; the server also checks every request.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Column(children: [
        const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(icon: Icon(Icons.restaurant_menu), text: 'Meals'),
            Tab(icon: Icon(Icons.egg_outlined), text: 'Ingredients'),
            Tab(icon: Icon(Icons.category_outlined), text: 'Categories'),
            Tab(icon: Icon(Icons.people_outline), text: 'Users'),
            Tab(icon: Icon(Icons.forum_outlined), text: 'Posts'),
            Tab(icon: Icon(Icons.photo_library_outlined), text: 'Photos'),
          ],
        ),
        Expanded(
          child: TabBarView(children: [
            _meals(),
            _ingredients(),
            _categories(),
            _users(),
            _posts(),
            const _PhotosTab(),
          ]),
        ),
      ]),
    );
  }

  // ---------- Meals ----------
  Widget _meals() => AdminList(
        path: '/admin/recipes',
        searchHint: 'Search meals',
        leading: (m) => ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: recipeImage(m, width: 48, height: 48),
        ),
        title: (m) => '${m['name']}',
        badge: (m) => m['source'] == 'user' ? tag('POST', Colors.blue) : null,
        subtitle: (m) => [
          '${m['cook_minutes']} min • ${m['difficulty']}',
          if (m['source'] == 'user') 'by ${m['author'] ?? 'deleted user'}',
          ((m['categories'] as List?) ?? []).join(', '),
        ].where((s) => s.isNotEmpty).join(' • '),
        onEdit: (ctx, m) => Navigator.push<bool>(
            ctx, MaterialPageRoute(builder: (_) => MealEditor(recipe: m))),
        deleteQuestion: (m) => 'This meal, its photo and everyone\'s favorites of it will be deleted.',
        deletePath: (m) => '/admin/recipes/${m['id']}',
      );

  // ---------- Explore posts ----------
  Widget _posts() => AdminList(
        path: '/posts',
        searchHint: 'Search posts, names or #hashtag',
        leading: (p) => '${p['image_url'] ?? ''}'.isEmpty
            ? const CircleAvatar(child: Icon(Icons.chat_bubble_outline))
            : ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: recipeImage({'image_url': p['image_url']}, width: 48, height: 48),
              ),
        title: (p) => '${p['body'] ?? ''}'.trim().isEmpty ? '(photo only)' : '${p['body']}'.trim(),
        subtitle: (p) => 'by ${p['author']} • ❤️ ${p['like_count']} • 💬 ${p['comment_count']}',
        onEdit: (ctx, p) => p == null
            ? Future.value(false) // admins post from the Explore tab like everyone else
            : Navigator.push<bool>(ctx, MaterialPageRoute(builder: (_) => PostScreen(post: p))),
        deleteQuestion: (p) => 'The post, its photo, likes and comments will be deleted.',
        deletePath: (p) => '/posts/${p['id']}',
      );

  // ---------- Ingredients ----------
  Widget _ingredients() => AdminList(
        path: '/admin/ingredients',
        searchHint: 'Search name, other names or type',
        title: (i) => cap('${i['name']}'),
        badge: (i) => i['is_staple'] == 1 ? tag('SEASONING', Colors.brown) : null,
        subtitle: (i) => [
          if (i['parent_name'] != null) 'type of ${i['parent_name']}',
          '${i['category']}',
          'used in ${i['used_in']} meals',
          if ('${i['aliases'] ?? ''}'.isNotEmpty) 'also: ${i['aliases']}',
        ].join(' • '),
        onEdit: (ctx, i) => showDialog<bool>(context: ctx, builder: (_) => _IngredientDialog(item: i)),
        deleteQuestion: (i) => (i['used_in'] ?? 0) > 0
            ? 'It will also be removed from ${i['used_in']} meals.'
            : 'No meal uses it.',
        deletePath: (i) => '/admin/ingredients/${i['id']}',
      );

  // ---------- Categories ----------
  Widget _categories() => AdminList(
        path: '/admin/categories',
        searchHint: 'Search categories',
        title: (c) => '${c['name']}',
        subtitle: (c) => '${c['meals']} meals • order ${c['sort_order']}',
        onEdit: (ctx, c) => showDialog<bool>(context: ctx, builder: (_) => _CategoryDialog(item: c)),
        deleteQuestion: (c) => 'Meals stay, they are just no longer in this category.',
        deletePath: (c) => '/admin/categories/${c['id']}',
      );

  // ---------- Users ----------
  Widget _users() => AdminList(
        path: '/admin/users',
        searchHint: 'Search name or username',
        leading: (u) => CircleAvatar(
            child: Text('${u['fname']}'.isEmpty ? '?' : '${u['fname']}'[0].toUpperCase())),
        title: (u) => '${u['fname']} ${u['lname']}',
        badge: (u) => u['role'] == 'admin' ? tag('ADMIN', Colors.deepPurple) : null,
        subtitle: (u) => '${u['username']} • ${u['posts']} posts',
        onEdit: (ctx, u) => showDialog<bool>(context: ctx, builder: (_) => _UserDialog(item: u)),
        deleteQuestion: (u) => u['id'] == currentUser?['id']
            ? null // can't delete yourself
            : 'Their ${u['posts']} Explore posts and their favorites will be deleted too.',
        deletePath: (u) => '/admin/users/${u['id']}',
      );
}

// ---------------- Photos ----------------
class _PhotosTab extends StatefulWidget {
  const _PhotosTab();
  @override
  State<_PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<_PhotosTab> with AutomaticKeepAliveClientMixin {
  List<dynamic> _items = [];
  bool _loading = true;
  String _q = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await api('GET', '/admin/photos?q=${Uri.encodeQueryComponent(_q)}');
    } on ApiError catch (e) {
      _snack(e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _open(Map p) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: recipeImage(p, width: 280, height: 200),
          ),
          ListTile(
            title: Text('${p['name']}'),
            subtitle: Text(p['source'] == 'user' ? 'Explore post by ${p['author'] ?? '?'}' : 'System meal'),
          ),
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Edit this meal (change photo)'),
            onTap: () => Navigator.pop(c, 'edit'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Remove photo', style: TextStyle(color: Colors.red)),
            onTap: () => Navigator.pop(c, 'remove'),
          ),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    try {
      if (action == 'remove') {
        await api('DELETE', '/admin/photos/${p['id']}');
        _snack('Photo removed');
      } else {
        final meal = await api('GET', '/recipes/${p['id']}');
        if (!mounted) return;
        final saved = await Navigator.push<bool>(
            context, MaterialPageRoute(builder: (_) => MealEditor(recipe: meal)));
        if (saved != true) return;
      }
      _load();
    } on ApiError catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: TextField(
          onChanged: (v) => _q = v,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
            hintText: 'Search by meal name',
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            filled: true,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const Center(child: Text('No photos yet'))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final p = _items[i] as Map;
                        return InkWell(
                          onTap: () => _open(p),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Stack(fit: StackFit.expand, children: [
                              recipeImage(p, height: 120),
                              Align(
                                alignment: Alignment.bottomLeft,
                                child: Container(
                                  width: double.infinity,
                                  color: Colors.black54,
                                  padding: const EdgeInsets.all(4),
                                  child: Text('${p['name']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 11)),
                                ),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    ]);
  }
}

// ---------------- Small forms ----------------

/// Shared dialog frame: title, fields, Cancel/Save, shows server errors.
class _FormDialog extends StatefulWidget {
  final String title;
  final List<Widget> Function(void Function(VoidCallback) setState) fields;
  final Future<void> Function() save;
  const _FormDialog({required this.title, required this.fields, required this.save});
  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _key = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    if (!_key.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save();
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        scrollable: true,
        content: Form(
          key: _key,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...widget.fields(setState),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: _saving ? null : _submit, child: const Text('Save')),
        ],
      );
}

InputDecoration _box(String label, [String? hint]) =>
    InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), isDense: true);

String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

const _gap = SizedBox(height: 12);

class _IngredientDialog extends StatefulWidget {
  final Map? item;
  const _IngredientDialog({this.item});
  @override
  State<_IngredientDialog> createState() => _IngredientDialogState();
}

class _IngredientDialogState extends State<_IngredientDialog> {
  late final _name = TextEditingController(text: '${widget.item?['name'] ?? ''}');
  late final _category = TextEditingController(text: '${widget.item?['category'] ?? ''}');
  late final _aliases = TextEditingController(text: '${widget.item?['aliases'] ?? ''}');
  late bool _seasoning = widget.item?['is_staple'] == 1;
  late int? _parent = widget.item?['parent_id'] as int?;
  List<dynamic> _families = []; // ingredients that can be a family (not a type themselves)

  @override
  void initState() {
    super.initState();
    api('GET', '/ingredients').then((list) {
      if (!mounted) return;
      setState(() => _families = (list as List)
          .where((i) => i['parent_id'] == null && i['id'] != widget.item?['id'] && i['is_staple'] == 0)
          .toList());
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) => _FormDialog(
        title: widget.item == null ? 'New ingredient' : 'Edit ingredient',
        fields: (setState) => [
          TextFormField(controller: _name, decoration: _box('Name', 'e.g. chicken thigh'), validator: _required),
          _gap,
          DropdownButtonFormField<int?>(
            key: ValueKey('family_${_families.length}'),
            initialValue: _families.any((f) => f['id'] == _parent) ? _parent : null,
            isExpanded: true,
            decoration: _box('Type of (family)'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('— none —')),
              for (final f in _families)
                DropdownMenuItem<int?>(value: f['id'] as int, child: Text(cap('${f['name']}'))),
            ],
            onChanged: (v) => setState(() => _parent = v),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'e.g. "chicken breast" is a type of "chicken". Someone who has "chicken" '
              'matches all chicken meals.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          _gap,
          TextFormField(
              controller: _category,
              decoration: _box('Type', 'meat, vegetable, grain, sauce, seasoning…')),
          _gap,
          TextFormField(
              controller: _aliases,
              decoration: _box('Other names (comma separated)', 'e.g. mama, ramen')),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Seasoning'),
            subtitle: const Text('Asked when a meal is opened, not typed in search'),
            value: _seasoning,
            onChanged: (v) => setState(() => _seasoning = v),
          ),
        ],
        save: () => api(
          widget.item == null ? 'POST' : 'PUT',
          widget.item == null ? '/admin/ingredients' : '/admin/ingredients/${widget.item!['id']}',
          body: {
            'name': _name.text,
            'category': _category.text,
            'aliases': _aliases.text,
            'is_staple': _seasoning,
            'parent_id': _parent,
          },
        ),
      );
}

class _CategoryDialog extends StatefulWidget {
  final Map? item;
  const _CategoryDialog({this.item});
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _name = TextEditingController(text: '${widget.item?['name'] ?? ''}');
  late final _order = TextEditingController(text: '${widget.item?['sort_order'] ?? 0}');

  @override
  Widget build(BuildContext context) => _FormDialog(
        title: widget.item == null ? 'New category' : 'Edit category',
        fields: (_) => [
          TextFormField(controller: _name, decoration: _box('Name', 'e.g. Snacks'), validator: _required),
          _gap,
          TextFormField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: _box('Order in the list', 'smaller = first')),
        ],
        save: () => api(
          widget.item == null ? 'POST' : 'PUT',
          widget.item == null ? '/admin/categories' : '/admin/categories/${widget.item!['id']}',
          body: {'name': _name.text, 'sort_order': int.tryParse(_order.text) ?? 0},
        ),
      );
}

class _UserDialog extends StatefulWidget {
  final Map? item;
  const _UserDialog({this.item});
  @override
  State<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<_UserDialog> {
  late final _fname = TextEditingController(text: '${widget.item?['fname'] ?? ''}');
  late final _lname = TextEditingController(text: '${widget.item?['lname'] ?? ''}');
  late final _username = TextEditingController(text: '${widget.item?['username'] ?? ''}');
  final _password = TextEditingController();
  late String _role = '${widget.item?['role'] ?? 'user'}';

  bool get _isNew => widget.item == null;
  bool get _isMe => widget.item?['id'] == currentUser?['id'];

  @override
  Widget build(BuildContext context) => _FormDialog(
        title: _isNew ? 'New user' : 'Edit user',
        fields: (setState) => [
          TextFormField(controller: _fname, decoration: _box('First name'), validator: _required),
          _gap,
          TextFormField(controller: _lname, decoration: _box('Last name'), validator: _required),
          _gap,
          TextFormField(
              controller: _username, decoration: _box('Username / email'), validator: _required),
          _gap,
          TextFormField(
            controller: _password,
            obscureText: true,
            decoration: _box(_isNew ? 'Password' : 'New password', _isNew ? null : 'Leave empty to keep'),
            validator: (v) {
              final p = v ?? '';
              if (_isNew && p.length < 6) return 'At least 6 characters';
              if (!_isNew && p.isNotEmpty && p.length < 6) return 'At least 6 characters';
              return null;
            },
          ),
          _gap,
          DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: _box('Role'),
            items: const [
              DropdownMenuItem(value: 'user', child: Text('User')),
              DropdownMenuItem(value: 'admin', child: Text('Admin')),
            ],
            // you can't remove your own admin role (the server blocks it too)
            onChanged: _isMe ? null : (v) => setState(() => _role = v!),
          ),
        ],
        save: () => api(
          _isNew ? 'POST' : 'PUT',
          _isNew ? '/admin/users' : '/admin/users/${widget.item!['id']}',
          body: {
            'fname': _fname.text.trim(),
            'lname': _lname.text.trim(),
            'username': _username.text.trim(),
            'role': _role,
            if (_password.text.isNotEmpty) 'password': _password.text,
          },
        ),
      );
}
