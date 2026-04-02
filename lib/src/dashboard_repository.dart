import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_state.dart';
import 'firebase_bootstrap.dart';
import 'models.dart';
import 'profile_repository.dart';

class DashboardNotification {
  const DashboardNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.type,
    required this.isRead,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final String type;
  final bool isRead;

  factory DashboardNotification.fromFirestore(
    String id,
    Map<String, dynamic> json,
  ) {
    return DashboardNotification(
      id: id,
      title: (json['title'] as String? ?? '').trim().isEmpty
          ? 'Update from AdmitPath'
          : (json['title'] as String? ?? '').trim(),
      message: (json['message'] as String? ?? json['body'] as String? ?? '')
          .trim(),
      createdAt:
          _readDate(json['createdAt'] ?? json['date'] ?? json['updatedAt']) ??
          DateTime.now(),
      type: (json['type'] as String? ?? 'general').trim(),
      isRead: json['read'] as bool? ?? json['isRead'] as bool? ?? false,
    );
  }
}

class DashboardSnapshot {
  const DashboardSnapshot({
    required this.profile,
    required this.testProgress,
    required this.savedUniversitiesCount,
    required this.savedUniversityNames,
    required this.documents,
    required this.deadlines,
    required this.applications,
    required this.notifications,
    required this.usingFirestoreData,
  });

  final UserProfile profile;
  final TestProgress testProgress;
  final int savedUniversitiesCount;
  final List<String> savedUniversityNames;
  final List<TrackerDocument> documents;
  final List<DeadlineItem> deadlines;
  final List<ApplicationEntry> applications;
  final List<DashboardNotification> notifications;
  final bool usingFirestoreData;

  factory DashboardSnapshot.fromLocal(AppState state) {
    return DashboardSnapshot(
      profile: state.profile,
      testProgress: state.testProgress,
      savedUniversitiesCount: state.shortlistedUniversities.length,
      savedUniversityNames: state.shortlistedUniversities
          .map((university) => university.name)
          .toList(),
      documents: state.documents,
      deadlines: state.deadlines,
      applications: state.applications,
      notifications: const [],
      usingFirestoreData: false,
    );
  }

  DeadlineItem? get nextUpcomingDeadline {
    final pending = deadlines.where((item) => !item.completed).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (pending.isEmpty) {
      return null;
    }
    return pending.first;
  }

  int get completedDocumentsCount {
    return documents
        .where(
          (document) =>
              document.status == DocumentStatus.uploaded ||
              document.status == DocumentStatus.approved,
        )
        .length;
  }

  int get missingDocumentsCount {
    return documents.length - completedDocumentsCount;
  }

  List<TrackerDocument> get missingOrPendingDocuments {
    return documents
        .where(
          (document) =>
              document.status != DocumentStatus.uploaded &&
              document.status != DocumentStatus.approved,
        )
        .toList();
  }

  TrackerDocument? get firstMissingImportantDocument {
    if (missingOrPendingDocuments.isEmpty) {
      return null;
    }
    return missingOrPendingDocuments.first;
  }

  double get documentsCompletionRatio {
    if (documents.isEmpty) {
      return 0;
    }
    return completedDocumentsCount / documents.length;
  }

  int get profileCompletionPercent {
    final checks = [
      profile.fullName.isNotEmpty,
      profile.age.isNotEmpty,
      profile.city.isNotEmpty,
      profile.schoolOrUniversity.isNotEmpty,
      profile.studyYear.isNotEmpty,
      profile.targetCountries.isNotEmpty || profile.targetCountry.isNotEmpty,
      profile.intendedMajor.isNotEmpty,
      profile.intakeYear.isNotEmpty,
      profile.gpa.isNotEmpty,
      profile.curriculum.isNotEmpty,
      profile.graduationYear.isNotEmpty,
      profile.achievements.isNotEmpty,
      profile.englishLevel.isNotEmpty,
      testProgress.status != TestStatus.notTaken ||
          testProgress.score.isNotEmpty ||
          testProgress.plannedDate.isNotEmpty,
      profile.totalBudget.isNotEmpty,
      profile.tuitionRange.isNotEmpty,
    ];
    final completed = checks.where((value) => value).length;
    return ((completed / checks.length) * 100).round();
  }

  int get readinessPercent {
    final milestoneScores = [
      profileCompletionPercent / 100,
      savedUniversitiesCount == 0
          ? 0.0
          : savedUniversitiesCount < 3
          ? 0.5
          : 1.0,
      documentsCompletionRatio,
      nextUpcomingDeadline == null ? 0.0 : 1.0,
    ];
    final total = milestoneScores.reduce((current, item) => current + item);
    return ((total / milestoneScores.length) * 100).round();
  }

  List<String> get savedUniversitiesPreview {
    return savedUniversityNames.take(3).toList();
  }

  List<DeadlineItem> get upcomingDeadlines {
    final pending = deadlines.where((item) => !item.completed).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return pending.take(3).toList();
  }

  ApplicationEntry? get pendingApplication {
    for (final application in applications) {
      if (application.stage != ApplicationStage.accepted &&
          application.stage != ApplicationStage.rejected) {
        return application;
      }
    }
    return null;
  }

  bool get hasIncompleteLanguageInfo {
    if (profile.englishLevel.isEmpty) {
      return true;
    }
    if (testProgress.status == TestStatus.notTaken &&
        testProgress.score.isEmpty &&
        testProgress.plannedDate.isEmpty) {
      return true;
    }
    return false;
  }

  int get unreadNotificationsCount =>
      notifications.where((item) => !item.isRead).length;

  String get aiTip {
    if (savedUniversitiesCount == 0) {
      return 'Start by saving 5 to 7 universities across reach, target, and safe options so your shortlist becomes easier to compare.';
    }
    if (profileCompletionPercent < 60) {
      return 'Finish the missing profile details first. A stronger profile makes matching, deadlines, and AI guidance much more accurate.';
    }
    if (documents.isEmpty) {
      return 'Create your core document checklist early: transcript, passport, CV, language results, and recommendation plan.';
    }
    if (missingDocumentsCount > 0 &&
        profile.applicationStatus == ApplicationStatus.preparingDocuments) {
      return 'Upload the highest-priority documents first: transcript, passport, and language proof. Those usually unlock the rest of the application flow.';
    }
    if (profile.applicationStatus == ApplicationStatus.writingEssay) {
      return 'Tailor each essay to the university, not just the major. Admissions teams want clear fit, motivation, and future goals.';
    }
    if (nextUpcomingDeadline != null) {
      return 'Your next deadline is coming up soon. Review required documents and essay status now so the final week stays stress-free.';
    }
    return 'Keep your profile, shortlist, and deadlines updated together. That gives AdmitPath the clearest picture of what to guide you on next.';
  }
}

class DashboardRepository {
  const DashboardRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Stream<DashboardSnapshot> watchDashboard(AppState state) async* {
    final fallback = DashboardSnapshot.fromLocal(state);
    final documentId = await profileRepository.lookupDocumentId(state.profile);
    if (documentId == null || documentId.isEmpty) {
      yield fallback;
      return;
    }

    final firestore = await _firestore();
    if (firestore == null) {
      yield fallback;
      return;
    }

    yield* _watchFirestoreDashboard(
      firestore: firestore,
      documentId: documentId,
      fallback: fallback,
    );
  }

  Stream<DashboardSnapshot> _watchFirestoreDashboard({
    required FirebaseFirestore firestore,
    required String documentId,
    required DashboardSnapshot fallback,
  }) {
    final controller = StreamController<DashboardSnapshot>();

    StudyProfileRecord? remoteProfile;
    List<TrackerDocument> remoteDocuments = const [];
    List<DeadlineItem> remoteDeadlines = const [];
    List<ApplicationEntry> remoteApplications = const [];
    List<DashboardNotification> remoteNotifications = const [];
    List<String> remoteSavedUniversities = const [];
    var remoteSavedUniversitiesCount = 0;

    var profileLoaded = false;
    var documentsLoaded = false;
    var deadlinesLoaded = false;
    var applicationsLoaded = false;
    var notificationsLoaded = false;
    var savedLoaded = false;

    void emit() {
      controller.add(
        DashboardSnapshot(
          profile: profileLoaded
              ? (remoteProfile?.profile ?? fallback.profile)
              : fallback.profile,
          testProgress: profileLoaded
              ? (remoteProfile?.testProgress ?? fallback.testProgress)
              : fallback.testProgress,
          savedUniversitiesCount: savedLoaded
              ? remoteSavedUniversitiesCount
              : fallback.savedUniversitiesCount,
          savedUniversityNames: savedLoaded
              ? remoteSavedUniversities
              : fallback.savedUniversityNames,
          documents: documentsLoaded ? remoteDocuments : fallback.documents,
          deadlines: deadlinesLoaded ? remoteDeadlines : fallback.deadlines,
          applications: applicationsLoaded
              ? remoteApplications
              : fallback.applications,
          notifications: notificationsLoaded
              ? remoteNotifications
              : fallback.notifications,
          usingFirestoreData: true,
        ),
      );
    }

    final subscriptions = <StreamSubscription<dynamic>>[
      profileRepository
          .watchProfile(documentId)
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
          .where('userId', isEqualTo: documentId)
          .snapshots()
          .listen(
            (snapshot) {
              savedLoaded = true;
              remoteSavedUniversitiesCount = snapshot.docs.length;
              remoteSavedUniversities = snapshot.docs
                  .map((doc) {
                    final data = doc.data();
                    return (data['universityName'] as String? ??
                            data['name'] as String? ??
                            '')
                        .trim();
                  })
                  .where((name) => name.isNotEmpty)
                  .toList();
              emit();
            },
            onError: (_) {
              savedLoaded = true;
              remoteSavedUniversitiesCount = 0;
              remoteSavedUniversities = const [];
              emit();
            },
          ),
      firestore
          .collection('documents')
          .where('userId', isEqualTo: documentId)
          .snapshots()
          .listen(
            (snapshot) {
              documentsLoaded = true;
              remoteDocuments = snapshot.docs.map((doc) {
                final data = doc.data();
                return TrackerDocument.fromJson({
                  ...data,
                  'id': (data['id'] as String? ?? doc.id),
                });
              }).toList();
              emit();
            },
            onError: (_) {
              documentsLoaded = true;
              remoteDocuments = const [];
              emit();
            },
          ),
      firestore
          .collection('deadlines')
          .where('userId', isEqualTo: documentId)
          .snapshots()
          .listen(
            (snapshot) {
              deadlinesLoaded = true;
              remoteDeadlines = snapshot.docs.map((doc) {
                final data = doc.data();
                return DeadlineItem(
                  id: (data['id'] as String? ?? doc.id),
                  title: (data['title'] as String? ?? 'Deadline').trim(),
                  date: _readDate(data['date']) ?? DateTime.now(),
                  completed:
                      data['completed'] as bool? ??
                      data['isCompleted'] as bool? ??
                      false,
                  reminderLabel: (data['reminderLabel'] as String? ?? '')
                      .trim(),
                );
              }).toList()..sort((a, b) => a.date.compareTo(b.date));
              emit();
            },
            onError: (_) {
              deadlinesLoaded = true;
              remoteDeadlines = const [];
              emit();
            },
          ),
      firestore
          .collection('notifications')
          .where('userId', isEqualTo: documentId)
          .snapshots()
          .listen(
            (snapshot) {
              notificationsLoaded = true;
              remoteNotifications =
                  snapshot.docs
                      .map(
                        (doc) => DashboardNotification.fromFirestore(
                          doc.id,
                          doc.data(),
                        ),
                      )
                      .toList()
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
              if (remoteNotifications.length > 4) {
                remoteNotifications = remoteNotifications.take(4).toList();
              }
              emit();
            },
            onError: (_) {
              notificationsLoaded = true;
              remoteNotifications = const [];
              emit();
            },
          ),
      firestore
          .collection('applications')
          .where('userId', isEqualTo: documentId)
          .snapshots()
          .listen(
            (snapshot) {
              applicationsLoaded = true;
              remoteApplications =
                  snapshot.docs.map((doc) {
                    final data = doc.data();
                    return ApplicationEntry(
                      id: (data['id'] as String? ?? doc.id),
                      universityId: (data['universityId'] as String? ?? '')
                          .trim(),
                      universityName: (data['universityName'] as String? ?? '')
                          .trim(),
                      stage: applicationStageFromName(data['stage'] as String?),
                    );
                  }).toList()..sort(
                    (a, b) => a.stage.index.compareTo(b.stage.index),
                  );
              emit();
            },
            onError: (_) {
              applicationsLoaded = true;
              remoteApplications = const [];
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

DateTime? _readDate(dynamic value) {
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
