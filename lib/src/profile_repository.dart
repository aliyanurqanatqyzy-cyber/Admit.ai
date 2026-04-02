import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_bootstrap.dart';
import 'models.dart';

class StudyProfileRecord {
  const StudyProfileRecord({
    required this.documentId,
    required this.profile,
    required this.testProgress,
  });

  final String documentId;
  final UserProfile profile;
  final TestProgress testProgress;

  factory StudyProfileRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    final rawProfile = json['profile'] as Map<String, dynamic>? ?? json;
    final rawTest =
        json['testProgress'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return StudyProfileRecord(
      documentId: documentId,
      profile: UserProfile.fromJson({
        ...rawProfile,
        'remoteDocumentId':
            rawProfile['remoteDocumentId'] as String? ?? documentId,
      }),
      testProgress: TestProgress.fromJson(rawTest),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'profile': profile.toJson(),
      'testProgress': testProgress.toJson(),
      'accountEmail': profile.accountEmail,
      'onboardingCompleted': profile.onboardingCompleted,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class UserProfileRepository {
  const UserProfileRepository();

  static const String collectionName = 'user_profiles';
  static const String usersCollectionName = 'users';

  Future<String?> lookupDocumentId(UserProfile profile) async {
    final clients = await _clients();
    final currentUserId = clients?.auth.currentUser?.uid;
    if (currentUserId != null && currentUserId.isNotEmpty) {
      return currentUserId;
    }
    if (profile.remoteDocumentId.isNotEmpty) {
      return profile.remoteDocumentId;
    }
    if (profile.accountEmail.isNotEmpty) {
      return _emailSlug(profile.accountEmail);
    }
    return null;
  }

  Future<String?> resolveDocumentId(UserProfile profile) async {
    final existingDocumentId = await lookupDocumentId(profile);
    if (existingDocumentId != null && existingDocumentId.isNotEmpty) {
      return existingDocumentId;
    }
    if (profile.accountEmail.isNotEmpty) {
      return _emailSlug(profile.accountEmail);
    }
    return 'guest_${DateTime.now().microsecondsSinceEpoch}';
  }

  Stream<StudyProfileRecord?> watchProfile(String documentId) async* {
    final clients = await _clients();
    if (clients == null) {
      yield null;
      return;
    }

    yield* clients.firestore
        .collection(collectionName)
        .doc(documentId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (!snapshot.exists || data == null) {
            return null;
          }
          return StudyProfileRecord.fromFirestore(snapshot.id, data);
        });
  }

  Future<StudyProfileRecord?> fetchProfile(String documentId) async {
    final clients = await _clients();
    if (clients == null) {
      return null;
    }

    final snapshot = await clients.firestore
        .collection(collectionName)
        .doc(documentId)
        .get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      return null;
    }
    return StudyProfileRecord.fromFirestore(snapshot.id, data);
  }

  Future<String?> saveProfile({
    required UserProfile profile,
    required TestProgress testProgress,
  }) async {
    final clients = await _clients();
    if (clients == null) {
      return null;
    }

    final documentId = await resolveDocumentId(profile);
    if (documentId == null || documentId.isEmpty) {
      return null;
    }

    final record = StudyProfileRecord(
      documentId: documentId,
      profile: profile.copyWith(remoteDocumentId: documentId),
      testProgress: testProgress,
    );

    await clients.firestore
        .collection(collectionName)
        .doc(documentId)
        .set(record.toFirestore(), SetOptions(merge: true));

    await saveUserProfile(
      fullName: record.profile.fullName,
      email: record.profile.accountEmail,
      targetCountry: record.profile.targetCountry,
      degreeLevel: record.profile.degreeLevel.name,
      intendedMajor: record.profile.intendedMajor,
      budget: record.profile.totalBudget,
      englishLevel: record.profile.englishLevel,
      applicationStage: record.profile.applicationStatus.name,
      testStatus: record.testProgress.status.name,
      onboardingCompleted: record.profile.onboardingCompleted,
    );

    return documentId;
  }

  Future<void> saveUserProfile({
    required String fullName,
    required String email,
    required String targetCountry,
    required String degreeLevel,
    required String intendedMajor,
    required String budget,
    required String englishLevel,
    required String applicationStage,
    String testStatus = '',
    bool onboardingCompleted = true,
  }) async {
    final clients = await _clients();
    final user = clients?.auth.currentUser;
    if (clients == null || user == null) {
      return;
    }

    await clients.firestore.collection(usersCollectionName).doc(user.uid).set({
      'uid': user.uid,
      'userId': user.uid,
      'fullName': fullName,
      'email': email.isEmpty ? (user.email ?? '') : email,
      'targetCountry': targetCountry,
      'degreeLevel': degreeLevel,
      'intendedMajor': intendedMajor,
      'budget': budget,
      'totalBudget': budget,
      'englishLevel': englishLevel,
      'testStatus': testStatus,
      'applicationStage': applicationStage,
      'applicationStatus': applicationStage,
      'onboardingCompleted': onboardingCompleted,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteProfile(String documentId) async {
    final clients = await _clients();
    if (clients == null || documentId.isEmpty) {
      return;
    }

    await clients.firestore.collection(collectionName).doc(documentId).delete();
  }

  Future<_FirebaseClients?> _clients() async {
    try {
      final app = await _firebaseApp();
      if (app == null) {
        return null;
      }
      return _FirebaseClients(
        auth: FirebaseAuth.instanceFor(app: app),
        firestore: FirebaseFirestore.instanceFor(app: app),
      );
    } catch (_) {
      return null;
    }
  }

  Future<FirebaseApp?> _firebaseApp() async {
    try {
      return await ensureFirebaseApp()
          .then<FirebaseApp?>((app) => app)
          .timeout(const Duration(milliseconds: 500), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  String _emailSlug(String value) {
    final normalized = value.toLowerCase().trim();
    return normalized.replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  }
}

class _FirebaseClients {
  const _FirebaseClients({required this.auth, required this.firestore});

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
}
