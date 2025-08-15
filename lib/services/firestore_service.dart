import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'users';

  Future<String> createUser(Map<String, dynamic> userData) async {
    // Get the current Firebase Auth user's UID
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception('No authenticated user found');
    }

    final uid = currentUser.uid;

    // Optional phone number uniqueness check
    if (userData.containsKey('phoneNumber') &&
        userData['phoneNumber'] != null &&
        userData['phoneNumber'].toString().isNotEmpty) {
      final existingPhoneUser = await _firestore
          .collection(_collection)
          .where('phoneNumber', isEqualTo: userData['phoneNumber'])
          .limit(1)
          .get();

      if (existingPhoneUser.docs.isNotEmpty) {
        throw Exception('Phone number already in use by another account.');
      }
    }

    // Create document using the Firebase Auth UID
    final userRef = _firestore.collection(_collection).doc(uid);
    await userRef.set(userData);

    // Return the Firebase Auth UID
    return uid;
  }

  Future<bool> userProfileExists(String uid) async {
    final doc = await _firestore.collection(_collection).doc(uid).get();
    return doc.exists;
  }

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _firestore.collection(_collection).doc(uid).get();
    return doc.data();
  }

  // Get all causes
  Future<List<Map<String, dynamic>>> getCauses() async {
    var snapshot = await _firestore.collection("causes").get();
    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  //Get Location
  Future<void> addLocation(double latitude, double longitude) async {
    await _firestore.collection("locations").add({
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
