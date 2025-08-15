import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as path;

class FirebaseService {
  /// Upload image to Firebase Storage and return download URL
  /// [type] can be 'events' or 'users'
  /// For 'users', the image is overwritten if it already exists (so each user has only one profile photo)
  static Future<String> uploadImageToStorage(File imageFile, String type,
      {String? userId}) async {
    String fileName;

    if (type == 'users') {
      if (userId == null) {
        throw Exception("User ID must be provided for profile photo uploads.");
      }
      // For user profile, always overwrite existing image
      fileName = 'users/$userId${path.extension(imageFile.path)}';
    } else {
      // For events (or other types), generate unique filename
      fileName =
          '$type/${DateTime.now().millisecondsSinceEpoch}${path.extension(imageFile.path)}';
    }

    final ref = FirebaseStorage.instance.ref().child(fileName);
    await ref.putFile(imageFile);
    return await ref.getDownloadURL();
  }

  /// Save event details to Firestore
  static Future<void> saveEventToFirestore(Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('events').add(data);
  }

  /// Save user profile data to Firestore
  static Future<void> saveUserProfileToFirestore(
      String userId, Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('users').doc(userId).set(data);
  }
}
