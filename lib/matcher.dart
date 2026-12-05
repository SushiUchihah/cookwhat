import 'package:cookwhat/utils.dart';

class RecipeItem {
  final String name;
  final String role;
  final int? group;
  final String? substitute;
  final bool seasoning;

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

enum Tier {
  perfect,
  cookNow,
  usesAllBuyMore,
  partial,
}

class RecipeMatch {
  final Map recipe;
  final List<List<RecipeItem>> missing;
  final List<String> used;
  final int haveCount;
  final bool mainHit;
  RecipeMatch(this.recipe, this.missing, this.used, this.haveCount, this.mainHit);

  bool get usesAll => used.length == haveCount;
  Tier get tier => missing.isEmpty
      ? (usesAll ? Tier.perfect : Tier.cookNow)
      : (usesAll ? Tier.usesAllBuyMore : Tier.partial);
  int get minutes => ((recipe['cook_minutes'] ?? 0) as num).toInt();
  int get difficulty => const {'Easy': 0, 'Medium': 1, 'Hard': 2}[recipe['difficulty']] ?? 1;
}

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

Set<String> expandHave(Set<String> have, Map<String, Set<String>> family) =>
    {for (final h in have) ..._relatives(h, family)};

RecipeMatch? matchRecipe(Map r, Set<String> have,
    [Map<String, Set<String>> family = const {}]) {
  final items = recipeItems(r);
  final expanded = expandHave(have, family);
  final missing =
      requiredSlots(items).where((s) => !s.any((i) => expanded.contains(i.name))).toList();
  final used = have
      .where((h) => items.any((i) => !i.seasoning && _relatives(h, family).contains(i.name)))
      .toList();
  if (have.isNotEmpty && used.isEmpty) return null;
  final mainHit = items.any((i) => i.isMain && expanded.contains(i.name));
  return RecipeMatch(r, missing, used, have.length, mainHit);
}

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
  final ra = (a.recipe['avg_rating'] as num?) ?? 0, rb = (b.recipe['avg_rating'] as num?) ?? 0;
  return rb.compareTo(ra);
}
