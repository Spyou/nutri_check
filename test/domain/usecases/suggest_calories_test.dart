import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_check/domain/usecases/suggest_calories.dart';

void main() {
  int of(String gender, String activity) => suggestCalories(
    weightKg: 70,
    heightCm: 175,
    age: 25,
    gender: gender,
    activity: activity,
  );

  test('Mifflin-St Jeor times activity, to the nearest 10', () {
    expect(of('Male', 'moderate'), 2590); // 1673.75 x 1.55
    expect(of('Female', 'sedentary'), 1810); // 1507.75 x 1.2
    expect(of('Other', 'unknown'), of('Other', 'moderate'));
  });
}
