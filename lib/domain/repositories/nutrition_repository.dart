import '../../core/utils/result.dart';
import '../entities/daily_intake.dart';

abstract class NutritionRepository {
  Future<Result<DailyIntake>> getDailyIntake(String userId, DateTime date);
  Future<Result<List<DailyIntake>>> getIntakeBetween(
    String userId,
    DateTime start,
    DateTime end,
  );
  Stream<DailyIntake> watchDailyIntake(String userId, DateTime date);
  Future<Result<void>> saveDailyIntake(DailyIntake intake);

  /// Reads the saved day, applies [change] and saves it. Every edit to a day
  /// goes through here. Returns the day as it was before, for undo.
  Future<Result<DailyIntake>> editDay(
    String userId,
    DateTime date,
    DailyIntake Function(DailyIntake) change,
  );
  Future<Result<void>> clearAllMeals(String userId);
}
