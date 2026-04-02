import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'profile_repository.dart';

enum ProfilePersistenceMode { firestore, localCache }

class AppState extends ChangeNotifier {
  AppState._({
    required SharedPreferences? prefs,
    required this.profile,
    required this.testProgress,
    required this.roadmapSteps,
    required this.documents,
    required this.deadlines,
    required this.essayDrafts,
    required this.applications,
    required this.shortlistedUniversityIds,
    required this.selectedUniversityId,
    UserProfileRepository? profileRepository,
    List<University>? universities,
  }) : _prefs = prefs,
       _profileRepository = profileRepository ?? const UserProfileRepository(),
       universities = universities ?? buildDefaultUniversities();

  static const _storageKey = 'uni_ai_state_v2';

  final SharedPreferences? _prefs;
  final UserProfileRepository _profileRepository;
  StreamSubscription<StudyProfileRecord?>? _profileSubscription;
  String? _activeProfileDocumentId;
  bool _isHydratingProfile = false;

  final List<University> universities;
  UserProfile profile;
  TestProgress testProgress;
  List<RoadmapStep> roadmapSteps;
  List<TrackerDocument> documents;
  List<DeadlineItem> deadlines;
  List<EssayDraft> essayDrafts;
  List<ApplicationEntry> applications;
  List<String> shortlistedUniversityIds;
  String? selectedUniversityId;

  factory AppState.empty({SharedPreferences? prefs}) {
    final state = AppState._(
      prefs: prefs,
      profile: const UserProfile(),
      testProgress: const TestProgress(),
      roadmapSteps: buildDefaultRoadmapSteps(),
      documents: buildDefaultDocuments(),
      deadlines: buildDefaultDeadlines(),
      essayDrafts: buildDefaultEssayDrafts(),
      applications: const [],
      shortlistedUniversityIds: const [],
      selectedUniversityId: null,
    );
    state._refreshRoadmapCompletion();
    return state;
  }

  factory AppState.fromPrefs(SharedPreferences prefs) {
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return AppState.empty(prefs: prefs);
    }

    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final loadedRoadmapSteps = (json['roadmapSteps'] as List<dynamic>? ?? [])
          .map((item) => RoadmapStep.fromJson(item as Map<String, dynamic>))
          .toList();
      final defaultRoadmapSteps = buildDefaultRoadmapSteps();
      final state = AppState._(
        prefs: prefs,
        profile: UserProfile.fromJson(
          json['profile'] as Map<String, dynamic>? ?? <String, dynamic>{},
        ),
        testProgress: TestProgress.fromJson(
          json['testProgress'] as Map<String, dynamic>? ?? <String, dynamic>{},
        ),
        roadmapSteps:
            loadedRoadmapSteps.length == defaultRoadmapSteps.length &&
                loadedRoadmapSteps.every((step) => step.id.isNotEmpty)
            ? loadedRoadmapSteps
            : defaultRoadmapSteps,
        documents: (json['documents'] as List<dynamic>? ?? [])
            .map(
              (item) => TrackerDocument.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
        deadlines: (json['deadlines'] as List<dynamic>? ?? [])
            .map((item) => DeadlineItem.fromJson(item as Map<String, dynamic>))
            .toList(),
        essayDrafts: (json['essayDrafts'] as List<dynamic>? ?? [])
            .map((item) => EssayDraft.fromJson(item as Map<String, dynamic>))
            .toList(),
        applications: (json['applications'] as List<dynamic>? ?? [])
            .map(
              (item) => ApplicationEntry.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
        shortlistedUniversityIds:
            (json['shortlistedUniversityIds'] as List<dynamic>? ?? [])
                .map((item) => item as String)
                .toList(),
        selectedUniversityId: json['selectedUniversityId'] as String?,
      );
      state._refreshRoadmapCompletion();
      return state;
    } catch (_) {
      return AppState.empty(prefs: prefs);
    }
  }

  bool get hasStarterData => profile.hasStarterData;
  bool get hasCompletedOnboarding => profile.onboardingCompleted;
  bool get hasCompletedRegistration => profile.hasCompletedRegistration;

  int get completedSteps =>
      roadmapSteps.where((step) => step.isCompleted).length;

  double get roadmapProgress {
    if (roadmapSteps.isEmpty) {
      return 0;
    }
    return completedSteps / roadmapSteps.length;
  }

  int get approvedDocumentsCount =>
      documents.where((doc) => doc.status == DocumentStatus.approved).length;

  int get uploadedOrApprovedDocumentsCount => documents
      .where(
        (doc) =>
            doc.status == DocumentStatus.uploaded ||
            doc.status == DocumentStatus.approved,
      )
      .length;

  int get pendingDeadlinesCount =>
      deadlines.where((deadline) => !deadline.completed).length;

  int get activeApplicationsCount => applications
      .where(
        (application) =>
            application.stage != ApplicationStage.accepted &&
            application.stage != ApplicationStage.rejected,
      )
      .length;

  University? get selectedUniversity => universityById(selectedUniversityId);

  List<University> get shortlistedUniversities {
    return shortlistedUniversityIds
        .map(universityById)
        .whereType<University>()
        .toList();
  }

  DeadlineItem? get nextDeadline {
    final pending = deadlines.where((deadline) => !deadline.completed).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (pending.isEmpty) {
      return null;
    }
    return pending.first;
  }

  Map<String, dynamic> toJson() {
    return {
      'profile': profile.toJson(),
      'testProgress': testProgress.toJson(),
      'roadmapSteps': roadmapSteps.map((item) => item.toJson()).toList(),
      'documents': documents.map((item) => item.toJson()).toList(),
      'deadlines': deadlines.map((item) => item.toJson()).toList(),
      'essayDrafts': essayDrafts.map((item) => item.toJson()).toList(),
      'applications': applications.map((item) => item.toJson()).toList(),
      'shortlistedUniversityIds': shortlistedUniversityIds,
      'selectedUniversityId': selectedUniversityId,
    };
  }

  University? universityById(String? id) {
    if (id == null || id.isEmpty) {
      return null;
    }
    for (final university in universities) {
      if (university.id == id) {
        return university;
      }
    }
    return null;
  }

  void completeOnboarding({
    required String targetCountry,
    required String totalBudget,
    required String intendedMajor,
    required String englishLevel,
  }) {
    profile = profile.copyWith(
      onboardingCompleted: true,
      targetCountries: targetCountry.isEmpty
          ? profile.targetCountries
          : [targetCountry],
      targetCountry: targetCountry,
      totalBudget: totalBudget,
      intendedMajor: intendedMajor,
      englishLevel: englishLevel,
    );
    _commit();
    unawaited(_persistProfileSnapshot());
  }

  void completeRegistration({
    required AuthProviderType authProvider,
    String accountEmail = '',
  }) {
    profile = profile.copyWith(
      hasCompletedRegistration: true,
      authProvider: authProvider,
      accountEmail: accountEmail.isEmpty ? profile.accountEmail : accountEmail,
    );
    _commit();
  }

  void updateProfile({
    required String fullName,
    required String age,
    required String country,
    required String city,
    required String schoolOrUniversity,
    required String studyYear,
    required String gpa,
    required String curriculum,
    required String graduationYear,
    required String achievements,
  }) {
    profile = profile.copyWith(
      fullName: fullName,
      age: age,
      country: country,
      city: city,
      schoolOrUniversity: schoolOrUniversity,
      studyYear: studyYear,
      gpa: gpa,
      curriculum: curriculum,
      graduationYear: graduationYear,
      achievements: achievements,
    );
    _commit();
    unawaited(_persistProfileSnapshot());
  }

  void updateGoals({
    required String targetCountry,
    required DegreeLevel degreeLevel,
    required String intendedMajor,
    required String intakeYear,
    required String totalBudget,
    required bool scholarshipNeeded,
    required String tuitionRange,
    required String livingCostComfort,
  }) {
    profile = profile.copyWith(
      targetCountry: targetCountry,
      targetCountries: targetCountry.isEmpty
          ? profile.targetCountries
          : [targetCountry],
      degreeLevel: degreeLevel,
      intendedMajor: intendedMajor,
      intakeYear: intakeYear,
      totalBudget: totalBudget,
      scholarshipNeeded: scholarshipNeeded,
      tuitionRange: tuitionRange,
      livingCostComfort: livingCostComfort,
    );
    _commit();
    unawaited(_persistProfileSnapshot());
  }

  void updateProgressOverview({
    required String englishLevel,
    required ApplicationStatus applicationStatus,
    required String examType,
    required TestStatus testStatus,
    required String testScore,
    required String plannedDate,
  }) {
    profile = profile.copyWith(
      englishLevel: englishLevel,
      applicationStatus: applicationStatus,
    );
    testProgress = testProgress.copyWith(
      examType: examType,
      status: testStatus,
      score: testScore,
      plannedDate: plannedDate,
    );
    _commit();
    unawaited(_persistProfileSnapshot());
  }

  Future<ProfilePersistenceMode> saveStudentProfile({
    required UserProfile updatedProfile,
    required TestProgress updatedTestProgress,
    bool markOnboardingComplete = false,
  }) async {
    profile = updatedProfile.copyWith(
      onboardingCompleted:
          markOnboardingComplete || updatedProfile.onboardingCompleted,
      remoteDocumentId: updatedProfile.remoteDocumentId.isEmpty
          ? profile.remoteDocumentId
          : updatedProfile.remoteDocumentId,
      accountEmail: updatedProfile.accountEmail.isEmpty
          ? profile.accountEmail
          : updatedProfile.accountEmail,
      authProvider: updatedProfile.authProvider == AuthProviderType.none
          ? profile.authProvider
          : updatedProfile.authProvider,
      hasCompletedRegistration:
          updatedProfile.hasCompletedRegistration ||
          profile.hasCompletedRegistration,
    );
    testProgress = updatedTestProgress;
    _refreshRoadmapCompletion();
    _commit();

    final documentId = await _profileRepository.saveProfile(
      profile: profile,
      testProgress: testProgress,
    );
    if (documentId == null || documentId.isEmpty) {
      return ProfilePersistenceMode.localCache;
    }

    if (profile.remoteDocumentId != documentId) {
      profile = profile.copyWith(remoteDocumentId: documentId);
      _commit();
    }
    await startProfileSync(documentId: documentId);
    return ProfilePersistenceMode.firestore;
  }

  Future<void> hydrateCloudProfile() async {
    if (_isHydratingProfile) {
      return;
    }
    _isHydratingProfile = true;
    try {
      final documentId = await _profileRepository.lookupDocumentId(profile);
      if (documentId == null || documentId.isEmpty) {
        return;
      }

      final remoteRecord = await _profileRepository.fetchProfile(documentId);
      if (remoteRecord != null) {
        _applyRemoteProfile(remoteRecord);
      }
      await startProfileSync(documentId: documentId);
    } finally {
      _isHydratingProfile = false;
    }
  }

  Future<void> startProfileSync({String? documentId}) async {
    final resolvedDocumentId =
        documentId ?? await _profileRepository.lookupDocumentId(profile);
    if (resolvedDocumentId == null || resolvedDocumentId.isEmpty) {
      return;
    }
    if (_activeProfileDocumentId == resolvedDocumentId &&
        _profileSubscription != null) {
      return;
    }

    await _profileSubscription?.cancel();
    _activeProfileDocumentId = resolvedDocumentId;
    _profileSubscription = _profileRepository
        .watchProfile(resolvedDocumentId)
        .listen((remoteRecord) {
          if (remoteRecord == null) {
            return;
          }
          _applyRemoteProfile(remoteRecord);
        });
  }

  void updateDocumentStatus(String documentId, DocumentStatus status) {
    documents = documents
        .map(
          (document) => document.id == documentId
              ? document.copyWith(status: status)
              : document,
        )
        .toList();
    _refreshRoadmapCompletion();
    _commit();
  }

  void addOrUpdateDeadline(DeadlineItem deadline) {
    final index = deadlines.indexWhere((item) => item.id == deadline.id);
    if (index == -1) {
      deadlines = [...deadlines, deadline];
    } else {
      final updated = [...deadlines];
      updated[index] = deadline;
      deadlines = updated;
    }
    deadlines.sort((a, b) => a.date.compareTo(b.date));
    _commit();
  }

  void toggleDeadlineCompleted(String deadlineId) {
    deadlines = deadlines
        .map(
          (deadline) => deadline.id == deadlineId
              ? deadline.copyWith(completed: !deadline.completed)
              : deadline,
        )
        .toList();
    _commit();
  }

  void removeDeadline(String deadlineId) {
    deadlines = deadlines
        .where((deadline) => deadline.id != deadlineId)
        .toList();
    _commit();
  }

  void addOrUpdateEssayDraft(EssayDraft draft) {
    final index = essayDrafts.indexWhere((item) => item.id == draft.id);
    if (index == -1) {
      essayDrafts = [...essayDrafts, draft];
    } else {
      final updated = [...essayDrafts];
      updated[index] = draft;
      essayDrafts = updated;
    }
    essayDrafts.sort((a, b) => b.lastEdited.compareTo(a.lastEdited));
    _refreshRoadmapCompletion();
    _commit();
  }

  void removeEssayDraft(String draftId) {
    essayDrafts = essayDrafts.where((draft) => draft.id != draftId).toList();
    _refreshRoadmapCompletion();
    _commit();
  }

  void addOrUpdateApplication(ApplicationEntry application) {
    final index = applications.indexWhere((item) => item.id == application.id);
    if (index == -1) {
      applications = [...applications, application];
    } else {
      final updated = [...applications];
      updated[index] = application;
      applications = updated;
    }
    _refreshRoadmapCompletion();
    _commit();
  }

  void updateApplicationStage(String applicationId, ApplicationStage stage) {
    applications = applications
        .map(
          (application) => application.id == applicationId
              ? application.copyWith(stage: stage)
              : application,
        )
        .toList();
    _refreshRoadmapCompletion();
    _commit();
  }

  void removeApplication(String applicationId) {
    applications = applications
        .where((application) => application.id != applicationId)
        .toList();
    _refreshRoadmapCompletion();
    _commit();
  }

  void toggleShortlist(String universityId) {
    if (shortlistedUniversityIds.contains(universityId)) {
      shortlistedUniversityIds = shortlistedUniversityIds
          .where((id) => id != universityId)
          .toList();
      if (selectedUniversityId == universityId) {
        selectedUniversityId = shortlistedUniversityIds.isEmpty
            ? null
            : shortlistedUniversityIds.first;
      }
    } else {
      shortlistedUniversityIds = [...shortlistedUniversityIds, universityId];
    }
    _refreshRoadmapCompletion();
    _commit();
  }

  void moveShortlistUp(String universityId) {
    final index = shortlistedUniversityIds.indexOf(universityId);
    if (index <= 0) {
      return;
    }
    final updated = [...shortlistedUniversityIds];
    final current = updated[index];
    updated[index] = updated[index - 1];
    updated[index - 1] = current;
    shortlistedUniversityIds = updated;
    _commit();
  }

  void moveShortlistDown(String universityId) {
    final index = shortlistedUniversityIds.indexOf(universityId);
    if (index == -1 || index >= shortlistedUniversityIds.length - 1) {
      return;
    }
    final updated = [...shortlistedUniversityIds];
    final current = updated[index];
    updated[index] = updated[index + 1];
    updated[index + 1] = current;
    shortlistedUniversityIds = updated;
    _commit();
  }

  void syncShortlistedUniversityIds(Iterable<String> universityIds) {
    final uniqueIds = <String>[];
    for (final universityId in universityIds) {
      if (universityById(universityId) == null) {
        continue;
      }
      if (!uniqueIds.contains(universityId)) {
        uniqueIds.add(universityId);
      }
    }

    final listsMatch =
        uniqueIds.length == shortlistedUniversityIds.length &&
        uniqueIds.asMap().entries.every(
          (entry) => shortlistedUniversityIds[entry.key] == entry.value,
        );
    final nextSelectedUniversityId =
        uniqueIds.contains(selectedUniversityId)
            ? selectedUniversityId
            : (uniqueIds.isEmpty ? null : uniqueIds.first);

    if (listsMatch && nextSelectedUniversityId == selectedUniversityId) {
      return;
    }

    shortlistedUniversityIds = uniqueIds;
    selectedUniversityId = nextSelectedUniversityId;
    _refreshRoadmapCompletion();
    _commit();
  }

  void selectUniversity(String universityId) {
    selectedUniversityId = universityId;
    if (!shortlistedUniversityIds.contains(universityId)) {
      shortlistedUniversityIds = [...shortlistedUniversityIds, universityId];
    }
    _refreshRoadmapCompletion();
    _commit();
  }

  void updateRoadmapStepInput(
    String stepId, {
    required String answer,
    String? evidence,
  }) {
    roadmapSteps = roadmapSteps
        .map(
          (step) => step.id == stepId
              ? step.copyWith(
                  answer: answer.trim(),
                  evidence: evidence?.trim() ?? step.evidence,
                )
              : step,
        )
        .toList();
    _refreshRoadmapCompletion();
    _commit();
  }

  void _refreshRoadmapCompletion() {
    roadmapSteps = roadmapSteps
        .map((step) => step.copyWith(isCompleted: _isRoadmapStepComplete(step)))
        .toList();
  }

  bool _isRoadmapStepComplete(RoadmapStep step) {
    switch (step.id) {
      case 'research_university':
        return selectedUniversity != null && step.answer.trim().isNotEmpty;
      case 'english_preparation':
        return step.answer.trim().isNotEmpty && step.evidence.trim().isNotEmpty;
      case 'upload_documents':
        return step.answer.trim().isNotEmpty &&
            uploadedOrApprovedDocumentsCount >= 2;
      case 'essay_support':
        return step.answer.trim().isNotEmpty && essayDrafts.isNotEmpty;
      case 'application_submission':
        return step.answer.trim().isNotEmpty && applications.isNotEmpty;
      case 'interview_and_results':
        return step.answer.trim().isNotEmpty;
      default:
        return step.answer.trim().isNotEmpty;
    }
  }

  void _commit() {
    notifyListeners();
    _save();
  }

  Future<void> _persistProfileSnapshot() async {
    final documentId = await _profileRepository.saveProfile(
      profile: profile,
      testProgress: testProgress,
    );
    if (documentId == null || documentId.isEmpty) {
      return;
    }
    if (profile.remoteDocumentId != documentId) {
      profile = profile.copyWith(remoteDocumentId: documentId);
      _commit();
    }
    await startProfileSync(documentId: documentId);
  }

  void _applyRemoteProfile(StudyProfileRecord remoteRecord) {
    profile = remoteRecord.profile.copyWith(
      remoteDocumentId: remoteRecord.documentId,
    );
    testProgress = remoteRecord.testProgress;
    _refreshRoadmapCompletion();
    _commit();
  }

  Future<void> _save() async {
    final prefs = _prefs;
    if (prefs == null) {
      return;
    }
    await prefs.setString(_storageKey, jsonEncode(toJson()));
  }

  @override
  void dispose() {
    unawaited(_profileSubscription?.cancel());
    super.dispose();
  }
}

class AppStateProvider extends InheritedNotifier<AppState> {
  const AppStateProvider({
    super.key,
    required AppState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppState of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppStateProvider>()!
        .notifier!;
  }
}
