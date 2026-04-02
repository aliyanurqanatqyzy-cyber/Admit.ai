import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app_state.dart';
import 'models.dart';
import 'profile_repository.dart';
import 'university_match_repository.dart';

enum RoadmapProgressStatus { notStarted, inProgress, done }

RoadmapProgressStatus roadmapProgressStatusFromName(String? value) {
  return RoadmapProgressStatus.values.firstWhere(
    (item) => item.name == value,
    orElse: () => RoadmapProgressStatus.notStarted,
  );
}

extension RoadmapProgressStatusLabel on RoadmapProgressStatus {
  String get label {
    switch (this) {
      case RoadmapProgressStatus.notStarted:
        return 'Not started';
      case RoadmapProgressStatus.inProgress:
        return 'In progress';
      case RoadmapProgressStatus.done:
        return 'Done';
    }
  }
}

class RoadmapStepRecord {
  const RoadmapStepRecord({
    required this.documentId,
    required this.userId,
    required this.universityId,
    required this.universityName,
    required this.stepKey,
    required this.order,
    required this.title,
    required this.explanation,
    required this.status,
    this.dueDate,
  });

  final String documentId;
  final String userId;
  final String universityId;
  final String universityName;
  final String stepKey;
  final int order;
  final String title;
  final String explanation;
  final RoadmapProgressStatus status;
  final DateTime? dueDate;

  RoadmapStepRecord copyWith({
    String? documentId,
    String? userId,
    String? universityId,
    String? universityName,
    String? stepKey,
    int? order,
    String? title,
    String? explanation,
    RoadmapProgressStatus? status,
    DateTime? dueDate,
  }) {
    return RoadmapStepRecord(
      documentId: documentId ?? this.documentId,
      userId: userId ?? this.userId,
      universityId: universityId ?? this.universityId,
      universityName: universityName ?? this.universityName,
      stepKey: stepKey ?? this.stepKey,
      order: order ?? this.order,
      title: title ?? this.title,
      explanation: explanation ?? this.explanation,
      status: status ?? this.status,
      dueDate: dueDate ?? this.dueDate,
    );
  }

  factory RoadmapStepRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    return RoadmapStepRecord(
      documentId: documentId,
      userId: (json['userId'] as String? ?? '').trim(),
      universityId: (json['universityId'] as String? ?? '').trim(),
      universityName: (json['universityName'] as String? ?? '').trim(),
      stepKey: (json['stepKey'] as String? ?? '').trim(),
      order: json['order'] as int? ?? 0,
      title: (json['title'] as String? ?? '').trim(),
      explanation: (json['explanation'] as String? ?? '').trim(),
      status: roadmapProgressStatusFromName(json['status'] as String?),
      dueDate: _roadmapDate(json['dueDate']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'universityId': universityId,
      'universityName': universityName,
      'stepKey': stepKey,
      'order': order,
      'title': title,
      'explanation': explanation,
      'status': status.name,
      'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate!),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

class RoadmapSnapshot {
  const RoadmapSnapshot({
    required this.selectedUniversity,
    required this.savedUniversities,
    required this.steps,
    required this.userId,
    required this.usingFirestoreData,
  });

  final University? selectedUniversity;
  final List<University> savedUniversities;
  final List<RoadmapStepRecord> steps;
  final String? userId;
  final bool usingFirestoreData;

  factory RoadmapSnapshot.fromLocal(AppState state) {
    final savedUniversities = state.shortlistedUniversities;
    final selectedUniversity =
        state.selectedUniversity ?? savedUniversities.firstOrNull;
    return RoadmapSnapshot(
      selectedUniversity: selectedUniversity,
      savedUniversities: savedUniversities,
      steps: selectedUniversity == null
          ? const []
          : buildRoadmapTemplate(
              university: selectedUniversity,
              profile: state.profile,
            ),
      userId: state.profile.remoteDocumentId.isNotEmpty
          ? state.profile.remoteDocumentId
          : (state.profile.accountEmail.isNotEmpty
                ? state.profile.accountEmail
                : 'local_user'),
      usingFirestoreData: false,
    );
  }

  int get completedStepsCount =>
      steps.where((step) => step.status == RoadmapProgressStatus.done).length;

  double get progressPercent {
    if (steps.isEmpty) {
      return 0;
    }
    return completedStepsCount / steps.length;
  }
}

class RoadmapRepository {
  const RoadmapRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Future<String?> resolveUserId(AppState state) {
    return profileRepository.lookupDocumentId(state.profile);
  }

  Stream<RoadmapSnapshot> watchRoadmap(AppState state) async* {
    final fallback = RoadmapSnapshot.fromLocal(state);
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

    yield* _watchFirestoreRoadmap(
      firestore: firestore,
      userId: userId,
      state: state,
      fallback: fallback,
    );
  }

  Stream<RoadmapSnapshot> _watchFirestoreRoadmap({
    required FirebaseFirestore firestore,
    required String userId,
    required AppState state,
    required RoadmapSnapshot fallback,
  }) {
    final controller = StreamController<RoadmapSnapshot>();

    List<University> remoteSavedUniversities = fallback.savedUniversities;
    List<RoadmapStepRecord> remoteSteps = const [];
    var savedLoaded = false;
    var stepsLoaded = false;

    void emit() {
      final selectedUniversity =
          state.selectedUniversity ??
          remoteSavedUniversities.firstOrNull ??
          fallback.selectedUniversity;
      final template = selectedUniversity == null
          ? const <RoadmapStepRecord>[]
          : buildRoadmapTemplate(
              university: selectedUniversity,
              profile: state.profile,
            );
      final mergedSteps = _mergeRoadmapSteps(template, remoteSteps);

      controller.add(
        RoadmapSnapshot(
          selectedUniversity: selectedUniversity,
          savedUniversities: savedLoaded
              ? remoteSavedUniversities
              : fallback.savedUniversities,
          steps: stepsLoaded ? mergedSteps : fallback.steps,
          userId: userId,
          usingFirestoreData: true,
        ),
      );
    }

    final selectedUniversityId =
        state.selectedUniversityId ??
        fallback.selectedUniversity?.id ??
        remoteSavedUniversities.firstOrNull?.id;

    final subscriptions = <StreamSubscription<dynamic>>[
      firestore
          .collection('saved_universities')
          .where('userId', isEqualTo: userId)
          .snapshots()
          .listen(
            (snapshot) {
              savedLoaded = true;
              remoteSavedUniversities = snapshot.docs
                  .map(
                    (doc) =>
                        SavedUniversityRecord.fromFirestore(doc.id, doc.data()),
                  )
                  .map(
                    (record) => state.universityById(record.sourceUniversityId),
                  )
                  .whereType<University>()
                  .toList();
              emit();
            },
            onError: (_) {
              savedLoaded = true;
              remoteSavedUniversities = fallback.savedUniversities;
              emit();
            },
          ),
    ];

    if (selectedUniversityId != null && selectedUniversityId.isNotEmpty) {
      subscriptions.add(
        firestore
            .collection('roadmap_steps')
            .where('userId', isEqualTo: userId)
            .where('universityId', isEqualTo: selectedUniversityId)
            .snapshots()
            .listen(
              (snapshot) {
                stepsLoaded = true;
                remoteSteps =
                    snapshot.docs
                        .map(
                          (doc) => RoadmapStepRecord.fromFirestore(
                            doc.id,
                            doc.data(),
                          ),
                        )
                        .toList()
                      ..sort((a, b) => a.order.compareTo(b.order));
                emit();
              },
              onError: (_) {
                stepsLoaded = true;
                remoteSteps = const [];
                emit();
              },
            ),
      );
    } else {
      stepsLoaded = true;
    }

    controller.onListen = emit;
    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };

    return controller.stream;
  }

  Future<bool> saveRoadmapStep({
    required String userId,
    required University university,
    required RoadmapStepRecord step,
    required RoadmapProgressStatus status,
  }) async {
    final firestore = await _firestore();
    if (firestore == null) {
      return false;
    }

    final documentId = _documentIdFor(userId, university.id, step.stepKey);
    await firestore.collection('roadmap_steps').doc(documentId).set({
      'userId': userId,
      'universityId': university.id,
      'universityName': university.name,
      'stepKey': step.stepKey,
      'order': step.order,
      'title': step.title,
      'explanation': step.explanation,
      'status': status.name,
      'dueDate': step.dueDate == null
          ? null
          : Timestamp.fromDate(step.dueDate!),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': step.documentId.isEmpty
          ? FieldValue.serverTimestamp()
          : FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return true;
  }

  String _documentIdFor(String userId, String universityId, String stepKey) {
    final safeUserId = userId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${safeUserId}_${universityId}_$stepKey';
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

List<RoadmapStepRecord> buildRoadmapTemplate({
  required University university,
  required UserProfile profile,
}) {
  final applicationDeadline = parseFriendlyDate(university.deadline);
  final visaDueDate = applicationDeadline?.add(const Duration(days: 35));

  return [
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'language_requirement',
      order: 1,
      title: 'Check language requirement',
      explanation:
          'Review ${university.languageRequirement} for ${university.name} and compare it with your current English level${profile.englishLevel.isEmpty ? '' : ' (${profile.englishLevel})'}.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: _subtractDays(applicationDeadline, 150),
    ),
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'prepare_transcript',
      order: 2,
      title: 'Prepare transcript',
      explanation:
          'Request your most recent transcript and confirm whether ${university.name} needs notarized or translated copies.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: _subtractDays(applicationDeadline, 120),
    ),
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'prepare_passport',
      order: 3,
      title: 'Prepare passport copy',
      explanation:
          'Upload a clear passport scan and make sure the passport will still be valid through the admission and visa period.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: _subtractDays(applicationDeadline, 110),
    ),
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'motivation_letter',
      order: 4,
      title: 'Write motivation letter',
      explanation:
          'Draft a motivation letter tailored to ${university.name}, your ${profile.intendedMajor.isEmpty ? 'target major' : profile.intendedMajor}, and your study goals.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: _subtractDays(applicationDeadline, 90),
    ),
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'recommendation_letter',
      order: 5,
      title: 'Request recommendation letter',
      explanation:
          'Ask teachers or mentors early so they have time to write a strong recommendation before the application deadline.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: _subtractDays(applicationDeadline, 75),
    ),
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'submit_application',
      order: 6,
      title: 'Submit application',
      explanation:
          'Complete the portal, check the application fee${university.applicationFee == '\$0' ? ' (no fee required)' : ' (${university.applicationFee})'}, and submit everything before ${university.deadline}.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: applicationDeadline,
    ),
    RoadmapStepRecord(
      documentId: '',
      userId: '',
      universityId: university.id,
      universityName: university.name,
      stepKey: 'visa_documents',
      order: 7,
      title: 'Prepare visa documents',
      explanation:
          'Once you receive an offer, organize financial proof, accommodation details, and any visa paperwork needed for ${university.country}.',
      status: RoadmapProgressStatus.notStarted,
      dueDate: visaDueDate,
    ),
  ];
}

List<RoadmapStepRecord> _mergeRoadmapSteps(
  List<RoadmapStepRecord> template,
  List<RoadmapStepRecord> remoteSteps,
) {
  final remoteByKey = {for (final step in remoteSteps) step.stepKey: step};

  return template.map((step) {
    final remoteStep = remoteByKey[step.stepKey];
    if (remoteStep == null) {
      return step;
    }
    return step.copyWith(
      documentId: remoteStep.documentId,
      userId: remoteStep.userId,
      status: remoteStep.status,
      dueDate: remoteStep.dueDate ?? step.dueDate,
    );
  }).toList()..sort((a, b) => a.order.compareTo(b.order));
}

DateTime? parseFriendlyDate(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    return null;
  }

  final fullMatch = RegExp(
    r'^([A-Za-z]+)\s+(\d{1,2}),\s*(\d{4})$',
  ).firstMatch(normalized);
  if (fullMatch != null) {
    final month = _monthNumber(fullMatch.group(1)!);
    final day = int.tryParse(fullMatch.group(2)!);
    final year = int.tryParse(fullMatch.group(3)!);
    if (month != null && day != null && year != null) {
      return DateTime(year, month, day);
    }
  }

  final shortMatch = RegExp(r'^([A-Za-z]+)\s+(\d{4})$').firstMatch(normalized);
  if (shortMatch != null) {
    final month = _monthNumber(shortMatch.group(1)!);
    final year = int.tryParse(shortMatch.group(2)!);
    if (month != null && year != null) {
      return DateTime(year, month, 1);
    }
  }

  return DateTime.tryParse(normalized);
}

DateTime? _subtractDays(DateTime? date, int days) {
  if (date == null) {
    return null;
  }
  return date.subtract(Duration(days: days));
}

DateTime? _roadmapDate(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value) ?? parseFriendlyDate(value);
  }
  return null;
}

int? _monthNumber(String monthLabel) {
  const months = {
    'jan': 1,
    'january': 1,
    'feb': 2,
    'february': 2,
    'mar': 3,
    'march': 3,
    'apr': 4,
    'april': 4,
    'may': 5,
    'jun': 6,
    'june': 6,
    'jul': 7,
    'july': 7,
    'aug': 8,
    'august': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'oct': 10,
    'october': 10,
    'nov': 11,
    'november': 11,
    'dec': 12,
    'december': 12,
  };
  return months[monthLabel.toLowerCase()];
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
