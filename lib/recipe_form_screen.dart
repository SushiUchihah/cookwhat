import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'config.dart';
import 'package:cookwhat/utils.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/photo_field.dart';
import 'package:cookwhat/youtube.dart';

class RecipeFormScreen extends StatefulWidget {
  final Map<String, dynamic>? recipe; // null = create, not null = edit
  const RecipeFormScreen({super.key, this.recipe});

  @override
  State<RecipeFormScreen> createState() => _RecipeFormScreenState();
}

class _RecipeFormScreenState extends State<RecipeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _minutes = TextEditingController();
  final _steps = TextEditingController();
  final _image = TextEditingController();
  final _video = TextEditingController();

  String _difficulty = 'Easy';
  String? _main;
  List<dynamic> _all = [];
  final Set<int> _selected = {};
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;

  bool get _isEdit => widget.recipe != null;

  Widget _photoSection() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 16),
        const Text('Photo', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        PhotoField(
          url: _image.text.trim(),
          onChanged: (url) => setState(() => _image.text = url),
          onUploading: (v) => setState(() => _uploading = v),
        ),
      ]);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await http.get(Uri.parse('$baseUrl/ingredients'));
    _all = json.decode(res.body);

    final r = widget.recipe;
    if (r != null) {
      _name.text = r['name'] ?? '';
      _minutes.text = '${r['cook_minutes'] ?? ''}';
      _steps.text = r['steps'] ?? '';
      _image.text = r['image_url'] ?? '';
      _video.text = r['video_url'] ?? '';
      _difficulty = r['difficulty'] ?? 'Easy';
      _main = r['main_ingredient']?.toString().toLowerCase();
      // the API returns ingredient names, so map them back to ids
      final names = (r['ingredients'] ?? '').toString().split(',');
      for (final i in _all) {
        if (names.contains(i['name'])) _selected.add(i['id']);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  List<String> get _selectedNames => _all
      .where((i) => _selected.contains(i['id']))
      .map<String>((i) => i['name'].toString())
      .toList();

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selected.isEmpty) return _snack('Pick at least one ingredient');
    if (_main == null) return _snack('Choose a main ingredient');

    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'cook_minutes': int.parse(_minutes.text.trim()),
      'difficulty': _difficulty,
      'steps': _steps.text.trim(),
      'image_url': _image.text.trim(),
      'video_url': _video.text.trim(),
      'main_ingredient': cap(_main!),
      'ingredient_ids': _selected.toList(),
      if (_isEdit) 'id': widget.recipe!['id'],
    };
    try {
      await api(_isEdit ? 'PUT' : 'POST', '/recipes', body: body);
      if (mounted) Navigator.pop(context, true); // tell the caller to refresh
    } on ApiError catch (e) {
      _snack(e.status == 401 ? 'Please log out and log in again' : e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = _selectedNames;
    if (_main != null && !names.contains(_main)) _main = null;

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit recipe' : 'New recipe')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Recipe name'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                    ),
                    TextFormField(
                      controller: _minutes,
                      decoration:
                          const InputDecoration(labelText: 'Cooking time (minutes)'),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return (n == null || n <= 0) ? 'Enter minutes' : null;
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _difficulty,
                      decoration: const InputDecoration(labelText: 'Difficulty'),
                      items: ['Easy', 'Medium', 'Hard']
                          .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                          .toList(),
                      onChanged: (v) => setState(() => _difficulty = v!),
                    ),
                    const SizedBox(height: 16),
                    const Text('Ingredients',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: _all.map<Widget>((i) {
                        final id = i['id'] as int;
                        return FilterChip(
                          label: Text(i['name']),
                          selected: _selected.contains(id),
                          onSelected: (on) => setState(() {
                            on ? _selected.add(id) : _selected.remove(id);
                          }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      // initialValue is only read once, so rebuild the field
                      // whenever the picked ingredients or the main choice change
                      key: ValueKey('${_main}_${names.join(',')}'),
                      initialValue: _main,
                      decoration: const InputDecoration(
                          labelText: 'Main ingredient (from your picks)'),
                      items: names
                          .map((n) => DropdownMenuItem(value: n, child: Text(n)))
                          .toList(),
                      onChanged: (v) => setState(() => _main = v),
                    ),
                    TextFormField(
                      controller: _steps,
                      decoration: const InputDecoration(labelText: 'Steps'),
                      maxLines: 6,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Enter the steps' : null,
                    ),
                    _photoSection(),
                    const SizedBox(height: 16),
                    YoutubeField(controller: _video),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: (_saving || _uploading) ? null : _save,
                        child: Text(_isEdit ? 'SAVE CHANGES' : 'CREATE'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}