import 'package:flutter/material.dart';
import 'package:cookwhat/api.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/meal_card.dart';
import 'package:cookwhat/recipe_detail_screen.dart';

/// Meals the student ❤️ liked. Tap ❤️ again on a meal to remove it.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<dynamic> _meals = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await api('GET', '/recipes?liked=me') as List;
      if (mounted) setState(() => _meals = list);
    } on ApiError catch (e) {
      if (mounted) {
        setState(
          () => _error = e.status == 401
              ? 'Please log out and log in again'
              : e.message,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Map r) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeDetailScreen(recipe: r, have: const {}),
      ),
    );
    // drop meals that were un-liked on the meal page
    if (mounted) setState(() => _meals.removeWhere((m) => m['liked'] != true));
  }

  @override
  Widget build(BuildContext context) {
    // header + (spinner | error | empty | the meals)
    final header = <Widget>[
      const Text(
        'Favorites ❤️',
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
      ),
      const Text('Meals you liked. Tap ❤️ on any meal to save it here.'),
      const SizedBox(height: 12),
      if (_loading)
        const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_error != null)
        Column(
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Try again')),
          ],
        )
      else if (_meals.isEmpty)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.butter,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            children: [
              Text('🤍', style: TextStyle(fontSize: 48)),
              SizedBox(height: 8),
              Text(
                'No favorites yet.\nOpen a meal and tap the ❤️ at the top to save it.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
    ];
    final showMeals = !_loading && _error == null && _meals.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _load,
      // ListView.builder only builds the cards that are on screen
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: header.length + (showMeals ? _meals.length : 0),
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          final r = _meals[i - header.length] as Map;
          return MealCard(
            recipe: r,
            subtitle: '${r['difficulty']} • ❤️ ${r['like_count'] ?? 0}',
            onTap: () => _open(r),
          );
        },
      ),
    );
  }
}
