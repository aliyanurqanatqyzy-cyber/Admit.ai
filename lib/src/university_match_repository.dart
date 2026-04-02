import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app_state.dart';
import 'models.dart';
import 'profile_repository.dart';

class SavedUniversityRecord {
  const SavedUniversityRecord({
    required this.documentId,
    required this.userId,
    required this.sourceUniversityId,
    required this.universityName,
    required this.country,
    required this.program,
    required this.matchType,
    required this.estimatedCost,
    required this.deadline,
    required this.notes,
    required this.priority,
    required this.createdAt,
  });

  final String documentId;
  final String userId;
  final String sourceUniversityId;
  final String universityName;
  final String country;
  final String program;
  final String matchType;
  final String estimatedCost;
  final String deadline;
  final String notes;
  final int priority;
  final DateTime createdAt;

  factory SavedUniversityRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    return SavedUniversityRecord(
      documentId: documentId,
      userId: (json['userId'] as String? ?? '').trim(),
      sourceUniversityId:
          (json['sourceUniversityId'] as String? ??
                  json['universityId'] as String? ??
                  '')
              .trim(),
      universityName: (json['universityName'] as String? ?? '').trim(),
      country: (json['country'] as String? ?? '').trim(),
      program: (json['program'] as String? ?? '').trim(),
      matchType: (json['matchType'] as String? ?? 'match').trim(),
      estimatedCost: (json['estimatedCost'] as String? ?? '').trim(),
      deadline: (json['deadline'] as String? ?? '').trim(),
      notes: (json['notes'] as String? ?? '').trim(),
      priority: json['priority'] as int? ?? 1,
      createdAt: _matchDate(json['createdAt']) ?? DateTime.now(),
    );
  }

  factory SavedUniversityRecord.fromLocal(
    University university, {
    required String userId,
    required int priority,
  }) {
    return SavedUniversityRecord(
      documentId: university.id,
      userId: userId,
      sourceUniversityId: university.id,
      universityName: university.name,
      country: university.country,
      program: university.programs.firstOrNull ?? '',
      matchType: 'match',
      estimatedCost: university.tuition,
      deadline: university.deadline,
      notes: '',
      priority: priority,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'sourceUniversityId': sourceUniversityId,
      'universityName': universityName,
      'country': country,
      'program': program,
      'matchType': matchType,
      'estimatedCost': estimatedCost,
      'deadline': deadline,
      'notes': notes,
      'priority': priority,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class UniversityMatchSnapshot {
  const UniversityMatchSnapshot({
    required this.profile,
    required this.testProgress,
    required this.savedUniversities,
    required this.userId,
    required this.usingFirestoreData,
  });

  final UserProfile profile;
  final TestProgress testProgress;
  final List<SavedUniversityRecord> savedUniversities;
  final String? userId;
  final bool usingFirestoreData;

  factory UniversityMatchSnapshot.fromLocal(AppState state) {
    final fallbackUserId = state.profile.remoteDocumentId.isNotEmpty
        ? state.profile.remoteDocumentId
        : (state.profile.accountEmail.isNotEmpty
              ? state.profile.accountEmail
              : 'local_user');
    return UniversityMatchSnapshot(
      profile: state.profile,
      testProgress: state.testProgress,
      savedUniversities: state.shortlistedUniversities.asMap().entries.map((
        entry,
      ) {
        return SavedUniversityRecord.fromLocal(
          entry.value,
          userId: fallbackUserId,
          priority: entry.key + 1,
        );
      }).toList(),
      userId: fallbackUserId,
      usingFirestoreData: false,
    );
  }
}

class UniversityMatchRepository {
  const UniversityMatchRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Future<String?> resolveUserId(AppState state) {
    return profileRepository.lookupDocumentId(state.profile);
  }

  Stream<UniversityMatchSnapshot> watchMatchSnapshot(AppState state) async* {
    final fallback = UniversityMatchSnapshot.fromLocal(state);
    final userId = await resolveUserId(state);
    if (userId == null || userId.isEmpty) {
      yield fallback;
      return;
    }

    final firestore = await _firestore();
    if (firestore == null) {
      yield fallback;
      return;
    }

    yield* _watchFirestoreSnapshot(
      firestore: firestore,
      userId: userId,
      fallback: fallback,
    );
  }

  Stream<UniversityMatchSnapshot> _watchFirestoreSnapshot({
    required FirebaseFirestore firestore,
    required String userId,
    required UniversityMatchSnapshot fallback,
  }) {
    final controller = StreamController<UniversityMatchSnapshot>();

    StudyProfileRecord? remoteProfile;
    List<SavedUniversityRecord> remoteSavedUniversities = const [];
    var profileLoaded = false;
    var savedLoaded = false;

    void emit() {
      controller.add(
        UniversityMatchSnapshot(
          profile: profileLoaded
              ? (remoteProfile?.profile ?? fallback.profile)
              : fallback.profile,
          testProgress: profileLoaded
              ? (remoteProfile?.testProgress ?? fallback.testProgress)
              : fallback.testProgress,
          savedUniversities: savedLoaded
              ? remoteSavedUniversities
              : fallback.savedUniversities,
          userId: userId,
          usingFirestoreData: true,
        ),
      );
    }

    final subscriptions = <StreamSubscription<dynamic>>[
      profileRepository
          .watchProfile(userId)
          .listen(
            (record) {
              profileLoaded = true;
              remoteProfile = record;
              emit();
            },
            onError: (_) {
              profileLoaded = true;
              remoteProfile = null;
              emit();
            },
          ),
      firestore
          .collection('saved_universities')
          .where('userId', isEqualTo: userId)
          .snapshots()
          .listen(
            (snapshot) {
              savedLoaded = true;
              remoteSavedUniversities =
                  snapshot.docs
                      .map(
                        (doc) => SavedUniversityRecord.fromFirestore(
                          doc.id,
                          doc.data(),
                        ),
                      )
                      .toList()
                    ..sort((a, b) {
                      final priorityCompare = a.priority.compareTo(b.priority);
                      if (priorityCompare != 0) {
                        return priorityCompare;
                      }
                      return a.createdAt.compareTo(b.createdAt);
                    });
              emit();
            },
            onError: (_) {
              savedLoaded = true;
              remoteSavedUniversities = const [];
              emit();
            },
          ),
    ];

    controller.onListen = emit;
    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };

    return controller.stream;
  }

  Future<bool> saveUniversity({
    required String userId,
    required University university,
    required String program,
    required String matchType,
    required String estimatedCost,
    required String deadline,
    String notes = '',
    int priority = 1,
  }) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    await firestore
        .collection('saved_universities')
        .doc(_documentIdFor(userId, university.id))
        .set({
          'userId': userId,
          'sourceUniversityId': university.id,
          'universityName': university.name,
          'country': university.country,
          'program': program,
          'matchType': matchType,
          'estimatedCost': estimatedCost,
          'deadline': deadline,
          'notes': notes,
          'priority': priority,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
    return true;
  }

  Future<bool> updateSavedUniversity({
    required String documentId,
    String? notes,
    int? priority,
  }) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (notes != null) {
      updates['notes'] = notes.trim();
    }
    if (priority != null) {
      updates['priority'] = priority;
    }
    await firestore
        .collection('saved_universities')
        .doc(documentId)
        .update(updates);
    return true;
  }

  Future<bool> deleteSavedUniversity(String documentId) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    await firestore.collection('saved_universities').doc(documentId).delete();
    return true;
  }

  String documentIdFor(String userId, String universityId) {
    return _documentIdFor(userId, universityId);
  }

  String _documentIdFor(String userId, String universityId) {
    final safeUserId = userId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${safeUserId}_$universityId';
  }

  Future<FirebaseFirestore?> _firestore() async {
    try {
      final app = await _firebaseApp();
      if (app == null) {
        return null;
      }
      return FirebaseFirestore.instanceFor(app: app);
    } catch (_) {
      return null;
    }
  }

  Future<FirebaseApp?> _firebaseApp() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        return Firebase.app();
      }
      return await Firebase.initializeApp()
          .then<FirebaseApp?>((app) => app)
          .timeout(const Duration(milliseconds: 500), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }
}

DateTime? _matchDate(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
