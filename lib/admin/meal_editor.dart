import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/utils.dart';
import 'package:cookwhat/photo_field.dart';
import 'package:cookwhat/youtube.dart';

/// One ingredient line in the editor.
class _Line {
  final int id;
  final String name;
  final bool seasoning;
  String role; // main | required | optional
  int? group; // swap group: same number = "any one of these"
  final TextEditingController sub;
  _Line(this.id, this.name, this.seasoning, {this.role = 'required', this.group, String? substitute})
      : sub = TextEditingController(text: substitute ?? '');
}

/// Admin editor for any meal (system or user post): everything the matching uses.
class MealEditor extends StatefulWidget {
  final Map? recipe; // null = new meal
  const MealEditor({super.key, this.recipe});

  @override
  State<MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<MealEditor> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _minutes = TextEditingController();
  final _steps = TextEditingController();
  final _video = TextEditingController();
  String _image = '';
  String _difficulty = 'Easy';
  String _source = 'system';
  final Set<int> _categoryIds = {};
  final List<_Line> _lines = [];

  List<dynamic> _ingredients = [];
  List<dynamic> _categories = [];
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;

  bool get _isEdit => widget.recipe != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([api('GET', '/ingredients'), api('GET', '/categories')]);
      _ingredients = res[0] as List;
      _categories = res[1] as List;
      final r = widget.recipe;
      if (r != null) {
        _name.text = '${r['name'] ?? ''}';
        _minutes.text = '${r['cook_minutes'] ?? ''}';
        _steps.text = '${r['steps'] ?? ''}';
        _image = '${r['image_url'] ?? ''}';
        _video.text = '${r['video_url'] ?? ''}';
        _difficulty = '${r['difficulty'] ?? 'Easy'}';
        _source = r['source'] == 'user' ? 'user' : 'system';
        final catNames = ((r['categories'] as List?) ?? []).map((c) => '$c').toSet();
        _categoryIds.addAll(
            _categories.where((c) => catNames.contains(c['name'])).map<int>((c) => c['id']));
        for (final it in (r['items'] as List?) ?? []) {
          _lines.add(_Line(it['ingredient_id'], '${it['name']}', it['is_seasoning'] == true,
              role: '${it['role']}',
              group: it['swap_group'] == null ? null : int.tryParse('${it['swap_group']}'),
              substitute: it['substitute']?.toString()));
        }
      }
    } on ApiError catch (e) {
      _snack(e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _addIngredient() async {
    final taken = _lines.map((l) => l.id).toSet();
    final picked = await showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _IngredientPicker(
          ingredients: _ingredients.where((i) => !taken.contains(i['id'])).toList()),
    );
    if (picked == null) return;
    setState(() => _lines.add(_Line(picked['id'], '${picked['name']}', picked['is_staple'] == 1,
        role: _lines.any((l) => l.role == 'main') ? 'required' : 'main')));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_lines.isEmpty) return _snack('Add at least one ingredient');
    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'cook_minutes': int.parse(_minutes.text.trim()),
      'difficulty': _difficulty,
      'steps': _steps.text.trim(),
      'image_url': _image,
      'video_url': _video.text.trim(),
      'source': _source,
      'category_ids': _categoryIds.toList(),
      'items': [
        for (final l in _lines)
          {
            'ingredient_id': l.id,
            'role': l.role,
            'swap_group': l.group,
            'substitute': l.sub.text.trim(),
          }
      ],
    };
    try {
      await api(_isEdit ? 'PUT' : 'POST',
          _isEdit ? '/admin/recipes/${widget.recipe!['id']}' : '/admin/recipes',
          body: body);
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _uploading;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit meal' : 'New meal'),
        actions: [
          TextButton(onPressed: busy || _loading ? null : _save, child: const Text('SAVE')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                PhotoField(
                  url: _image,
                  categories: _categories
                      .where((c) => _categoryIds.contains(c['id']))
                      .map((c) => '${c['name']}')
                      .toList(),
                  onChanged: (u) => setState(() => _image = u),
                  onUploading: (v) => setState(() => _uploading = v),
                ),
                const SizedBox(height: 12),
                YoutubeField(controller: _video),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Meal name', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minutes,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Minutes', border: OutlineInputBorder()),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return (n == null || n <= 0 || n > 600) ? '1-600' : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _difficulty,
                      decoration: const InputDecoration(
                          labelText: 'Difficulty', border: OutlineInputBorder()),
                      items: const ['Easy', 'Medium', 'Hard']
                          .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                          .toList(),
                      onChanged: (v) => setState(() => _difficulty = v!),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                _section('Categories'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final c in _categories)
                    FilterChip(
                      label: Text('${c['name']}'),
                      selected: _categoryIds.contains(c['id']),
                      onSelected: (on) => setState(
                          () => on ? _categoryIds.add(c['id']) : _categoryIds.remove(c['id'])),
                    ),
                ]),
                _section('Ingredients'),
                Text('Main = what the dish is about. Same swap group = "any one of these". '
                    'Substitute = what to use if missing (mostly for seasonings).',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                for (final l in _lines) _lineCard(l),
                OutlinedButton.icon(
                  onPressed: _addIngredient,
                  icon: const Icon(Icons.add),
                  label: const Text('Add ingredient'),
                ),
                _section('Steps'),
                TextFormField(
                  controller: _steps,
                  minLines: 6,
                  maxLines: 20,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: '1. Heat 1 tbsp oil on medium heat for 1 minute.\n'
                        '2. Fry the chicken 3 minutes, stirring so it doesn\'t stick.',
                    helperText: 'One step per line. Put ONE time per step (e.g. "Fry 3 minutes") '
                        'and the app shows a timer for it.',
                    helperMaxLines: 3,
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter the steps' : null,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy ? null : _save,
                  child: Text(_saving ? 'Saving…' : (_isEdit ? 'Save changes' : 'Create meal')),
                ),
                const SizedBox(height: 24),
              ]),
            ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );

  Widget _lineCard(_Line l) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(cap(l.name), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              if (l.seasoning)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Text('🧂 seasoning', style: TextStyle(fontSize: 12)),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _lines.remove(l)),
              ),
            ]),
            SegmentedButton<String>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: 'main', label: Text('Main')),
                ButtonSegment(value: 'required', label: Text('Needed')),
                ButtonSegment(value: 'optional', label: Text('Optional')),
              ],
              selected: {l.role},
              onSelectionChanged: (s) => setState(() => l.role = s.first),
            ),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<int?>(
                  initialValue: l.group,
                  isDense: true,
                  decoration: const InputDecoration(
                      labelText: 'Swap group', border: OutlineInputBorder(), isDense: true),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('None')),
                    for (var g = 1; g <= 3; g++)
                      DropdownMenuItem<int?>(value: g, child: Text('Group $g')),
                  ],
                  onChanged: (v) => setState(() => l.group = v),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: l.sub,
                  decoration: const InputDecoration(
                      labelText: 'Substitute (optional)',
                      hintText: 'e.g. fish sauce',
                      border: OutlineInputBorder(),
                      isDense: true),
                ),
              ),
            ]),
          ]),
        ),
      );
}

/// Bottom sheet to search and pick one ingredient.
class _IngredientPicker extends StatefulWidget {
  final List<dynamic> ingredients;
  const _IngredientPicker({required this.ingredients});
  @override
  State<_IngredientPicker> createState() => _IngredientPickerState();
}

class _IngredientPickerState extends State<_IngredientPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = widget.ingredients
        .where((i) => q.isEmpty || '${i['name']},${i['aliases'] ?? ''}'.toLowerCase().contains(q))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
                hintText: 'Search ingredient', prefixIcon: Icon(Icons.search), isDense: true),
          ),
        ),
        Expanded(
          child: ListView(children: [
            for (final i in list)
              ListTile(
                dense: true,
                title: Text(cap('${i['name']}')),
                subtitle: Text('${i['category'] ?? ''}${i['is_staple'] == 1 ? ' • seasoning' : ''}'),
                onTap: () => Navigator.pop(context, i),
              ),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Not found. Add it first in Admin → Ingredients.',
                    textAlign: TextAlign.center),
              ),
          ]),
        ),
      ]),
    );
  }
}
