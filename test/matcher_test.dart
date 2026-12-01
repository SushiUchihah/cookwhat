import 'package:flutter_test/flutter_test.dart';
import 'package:cookwhat/matcher.dart';

Map recipe(String name, List<List<dynamic>> items, {int min = 10}) => {
      'name': name,
      'cook_minutes': min,
      'items': [
        for (final i in items)
          {
            'name': i[0],
            'role': i[1],
            'swap_group': i.length > 2 ? i[2] : null,
            'is_seasoning': i.length > 3 ? i[3] : false,
          }
      ],
    };

void main() {
  final tomatoPasta = recipe('Tomato Pasta', [
    ['tomato', 'main'], ['pasta', 'required'], ['salt', 'required', null, true],
  ]);
  final tomatoEgg = recipe('Tomato Egg Stir-fry', [
    ['egg', 'main'], ['tomato', 'required'],
  ]);
  final tomYum = recipe('Tom Yum', [
    ['shrimp', 'required', 1], ['chicken', 'required', 1], ['mushroom', 'required'],
    ['tomato', 'optional'],
  ]);
  final noodles = recipe('Noodles', [['instant noodles', 'main']]);

  List<RecipeMatch> rank(Set<String> have, List<Map> rs) =>
      rs.map((r) => matchRecipe(r, have)).whereType<RecipeMatch>().toList()
        ..sort(compareMatches);

  test('meals that do not use your ingredients are hidden', () {
    expect(matchRecipe(noodles, {'tomato'}), isNull);
  });

  test('typing tomato: tomato-as-main first, tomato-as-optional last', () {
    final names = rank({'tomato'}, [tomYum, tomatoEgg, tomatoPasta])
        .map((m) => m.recipe['name'])
        .toList();
    expect(names, ['Tomato Pasta', 'Tomato Egg Stir-fry', 'Tom Yum']);
  });

  test('cook-now meals come before meals you must shop for', () {
    final names = rank({'tomato', 'egg'}, [tomatoPasta, tomatoEgg])
        .map((m) => m.recipe['name'])
        .toList();
    expect(names.first, 'Tomato Egg Stir-fry');
  });

  test('tiers: perfect > cook now > uses all but buy > partial', () {
    final have = {'chicken', 'egg', 'mushroom'};
    final perfect = recipe('Perfect', [['chicken', 'main'], ['egg', 'required'], ['mushroom', 'optional']]);
    final cookNow = recipe('Cook now', [['egg', 'main']]);
    final allBuy = recipe('All but buy', [
      ['chicken', 'main'], ['egg', 'required'], ['mushroom', 'required'], ['rice', 'required'],
    ]);
    final partial = recipe('Partial', [['egg', 'main'], ['bread', 'required']]);
    final ranked = rank(have, [partial, allBuy, cookNow, perfect]);
    expect(ranked.map((m) => m.recipe['name']), ['Perfect', 'Cook now', 'All but buy', 'Partial']);
    expect(ranked.map((m) => m.tier),
        [Tier.perfect, Tier.cookNow, Tier.usesAllBuyMore, Tier.partial]);
  });

  test('inside a tier: more of your ingredients, then easier, then quicker', () {
    final have = {'egg', 'rice', 'onion'};
    final usesTwo = recipe('Uses two', [['egg', 'main'], ['rice', 'required']], min: 20);
    final slowEasy = recipe('Slow', [['egg', 'main']], min: 15);
    final fastEasy = recipe('Fast', [['egg', 'main']], min: 5);
    final fastHard = recipe('Hard', [['egg', 'main']], min: 3)..['difficulty'] = 'Hard';
    final names = rank(have, [fastHard, slowEasy, fastEasy, usesTwo])
        .map((m) => m.recipe['name'])
        .toList();
    expect(names, ['Uses two', 'Fast', 'Slow', 'Hard']);
  });

  test('chicken types: "chicken" fits any cut, a cut fits plain "chicken" but not other cuts', () {
    final family = buildFamilies([
      {'id': 1, 'name': 'chicken', 'parent_id': null},
      {'id': 2, 'name': 'chicken breast', 'parent_id': 1},
      {'id': 3, 'name': 'chicken drumstick', 'parent_id': 1},
    ]);
    final plain = recipe('Plain chicken', [['chicken', 'main']]);
    final drums = recipe('Drumsticks', [['chicken drumstick', 'main']]);
    final eitherCut = recipe('Breast or drumstick', [
      ['chicken breast', 'main', 1], ['chicken drumstick', 'main', 1],
    ]);

    // typed just "chicken": everything with chicken can be cooked
    for (final r in [plain, drums, eitherCut]) {
      expect(matchRecipe(r, {'chicken'}, family)!.missing, isEmpty);
    }
    // typed "chicken breast": plain chicken and the swap group work, drumsticks must be bought
    expect(matchRecipe(plain, {'chicken breast'}, family)!.missing, isEmpty);
    expect(matchRecipe(eitherCut, {'chicken breast'}, family)!.missing, isEmpty);
    expect(matchRecipe(drums, {'chicken breast'}, family), isNull); // doesn't use your breast at all
    // "uses 1 of your 1" counts the student's own word once, even with two cuts in the recipe
    final m = matchRecipe(eitherCut, {'chicken'}, family)!;
    expect(m.used, ['chicken']);
    expect(m.tier, Tier.perfect);
  });

  test('seasonings never count as missing; swap group needs only one', () {
    final m = matchRecipe(tomYum, {'chicken', 'mushroom'})!;
    expect(m.missing, isEmpty);
    expect(matchRecipe(tomatoPasta, {'tomato', 'pasta'})!.missing, isEmpty);
  });
}
