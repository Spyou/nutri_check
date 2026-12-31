import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_check/domain/usecases/current_streak.dart';

void main() {
  final today = DateTime(2027, 1, 2, 9);
  DateTime ago(int n) => DateTime(2027, 1, 2 - n, 20);

  test('continues across a month and year boundary', () {
    expect(currentStreak([for (var i = 0; i < 40; i++) ago(i)], today), 40);
  });
  test('today not logged yet keeps the streak', () {
    expect(currentStreak([ago(1), ago(2)], today), 2);
  });
  test('a missed day ends it', () {
    expect(currentStreak([ago(0), ago(2), ago(3)], today), 1);
    expect(currentStreak([ago(2), ago(3)], today), 0);
  });
  test('duplicates count once and empty is zero', () {
    expect(currentStreak([ago(0), ago(0)], today), 1);
    expect(currentStreak([], today), 0);
  });
}
