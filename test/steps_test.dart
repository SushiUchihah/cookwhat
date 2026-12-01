import 'package:flutter_test/flutter_test.dart';
import 'package:cookwhat/steps.dart';

void main() {
  test('splits numbered steps', () {
    expect(parseSteps('1. Cut\n2. Fry\n\n3) Eat'), ['Cut', 'Fry', 'Eat']);
  });

  test('finds the step time', () {
    expect(stepDuration('Fry 3 minutes until golden'), const Duration(minutes: 3));
    expect(stepDuration('Stir 30 seconds'), const Duration(seconds: 30));
    expect(stepDuration('Fry 5-6 minutes'), const Duration(minutes: 5)); // lower number
    expect(stepDuration('Soak at least 2 hours'), const Duration(hours: 2));
    expect(stepDuration('Boil 2 cups of water, about 3 minutes'), const Duration(minutes: 3));
    expect(stepDuration('Add 1 tbsp soy sauce and 2 eggs'), isNull);
    expect(stepDuration('They keep 3 days in the fridge'), isNull);
  });

  test('formats timers', () {
    expect(clock(90), '1:30');
    expect(clock(3700), '1:01:40');
    expect(shortDuration(const Duration(seconds: 30)), '30 sec');
    expect(shortDuration(const Duration(minutes: 4)), '4 min');
  });
}
