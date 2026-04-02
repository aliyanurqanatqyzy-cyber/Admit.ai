import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_state.dart';
import 'firebase_bootstrap.dart';
import 'profile_repository.dart';

enum GuidanceRole { user, assistant }

class GuidanceMessageRecord {
  const GuidanceMessageRecord({
    required this.documentId,
    required this.userId,
    required this.question,
    required this.answer,
    required this.createdAt,
  });

  final String documentId;
  final String userId;
  final String question;
  final String answer;
  final DateTime createdAt;

  factory GuidanceMessageRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    return GuidanceMessageRecord(
      documentId: documentId,
      userId: (json['userId'] as String? ?? '').trim(),
      question: (json['question'] as String? ?? '').trim(),
      answer: (json['answer'] as String? ?? '').trim(),
      createdAt:
          _guidanceDate(
            json['createdAt'] ?? json['updatedAt'] ?? json['timestamp'],
          ) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'question': question,
      'answer': answer,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class GuidanceHistorySnapshot {
  const GuidanceHistorySnapshot({
    required this.history,
    required this.userId,
    required this.usingFirestoreData,
  });

  final List<GuidanceMessageRecord> history;
  final String? userId;
  final bool usingFirestoreData;

  factory GuidanceHistorySnapshot.empty({String? userId}) {
    return GuidanceHistorySnapshot(
      history: const [],
      userId: userId,
      usingFirestoreData: false,
    );
  }
}

class AiGuidanceRepository {
  const AiGuidanceRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Future<String?> resolveUserId(AppState state) {
    return profileRepository.lookupDocumentId(state.profile);
  }

  Stream<GuidanceHistorySnapshot> watchHistory(AppState state) async* {
    final userId = await resolveUserId(state);
    final firestore = await _firestore();
    if (userId == null || userId.isEmpty || firestore == null) {
      yield GuidanceHistorySnapshot.empty(userId: userId);
      return;
    }

    yield* firestore
        .collection('guidance_history')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final history =
              snapshot.docs
                  .map(
                    (doc) =>
                        GuidanceMessageRecord.fromFirestore(doc.id, doc.data()),
                  )
                  .toList()
                ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
          return GuidanceHistorySnapshot(
            history: history,
            userId: userId,
            usingFirestoreData: true,
          );
        });
  }

  Future<bool> saveExchange({
    required String userId,
    required String question,
    required String answer,
  }) async {
    final firestore = await _firestore();
    if (firestore == null || userId.isEmpty) {
      return false;
    }

    final documentId = 'guidance_${DateTime.now().microsecondsSinceEpoch}';
    await firestore
        .collection('guidance_history')
        .doc(documentId)
        .set(
          GuidanceMessageRecord(
            documentId: documentId,
            userId: userId,
            question: question,
            answer: answer,
            createdAt: DateTime.now(),
          ).toFirestore(),
          SetOptions(merge: true),
        );
    return true;
  }

  Future<FirebaseFirestore?> _firestore() async {
    final app = await ensureFirebaseApp();
    if (app == null) {
      return null;
    }
    return FirebaseFirestore.instanceFor(app: app);
  }
}

DateTime? _guidanceDate(dynamic value) {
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
