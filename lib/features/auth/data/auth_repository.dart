import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';

abstract class AuthRepository {
  Stream<User?> authStateChanges();
  Stream<UserProfile?> watchUserProfile(String uid);
  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String displayName,
    required String major,
  });
  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  FirebaseAuthRepository(this._auth, this._firestore);

  @override
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  @override
  Stream<UserProfile?> watchUserProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return UserProfile.fromMap(snap.id, snap.data()!);
    });
  }

  @override
  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String displayName,
    required String major,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;
    final profile = UserProfile(
      uid: uid,
      displayName: displayName.trim(),
      email: email.trim(),
      major: major.trim(),
      role: UserRole.student, // Always student on signup; promote via Console/Admin
    );
    await _firestore.collection('users').doc(uid).set({
      ...profile.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return profile;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();
}