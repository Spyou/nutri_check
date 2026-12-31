/// How active someone is, by the key saved on their profile.
const activityLevels = {
  'sedentary': ('Sedentary', 'Little or no exercise', 1.2),
  'light': ('Light', 'Light exercise 1 to 3 days a week', 1.375),
  'moderate': ('Moderate', 'Moderate exercise 3 to 5 days a week', 1.55),
  'active': ('Active', 'Heavy exercise 6 to 7 days a week', 1.725),
  'very_active': ('Very active', 'Very heavy, or twice a day', 1.9),
};

/// Calories a day to keep the same weight, to the nearest 10.
/// Mifflin-St Jeor, times how active the person is.
int suggestCalories({
  required double weightKg,
  required double heightCm,
  required int age,
  required String gender,
  required String activity,
}) {
  final offset = switch (gender.toLowerCase()) {
    'male' => 5,
    'female' => -161,
    _ => -78, // Halfway between the two.
  };
  final resting = 10 * weightKg + 6.25 * heightCm - 5 * age + offset;
  final factor = (activityLevels[activity] ?? activityLevels['moderate']!).$3;
  return (resting * factor / 10).round() * 10;
}
