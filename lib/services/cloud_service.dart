import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Firebase is optional. Values come from `--dart-define-from-file`, so no
/// project keys are stored in source code. Without them the app runs locally.
class CloudService {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _bucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  bool available = false;

  Future<void> init() async {
    if (_apiKey.isEmpty || _appId.isEmpty || _projectId.isEmpty) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          messagingSenderId: _senderId,
          projectId: _projectId,
          storageBucket: _bucket,
        ),
      );
      available = true;
    } catch (_) {
      available = false;
    }
  }

  User? get user => available ? FirebaseAuth.instance.currentUser : null;

  Future<void> signIn(String email, String password) => FirebaseAuth.instance
      .signInWithEmailAndPassword(email: email, password: password);

  Future<void> register(String name, String email, String password) async {
    final c = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);
    await c.user?.updateDisplayName(name);
    await setDoc('profile', 'main', {'name': name, 'email': email});
  }

  Future<void> signInWithGoogle() =>
      FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());

  Future<void> resetPassword(String email) =>
      FirebaseAuth.instance.sendPasswordResetEmail(email: email);

  Future<void> signOut() async {
    if (available) await FirebaseAuth.instance.signOut();
  }

  CollectionReference<Map<String, dynamic>>? _collection(String name) {
    final u = user;
    if (u == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).collection(name);
  }

  /// Firestore queues writes while offline, so callers need not wait.
  Future<void> setDoc(String collection, String id, Map<String, dynamic> data) async {
    await _collection(collection)?.doc(id).set(data);
  }

  Future<void> upload(String folder, String name, File file) async {
    final u = user;
    if (u == null) return;
    await FirebaseStorage.instance.ref('users/${u.uid}/$folder/$name').putFile(file);
  }

  Future<void> remove(String collection, String id, String file) async {
    final u = user;
    if (u == null) return;
    await _collection(collection)?.doc(id).delete();
    try {
      await FirebaseStorage.instance.ref('users/${u.uid}/$collection/$file').delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  Future<void> deleteAllData() async {
    final u = user;
    if (u == null) return;
    for (final name in ['photos', 'inspirations']) {
      final list = await FirebaseStorage.instance.ref('users/${u.uid}/$name').listAll();
      for (final item in list.items) {
        await item.delete();
      }
    }
    for (final name in ['photos', 'inspirations', 'sessions', 'profile', 'preferences']) {
      final snapshot = await _collection(name)!.get();
      for (final doc in snapshot.docs) {
        await doc.reference.delete();
      }
    }
  }
}
