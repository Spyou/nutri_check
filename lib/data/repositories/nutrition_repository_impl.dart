import '../../core/config/app_config.dart';
import '../../core/errors/exceptions.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/daily_intake.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../datasources/firebase_datasource.dart';
import '../mappers/nutrition_mapper.dart';
import '../models/nutrition_entry_model.dart';

class NutritionRepositoryImpl implements NutritionRepository {
  final FirebaseDataSource _firebaseDataSource;

  NutritionRepositoryImpl({required FirebaseDataSource firebaseDataSource})
    : _firebaseDataSource = firebaseDataSource;

  String _docId(String userId, DateTime date) =>
      '${userId}_${_formatDate(date)}';

  String _formatDate(DateTime date) =>
      '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';

  @override
  Future<Result<DailyIntake>> getDailyIntake(
    String userId,
    DateTime date,
  ) async {
    try {
      final docId = _docId(userId, date);
      final doc = await _firebaseDataSource.getDocument(
        AppConfig.nutritionCollection,
        docId,
      );
      if (!doc.exists) {
        return Result.failure(
          NotFoundFailure(message: 'Daily intake not found for $docId'),
        );
      }
      final model = NutritionEntryModel.fromFirestore(doc);
      return Result.success(NutritionMapper.toDomain(model));
    } on ServerException catch (e) {
      return Result.failure(ServerFailure(message: e.message));
    } catch (e) {
      return Result.failure(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Result<List<DailyIntake>>> getIntakeBetween(
    String userId,
    DateTime start,
    DateTime end,
  ) async {
    try {
      final docs = await _firebaseDataSource.queryDocuments(
        AppConfig.nutritionCollection,
        field: 'userId',
        isEqualTo: userId,
        rangeField: 'date',
        rangeStart: start.toIso8601String(),
        rangeEnd: end.toIso8601String(),
        orderBy: 'date',
      );
      final intakes = docs.docs
          .map(
            (doc) => NutritionMapper.toDomain(
              NutritionEntryModel.fromFirestore(doc),
            ),
          )
          .toList();
      return Result.success(intakes);
    } on ServerException catch (e) {
      return Result.failure(ServerFailure(message: e.message));
    } catch (e) {
      return Result.failure(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<DailyIntake> watchDailyIntake(String userId, DateTime date) {
    final docId = _docId(userId, date);
    return _firebaseDataSource
        .watchDocument(AppConfig.nutritionCollection, docId)
        .map((doc) {
          if (!doc.exists) {
            return DailyIntake(id: docId, userId: userId, date: date);
          }
          final model = NutritionEntryModel.fromFirestore(doc);
          return NutritionMapper.toDomain(model);
        });
  }

  @override
  Future<Result<void>> saveDailyIntake(DailyIntake intake) async {
    try {
      final model = NutritionMapper.toModel(intake);
      await _firebaseDataSource.setDocument(
        AppConfig.nutritionCollection,
        model.id,
        model.toMap(),
      );
      return const Result.success(null);
    } on ServerException catch (e) {
      return Result.failure(ServerFailure(message: e.message));
    } catch (e) {
      return Result.failure(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Result<DailyIntake>> editDay(
    String userId,
    DateTime date,
    DailyIntake Function(DailyIntake) change,
  ) async {
    final current = await getDailyIntake(userId, date);
    // Only a missing document means an empty day. Treating any failed read as
    // empty would overwrite the saved meals.
    if (current.isFailure && current.failure is! NotFoundFailure) {
      return Result.failure(current.failure);
    }
    final before = current.isSuccess
        ? current.value
        : DailyIntake(id: _docId(userId, date), userId: userId, date: date);
    final saved = await saveDailyIntake(change(before));
    return saved.isSuccess
        ? Result.success(before)
        : Result.failure(saved.failure);
  }

  @override
  Future<Result<void>> clearAllMeals(String userId) async {
    try {
      final docs = await _firebaseDataSource.queryDocuments(
        AppConfig.nutritionCollection,
        field: 'userId',
        isEqualTo: userId,
      );
      await _firebaseDataSource.batchDelete(
        AppConfig.nutritionCollection,
        docs.docs.map((d) => d.id).toList(),
      );
      return const Result.success(null);
    } catch (e) {
      return Result.failure(ServerFailure(message: e.toString()));
    }
  }
}
