import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String get usersCollection => 'users';

  Future<void> createUserData(UserModel user) async {
    try {
      await _firestore
          .collection(usersCollection)
          .doc(user.uid)
          .set(user.toMap());
    } catch (e) {
      throw Exception('Error creating user data: $e');
    }
  }

  Future<UserModel?> getUserData(String uid) async {
    try {
      final DocumentSnapshot doc = await _firestore
          .collection(usersCollection)
          .doc(uid)
          .get();

      if (doc.exists) {
        return UserModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Error getting user data: $e');
    }
  }

  /// Writes only [fields]. Saving a whole cached model here would overwrite
  /// newer values, such as weight, with old or empty ones.
  Future<void> updateUserFields(String uid, Map<String, dynamic> fields) =>
      _firestore
          .collection(usersCollection)
          .doc(uid)
          .set({
            ...fields,
            'updatedAt': DateTime.now().toIso8601String(),
          }, SetOptions(merge: true))
          // Offline it is kept and sent later; don't wait for that.
          .timeout(const Duration(seconds: 3), onTimeout: () {});
}
