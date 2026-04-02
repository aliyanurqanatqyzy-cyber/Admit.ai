import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_state.dart';
import 'firebase_bootstrap.dart';
import 'profile_repository.dart';

enum AdmissionDeadlineType {
  application,
  scholarship,
  languageTest,
  documentRequest,
  visaReminder,
}

AdmissionDeadlineType admissionDeadlineTypeFromName(String? value) {
  return AdmissionDeadlineType.values.firstWhere(
    (item) => item.name == value,
    orElse: () => AdmissionDeadlineType.application,
  );
}

extension AdmissionDeadlineTypeLabel on AdmissionDeadlineType {
  String get label {
    switch (this) {
      case AdmissionDeadlineType.application:
        return 'Application';
      case AdmissionDeadlineType.scholarship:
        return 'Scholarship';
      case AdmissionDeadlineType.languageTest:
        return 'Language test';
      case AdmissionDeadlineType.documentRequest:
        return 'Document request';
      case AdmissionDeadlineType.visaReminder:
        return 'Visa reminder';
    }
  }
}

enum DeadlineEntryStatus { upcoming, completed }

DeadlineEntryStatus deadlineEntryStatusFromName(String? value) {
  return DeadlineEntryStatus.values.firstWhere(
    (item) => item.name == value,
    orElse: () => DeadlineEntryStatus.upcoming,
  );
}

class DeadlineRecord {
  const DeadlineRecord({
    required this.documentId,
    required this.userId,
    required this.title,
    required this.description,
    required this.date,
    required this.type,
    required this.status,
    required this.reminderLabel,
    this.createdAt,
  });

  final String documentId;
  final String userId;
  final String title;
  final String description;
  final DateTime date;
  final AdmissionDeadlineType type;
  final DeadlineEntryStatus status;
  final String reminderLabel;
  final DateTime? createdAt;

  bool get isCompleted => status == DeadlineEntryStatus.completed;

  DeadlineRecord copyWith({
    String? documentId,
    String? userId,
    String? title,
    String? description,
    DateTime? date,
    AdmissionDeadlineType? type,
    DeadlineEntryStatus? status,
    String? reminderLabel,
    DateTime? createdAt,
  }) {
    return DeadlineRecord(
      documentId: documentId ?? this.documentId,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description,
      date: date ?? this.date,
      type: type ?? this.type,
      status: status ?? this.status,
      reminderLabel: reminderLabel ?? this.reminderLabel,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory DeadlineRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    final completed =
        json['completed'] as bool? ??
        json['isCompleted'] as bool? ??
        deadlineEntryStatusFromName(json['status'] as String?) ==
            DeadlineEntryStatus.completed;
    return DeadlineRecord(
      documentId: documentId,
      userId: (json['userId'] as String? ?? '').trim(),
      title: (json['title'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      date: _deadlineDate(json['date']) ?? DateTime.now(),
      type: admissionDeadlineTypeFromName(json['type'] as String?),
      status: completed
          ? DeadlineEntryStatus.completed
          : DeadlineEntryStatus.upcoming,
      reminderLabel: (json['reminderLabel'] as String? ?? '').trim(),
      createdAt: _deadlineDate(json['createdAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'title': title,
      'description': description,
      'date': Timestamp.fromDate(date),
      'type': type.name,
      'status': status.name,
      'completed': isCompleted,
      'isCompleted': isCompleted,
      'reminderLabel': reminderLabel,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class DeadlinesSnapshot {
  const DeadlinesSnapshot({
    required this.deadlines,
    required this.userId,
    required this.usingFirestoreData,
  });

  final List<DeadlineRecord> deadlines;
  final String? userId;
  final bool usingFirestoreData;

  factory DeadlinesSnapshot.fromLocal(AppState state) {
    final fallbackUserId = state.profile.remoteDocumentId.isNotEmpty
        ? state.profile.remoteDocumentId
        : (state.profile.accountEmail.isNotEmpty
              ? state.profile.accountEmail
              : 'local_user');
    return DeadlinesSnapshot(
      deadlines:
          state.deadlines
              .map(
                (deadline) => DeadlineRecord(
                  documentId: deadline.id,
                  userId: fallbackUserId,
                  title: deadline.title,
                  description: deadline.reminderLabel,
                  date: deadline.date,
                  type: _inferLocalDeadlineType(deadline.title),
                  status: deadline.completed
                      ? DeadlineEntryStatus.completed
                      : DeadlineEntryStatus.upcoming,
                  reminderLabel: deadline.reminderLabel,
                ),
              )
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date)),
      userId: fallbackUserId,
      usingFirestoreData: false,
    );
  }

  DeadlineRecord? get nextDeadline {
    final pending =
        deadlines.where((deadline) => !deadline.isCompleted).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return pending.isEmpty ? null : pending.first;
  }
}

class DeadlinesRepository {
  const DeadlinesRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Future<String?> resolveUserId(AppState state) {
    return profileRepository.lookupDocumentId(state.profile);
  }

  Stream<DeadlinesSnapshot> watchDeadlines(AppState state) async* {
    final fallback = DeadlinesSnapshot.fromLocal(state);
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

    yield* firestore
        .collection('deadlines')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final deadlines =
              snapshot.docs
                  .map(
                    (doc) => DeadlineRecord.fromFirestore(doc.id, doc.data()),
                  )
                  .toList()
                ..sort((a, b) => a.date.compareTo(b.date));
          return DeadlinesSnapshot(
            deadlines: deadlines,
            userId: userId,
            usingFirestoreData: true,
          );
        });
  }

  Future<bool> saveDeadline({
    required String userId,
    required DeadlineRecord deadline,
  }) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    final documentId = deadline.documentId.isEmpty
        ? 'deadline_${DateTime.now().microsecondsSinceEpoch}'
        : deadline.documentId;
    await firestore
        .collection('deadlines')
        .doc(documentId)
        .set(
          deadline
              .copyWith(
                documentId: documentId,
                userId: userId,
                createdAt: deadline.createdAt ?? DateTime.now(),
              )
              .toFirestore(),
          SetOptions(merge: true),
        );
    return true;
  }

  Future<bool> deleteDeadline(String documentId) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }
    await firestore.collection('deadlines').doc(documentId).delete();
    return true;
  }

  Future<FirebaseFirestore?> _firestore() async {
    try {
      final app = await ensureFirebaseApp();
      if (app == null) {
        return null;
      }
      return FirebaseFirestore.instanceFor(app: app);
    } catch (_) {
      return null;
    }
  }
}

DateTime? _deadlineDate(dynamic value) {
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

AdmissionDeadlineType _inferLocalDeadlineType(String title) {
  final normalized = title.toLowerCase();
  if (normalized.contains('scholarship')) {
    return AdmissionDeadlineType.scholarship;
  }
  if (normalized.contains('ielts') || normalized.contains('toefl')) {
    return AdmissionDeadlineType.languageTest;
  }
  if (normalized.contains('visa')) {
    return AdmissionDeadlineType.visaReminder;
  }
  if (normalized.contains('document') || normalized.contains('transcript')) {
    return AdmissionDeadlineType.documentRequest;
  }
  return AdmissionDeadlineType.application;
}
