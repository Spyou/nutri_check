import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_check/core/errors/exceptions.dart';
import 'package:nutri_check/data/datasources/firebase_datasource.dart';
import 'package:nutri_check/data/repositories/nutrition_repository_impl.dart';

class _Source extends Fake implements FirebaseDataSource {
  _Source({required this.readFails});
  final bool readFails;
  Map<String, dynamic>? written;

  @override
  Future<DocumentSnapshot> getDocument(String c, String id) async =>
      readFails ? throw const ServerException('offline') : _Missing();
  @override
  Future<void> setDocument(String c, String id, Map<String, dynamic> d) async =>
      written = d;
}

// ignore: subtype_of_sealed_class
class _Missing extends Fake implements DocumentSnapshot {
  @override
  bool get exists => false;
}

void main() {
  test('a failed read never overwrites the saved day', () async {
    final source = _Source(readFails: true);
    final result = await NutritionRepositoryImpl(
      firebaseDataSource: source,
    ).editDay('u', DateTime(2026, 12, 31), (d) => d.copyWith(waterIntake: 1));
    expect(result.isFailure, true);
    expect(source.written, null);
  });

  test('a day that does not exist yet is created', () async {
    final source = _Source(readFails: false);
    await NutritionRepositoryImpl(
      firebaseDataSource: source,
    ).editDay('u', DateTime(2026, 12, 31), (d) => d.copyWith(waterIntake: 1));
    expect(source.written?['waterIntake'], 1);
  });
}
