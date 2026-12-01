import 'package:cookwhat/utils.dart';

/// One ingredient line of a recipe, as sent by the API in `items`.
class RecipeItem {
  final String name;
  final String role; // main | required | optional
  final int? group; // same number = "any one of these"
  final String? substitute; // what to use instead
  final bool seasoning; // asked when the meal is opened, not typed by the student

  RecipeItem.fromJson(Map j)
      : name = '${j['name']}',
        role = '${j['role'] ?? 'required'}',
        group = j['swap_group'] == null ? null : int.tryParse('${j['swap_group']}'),
        substitute = (j['substitute'] == null || '${j['substitute']}'.isEmpty)
            ? null
            : '${j['substitute']}',
        seasoning = j['is_seasoning'] == true;

  bool get isMain => role == 'main';
  bool get isOptional => role == 'optional';
}

List<RecipeItem> recipeItems(Map r) =>
    ((r['items'] as List?) ?? []).map((j) => RecipeItem.fromJson(j as Map)).toList();

/// Food the recipe really needs. Each slot is one ingredient, or a swap group
/// where any one of the options is enough (chicken OR pork OR shrimp).
List<List<RecipeItem>> requiredSlots(List<RecipeItem> items) {
  final slots = <List<RecipeItem>>[];
  final groups = <int, List<RecipeItem>>{};
  for (final i in items) {
    if (i.seasoning || i.isOptional) continue;
    if (i.group == null) {
      slots.add([i]);
    } else {
      groups.putIfAbsent(i.group!, () {
        final slot = <RecipeItem>[];
        slots.add(slot);
        return slot;
      }).add(i);
    }
  }
  return slots;
}

String slotLabel(List<RecipeItem> slot) => slot.map((i) => cap(i.name)).join(' or ');

/// Result tiers, best first.
enum Tier {
  perfect, // uses everything you have, nothing to buy
  cookNow, // nothing to buy, uses some of what you have
  usesAllBuyMore, // uses everything you have, but you must buy something
  partial, // uses some of what you have and you must buy something
}

class RecipeMatch {
  final Map recipe;
  final List<List<RecipeItem>> missing; // required food the student doesn't have
  final List<String> used; // the student's ingredients this meal uses
  final int haveCount; // how many (known) ingredients the student entered
  final bool mainHit; // one of the student's ingredients is the star of this meal
  RecipeMatch(this.recipe, this.missing, this.used, this.haveCount, this.mainHit);

  bool get usesAll => used.length == haveCount;
  Tier get tier => missing.isEmpty
      ? (usesAll ? Tier.perfect : Tier.cookNow)
      : (usesAll ? Tier.usesAllBuyMore : Tier.partial);
  int get minutes => ((recipe['cook_minutes'] ?? 0) as num).toInt();
  int get difficulty => const {'Easy': 0, 'Medium': 1, 'Hard': 2}[recipe['difficulty']] ?? 1;
}

/// Ingredient families from the /ingredients list (parent_id = "type of").
/// For each ingredient: the names that count as having it.
///   "chicken"        -> chicken + every type of chicken (you have *some* chicken)
///   "chicken breast" -> chicken breast + chicken (fine for a recipe that just says "chicken")
/// Sister types don't count: chicken breast is not chicken drumstick.
Map<String, Set<String>> buildFamilies(List<dynamic> ingredients) {
  final nameById = {for (final i in ingredients) i['id']: '${i['name']}'};
  final family = <String, Set<String>>{};
  for (final i in ingredients) {
    final name = '${i['name']}';
    final parent = nameById[i['parent_id']];
    if (parent == null) continue;
    family.putIfAbsent(name, () => {name}).add(parent);
    family.putIfAbsent(parent, () => {parent}).add(name);
  }
  return family;
}

Set<String> _relatives(String h, Map<String, Set<String>> family) => family[h] ?? {h};

/// Everything the student's ingredients count as, for ✓ marks on the meal page.
Set<String> expandHave(Set<String> have, Map<String, Set<String>> family) =>
    {for (final h in have) ..._relatives(h, family)};

/// Returns null when the student picked ingredients and this meal uses none of them.
/// [have] should only hold known ingredient names (unknown words are ignored by the caller).
RecipeMatch? matchRecipe(Map r, Set<String> have,
    [Map<String, Set<String>> family = const {}]) {
  final items = recipeItems(r);
  final expanded = expandHave(have, family);
  final missing =
      requiredSlots(items).where((s) => !s.any((i) => expanded.contains(i.name))).toList();
  // Which of the student's own ingredients this meal uses (in the student's words)
  final used = have
      .where((h) => items.any((i) => !i.seasoning && _relatives(h, family).contains(i.name)))
      .toList();
  if (have.isNotEmpty && used.isEmpty) return null;
  final mainHit = items.any((i) => i.isMain && expanded.contains(i.name));
  return RecipeMatch(r, missing, used, have.length, mainHit);
}

/// Best first:
///  1. tier (perfect > cook now > uses all but buy > partial)
///  2. uses more of your ingredients
///  3. your ingredient is the main one (typing "tomato" favours Tomato Pasta over Tom Yum)
///  4. fewer things to buy
///  5. easier, then quicker
int compareMatches(RecipeMatch a, RecipeMatch b) {
  var c = a.tier.index.compareTo(b.tier.index);
  if (c != 0) return c;
  c = b.used.length.compareTo(a.used.length);
  if (c != 0) return c;
  if (a.mainHit != b.mainHit) return a.mainHit ? -1 : 1;
  c = a.missing.length.compareTo(b.missing.length);
  if (c != 0) return c;
  c = a.difficulty.compareTo(b.difficulty);
  if (c != 0) return c;
  c = a.minutes.compareTo(b.minutes);
  if (c != 0) return c;
  // last tie-breaker: better rated meals first
  final ra = (a.recipe['avg_rating'] as num?) ?? 0, rb = (b.recipe['avg_rating'] as num?) ?? 0;
  return rb.compareTo(ra);
}
