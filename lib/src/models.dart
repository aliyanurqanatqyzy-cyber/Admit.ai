import 'package:flutter/material.dart';

enum DegreeLevel { foundation, bachelor, master }

enum ApplicationStatus {
  notStarted,
  researching,
  preparingDocuments,
  writingEssay,
  applying,
  waitingForResults,
}

enum DocumentStatus {
  notStarted,
  inProgress,
  uploaded,
  approved,
  needsCorrection,
}

enum TestStatus { notTaken, planned, booked, resultsReceived, improving }

enum ApplicationStage {
  notStarted,
  preparing,
  submitted,
  interviewStage,
  accepted,
  rejected,
}

enum AuthProviderType { none, google }

DegreeLevel degreeLevelFromName(String? value) {
  return DegreeLevel.values.firstWhere(
    (item) => item.name == value,
    orElse: () => DegreeLevel.bachelor,
  );
}

ApplicationStatus applicationStatusFromName(String? value) {
  return ApplicationStatus.values.firstWhere(
    (item) => item.name == value,
    orElse: () => ApplicationStatus.notStarted,
  );
}

DocumentStatus documentStatusFromName(String? value) {
  return DocumentStatus.values.firstWhere(
    (item) => item.name == value,
    orElse: () => DocumentStatus.notStarted,
  );
}

TestStatus testStatusFromName(String? value) {
  return TestStatus.values.firstWhere(
    (item) => item.name == value,
    orElse: () => TestStatus.notTaken,
  );
}

ApplicationStage applicationStageFromName(String? value) {
  return ApplicationStage.values.firstWhere(
    (item) => item.name == value,
    orElse: () => ApplicationStage.notStarted,
  );
}

AuthProviderType authProviderTypeFromName(String? value) {
  return AuthProviderType.values.firstWhere(
    (item) => item.name == value,
    orElse: () => AuthProviderType.none,
  );
}

extension DegreeLevelLabel on DegreeLevel {
  String get label {
    switch (this) {
      case DegreeLevel.foundation:
        return 'Foundation';
      case DegreeLevel.bachelor:
        return 'Bachelor';
      case DegreeLevel.master:
        return 'Master';
    }
  }
}

extension ApplicationStatusLabel on ApplicationStatus {
  String get label {
    switch (this) {
      case ApplicationStatus.notStarted:
        return 'Just exploring';
      case ApplicationStatus.researching:
        return 'Selecting universities';
      case ApplicationStatus.preparingDocuments:
        return 'Preparing documents';
      case ApplicationStatus.writingEssay:
        return 'Writing essays';
      case ApplicationStatus.applying:
        return 'Applying';
      case ApplicationStatus.waitingForResults:
        return 'Waiting for results';
    }
  }
}

extension DocumentStatusLabel on DocumentStatus {
  String get label {
    switch (this) {
      case DocumentStatus.notStarted:
        return 'Not started';
      case DocumentStatus.inProgress:
        return 'In progress';
      case DocumentStatus.uploaded:
        return 'Uploaded';
      case DocumentStatus.approved:
        return 'Approved';
      case DocumentStatus.needsCorrection:
        return 'Needs correction';
    }
  }

  Color color(ColorScheme scheme) {
    switch (this) {
      case DocumentStatus.notStarted:
        return const Color(0xFF8B93B0);
      case DocumentStatus.inProgress:
        return const Color(0xFFFFBF47);
      case DocumentStatus.uploaded:
        return scheme.primary;
      case DocumentStatus.approved:
        return const Color(0xFF00D4AA);
      case DocumentStatus.needsCorrection:
        return const Color(0xFFFF6B6B);
    }
  }
}

extension TestStatusLabel on TestStatus {
  String get label {
    switch (this) {
      case TestStatus.notTaken:
        return 'Not taken';
      case TestStatus.planned:
        return 'Planned';
      case TestStatus.booked:
        return 'Booked';
      case TestStatus.resultsReceived:
        return 'Results received';
      case TestStatus.improving:
        return 'Improving score';
    }
  }
}

extension ApplicationStageLabel on ApplicationStage {
  String get label {
    switch (this) {
      case ApplicationStage.notStarted:
        return 'Not started';
      case ApplicationStage.preparing:
        return 'Preparing';
      case ApplicationStage.submitted:
        return 'Submitted';
      case ApplicationStage.interviewStage:
        return 'Interview stage';
      case ApplicationStage.accepted:
        return 'Accepted';
      case ApplicationStage.rejected:
        return 'Rejected';
    }
  }
}

extension AuthProviderTypeLabel on AuthProviderType {
  String get label {
    switch (this) {
      case AuthProviderType.none:
        return 'Not connected';
      case AuthProviderType.google:
        return 'Google';
    }
  }
}

class UserProfile {
  final bool onboardingCompleted;
  final bool hasCompletedRegistration;
  final AuthProviderType authProvider;
  final String accountEmail;
  final String remoteDocumentId;
  final String fullName;
  final String age;
  final String country;
  final String city;
  final String schoolOrUniversity;
  final String studyYear;
  final List<String> targetCountries;
  final String targetCountry;
  final DegreeLevel degreeLevel;
  final String intendedMajor;
  final String intakeYear;
  final List<String> preferredUniversities;
  final String gpa;
  final String curriculum;
  final String graduationYear;
  final String achievements;
  final String englishLevel;
  final String totalBudget;
  final bool scholarshipNeeded;
  final String tuitionRange;
  final String livingCostComfort;
  final ApplicationStatus applicationStatus;

  const UserProfile({
    this.onboardingCompleted = false,
    this.hasCompletedRegistration = false,
    this.authProvider = AuthProviderType.none,
    this.accountEmail = '',
    this.remoteDocumentId = '',
    this.fullName = '',
    this.age = '',
    this.country = '',
    this.city = '',
    this.schoolOrUniversity = '',
    this.studyYear = '',
    this.targetCountries = const [],
    this.targetCountry = '',
    this.degreeLevel = DegreeLevel.bachelor,
    this.intendedMajor = '',
    this.intakeYear = '',
    this.preferredUniversities = const [],
    this.gpa = '',
    this.curriculum = '',
    this.graduationYear = '',
    this.achievements = '',
    this.englishLevel = '',
    this.totalBudget = '',
    this.scholarshipNeeded = false,
    this.tuitionRange = '',
    this.livingCostComfort = '',
    this.applicationStatus = ApplicationStatus.notStarted,
  });

  bool get hasStarterData {
    return onboardingCompleted ||
        targetCountry.isNotEmpty ||
        intendedMajor.isNotEmpty ||
        totalBudget.isNotEmpty ||
        englishLevel.isNotEmpty;
  }

  String get targetCountriesLabel {
    if (targetCountries.isNotEmpty) {
      return targetCountries.join(', ');
    }
    if (targetCountry.isNotEmpty) {
      return targetCountry;
    }
    return 'Choose target countries';
  }

  String get preferredUniversitiesLabel {
    if (preferredUniversities.isEmpty) {
      return 'Add preferred universities';
    }
    return preferredUniversities.join(', ');
  }

  String get locationLabel {
    if (country.isEmpty && city.isEmpty) {
      return 'Add your location';
    }
    if (country.isEmpty) {
      return city;
    }
    if (city.isEmpty) {
      return country;
    }
    return '$country, $city';
  }

  String get accountLabel {
    if (!hasCompletedRegistration) {
      return 'Registration pending';
    }
    if (accountEmail.isNotEmpty) {
      return accountEmail;
    }
    return '${authProvider.label} prepared';
  }

  UserProfile copyWith({
    bool? onboardingCompleted,
    bool? hasCompletedRegistration,
    AuthProviderType? authProvider,
    String? accountEmail,
    String? remoteDocumentId,
    String? fullName,
    String? age,
    String? country,
    String? city,
    String? schoolOrUniversity,
    String? studyYear,
    List<String>? targetCountries,
    String? targetCountry,
    DegreeLevel? degreeLevel,
    String? intendedMajor,
    String? intakeYear,
    List<String>? preferredUniversities,
    String? gpa,
    String? curriculum,
    String? graduationYear,
    String? achievements,
    String? englishLevel,
    String? totalBudget,
    bool? scholarshipNeeded,
    String? tuitionRange,
    String? livingCostComfort,
    ApplicationStatus? applicationStatus,
  }) {
    return UserProfile(
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      hasCompletedRegistration:
          hasCompletedRegistration ?? this.hasCompletedRegistration,
      authProvider: authProvider ?? this.authProvider,
      accountEmail: accountEmail ?? this.accountEmail,
      remoteDocumentId: remoteDocumentId ?? this.remoteDocumentId,
      fullName: fullName ?? this.fullName,
      age: age ?? this.age,
      country: country ?? this.country,
      city: city ?? this.city,
      schoolOrUniversity: schoolOrUniversity ?? this.schoolOrUniversity,
      studyYear: studyYear ?? this.studyYear,
      targetCountries: targetCountries ?? this.targetCountries,
      targetCountry: targetCountry ?? this.targetCountry,
      degreeLevel: degreeLevel ?? this.degreeLevel,
      intendedMajor: intendedMajor ?? this.intendedMajor,
      intakeYear: intakeYear ?? this.intakeYear,
      preferredUniversities:
          preferredUniversities ?? this.preferredUniversities,
      gpa: gpa ?? this.gpa,
      curriculum: curriculum ?? this.curriculum,
      graduationYear: graduationYear ?? this.graduationYear,
      achievements: achievements ?? this.achievements,
      englishLevel: englishLevel ?? this.englishLevel,
      totalBudget: totalBudget ?? this.totalBudget,
      scholarshipNeeded: scholarshipNeeded ?? this.scholarshipNeeded,
      tuitionRange: tuitionRange ?? this.tuitionRange,
      livingCostComfort: livingCostComfort ?? this.livingCostComfort,
      applicationStatus: applicationStatus ?? this.applicationStatus,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'onboardingCompleted': onboardingCompleted,
      'hasCompletedRegistration': hasCompletedRegistration,
      'authProvider': authProvider.name,
      'accountEmail': accountEmail,
      'remoteDocumentId': remoteDocumentId,
      'fullName': fullName,
      'age': age,
      'country': country,
      'city': city,
      'schoolOrUniversity': schoolOrUniversity,
      'studyYear': studyYear,
      'targetCountries': targetCountries,
      'targetCountry': targetCountry,
      'degreeLevel': degreeLevel.name,
      'intendedMajor': intendedMajor,
      'intakeYear': intakeYear,
      'preferredUniversities': preferredUniversities,
      'gpa': gpa,
      'curriculum': curriculum,
      'graduationYear': graduationYear,
      'achievements': achievements,
      'englishLevel': englishLevel,
      'totalBudget': totalBudget,
      'scholarshipNeeded': scholarshipNeeded,
      'tuitionRange': tuitionRange,
      'livingCostComfort': livingCostComfort,
      'applicationStatus': applicationStatus.name,
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final targetCountries = (json['targetCountries'] as List<dynamic>? ?? [])
        .map((item) => item as String)
        .toList();
    final preferredUniversities =
        (json['preferredUniversities'] as List<dynamic>? ?? [])
            .map((item) => item as String)
            .toList();
    final fallbackTargetCountry = json['targetCountry'] as String? ?? '';
    return UserProfile(
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      hasCompletedRegistration:
          json['hasCompletedRegistration'] as bool? ?? false,
      authProvider: authProviderTypeFromName(json['authProvider'] as String?),
      accountEmail: json['accountEmail'] as String? ?? '',
      remoteDocumentId: json['remoteDocumentId'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      age: json['age'] as String? ?? '',
      country: json['country'] as String? ?? '',
      city: json['city'] as String? ?? '',
      schoolOrUniversity: json['schoolOrUniversity'] as String? ?? '',
      studyYear: json['studyYear'] as String? ?? '',
      targetCountries: targetCountries,
      targetCountry: fallbackTargetCountry.isNotEmpty
          ? fallbackTargetCountry
          : (targetCountries.isEmpty ? '' : targetCountries.first),
      degreeLevel: degreeLevelFromName(json['degreeLevel'] as String?),
      intendedMajor: json['intendedMajor'] as String? ?? '',
      intakeYear: json['intakeYear'] as String? ?? '',
      preferredUniversities: preferredUniversities,
      gpa: json['gpa'] as String? ?? '',
      curriculum: json['curriculum'] as String? ?? '',
      graduationYear: json['graduationYear'] as String? ?? '',
      achievements: json['achievements'] as String? ?? '',
      englishLevel: json['englishLevel'] as String? ?? '',
      totalBudget: json['totalBudget'] as String? ?? '',
      scholarshipNeeded: json['scholarshipNeeded'] as bool? ?? false,
      tuitionRange: json['tuitionRange'] as String? ?? '',
      livingCostComfort: json['livingCostComfort'] as String? ?? '',
      applicationStatus: applicationStatusFromName(
        json['applicationStatus'] as String?,
      ),
    );
  }
}

class University {
  final String id;
  final String name;
  final String country;
  final String city;
  final String flag;
  final String ranking;
  final String tuition;
  final String matchScore;
  final String matchReason;
  final String deadline;
  final String colorHex;
  final List<String> programs;
  final String acceptanceRate;
  final String duration;
  final String languageRequirement;
  final String scholarshipInfo;
  final String applicationFee;
  final String intake;

  const University({
    required this.id,
    required this.name,
    required this.country,
    required this.city,
    required this.flag,
    required this.ranking,
    required this.tuition,
    required this.matchScore,
    required this.matchReason,
    required this.deadline,
    required this.colorHex,
    required this.programs,
    required this.acceptanceRate,
    required this.duration,
    required this.languageRequirement,
    required this.scholarshipInfo,
    required this.applicationFee,
    required this.intake,
  });
}

class RoadmapStep {
  final String id;
  final String title;
  final String description;
  final String icon;
  final bool isCompleted;
  final String deadline;
  final List<String> documents;
  final String answer;
  final String evidence;

  const RoadmapStep({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.isCompleted = false,
    required this.deadline,
    required this.documents,
    this.answer = '',
    this.evidence = '',
  });

  RoadmapStep copyWith({
    String? id,
    String? title,
    String? description,
    String? icon,
    bool? isCompleted,
    String? deadline,
    List<String>? documents,
    String? answer,
    String? evidence,
  }) {
    return RoadmapStep(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      isCompleted: isCompleted ?? this.isCompleted,
      deadline: deadline ?? this.deadline,
      documents: documents ?? this.documents,
      answer: answer ?? this.answer,
      evidence: evidence ?? this.evidence,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'icon': icon,
      'isCompleted': isCompleted,
      'deadline': deadline,
      'documents': documents,
      'answer': answer,
      'evidence': evidence,
    };
  }

  factory RoadmapStep.fromJson(Map<String, dynamic> json) {
    return RoadmapStep(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      icon: json['icon'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
      deadline: json['deadline'] as String? ?? '',
      documents: (json['documents'] as List<dynamic>? ?? [])
          .map((item) => item as String)
          .toList(),
      answer: json['answer'] as String? ?? '',
      evidence: json['evidence'] as String? ?? '',
    );
  }
}

class TrackerDocument {
  final String id;
  final String name;
  final String category;
  final DocumentStatus status;

  const TrackerDocument({
    required this.id,
    required this.name,
    required this.category,
    this.status = DocumentStatus.notStarted,
  });

  TrackerDocument copyWith({
    String? id,
    String? name,
    String? category,
    DocumentStatus? status,
  }) {
    return TrackerDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'status': status.name,
    };
  }

  factory TrackerDocument.fromJson(Map<String, dynamic> json) {
    return TrackerDocument(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      status: documentStatusFromName(json['status'] as String?),
    );
  }
}

class DeadlineItem {
  final String id;
  final String title;
  final DateTime date;
  final bool completed;
  final String reminderLabel;

  const DeadlineItem({
    required this.id,
    required this.title,
    required this.date,
    this.completed = false,
    this.reminderLabel = '',
  });

  DeadlineItem copyWith({
    String? id,
    String? title,
    DateTime? date,
    bool? completed,
    String? reminderLabel,
  }) {
    return DeadlineItem(
      id: id ?? this.id,
      title: title ?? this.title,
      date: date ?? this.date,
      completed: completed ?? this.completed,
      reminderLabel: reminderLabel ?? this.reminderLabel,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'date': date.toIso8601String(),
      'completed': completed,
      'reminderLabel': reminderLabel,
    };
  }

  factory DeadlineItem.fromJson(Map<String, dynamic> json) {
    return DeadlineItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      completed: json['completed'] as bool? ?? false,
      reminderLabel: json['reminderLabel'] as String? ?? '',
    );
  }
}

class TestProgress {
  final String examType;
  final TestStatus status;
  final String score;
  final String plannedDate;

  const TestProgress({
    this.examType = 'IELTS',
    this.status = TestStatus.notTaken,
    this.score = '',
    this.plannedDate = '',
  });

  TestProgress copyWith({
    String? examType,
    TestStatus? status,
    String? score,
    String? plannedDate,
  }) {
    return TestProgress(
      examType: examType ?? this.examType,
      status: status ?? this.status,
      score: score ?? this.score,
      plannedDate: plannedDate ?? this.plannedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'examType': examType,
      'status': status.name,
      'score': score,
      'plannedDate': plannedDate,
    };
  }

  factory TestProgress.fromJson(Map<String, dynamic> json) {
    return TestProgress(
      examType: json['examType'] as String? ?? 'IELTS',
      status: testStatusFromName(json['status'] as String?),
      score: json['score'] as String? ?? '',
      plannedDate: json['plannedDate'] as String? ?? '',
    );
  }
}

class EssayDraft {
  final String id;
  final String title;
  final DateTime lastEdited;
  final String content;

  const EssayDraft({
    required this.id,
    required this.title,
    required this.lastEdited,
    required this.content,
  });

  EssayDraft copyWith({
    String? id,
    String? title,
    DateTime? lastEdited,
    String? content,
  }) {
    return EssayDraft(
      id: id ?? this.id,
      title: title ?? this.title,
      lastEdited: lastEdited ?? this.lastEdited,
      content: content ?? this.content,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'lastEdited': lastEdited.toIso8601String(),
      'content': content,
    };
  }

  factory EssayDraft.fromJson(Map<String, dynamic> json) {
    return EssayDraft(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      lastEdited:
          DateTime.tryParse(json['lastEdited'] as String? ?? '') ??
          DateTime.now(),
      content: json['content'] as String? ?? '',
    );
  }
}

class ApplicationEntry {
  final String id;
  final String universityId;
  final String universityName;
  final ApplicationStage stage;

  const ApplicationEntry({
    required this.id,
    required this.universityId,
    required this.universityName,
    this.stage = ApplicationStage.notStarted,
  });

  ApplicationEntry copyWith({
    String? id,
    String? universityId,
    String? universityName,
    ApplicationStage? stage,
  }) {
    return ApplicationEntry(
      id: id ?? this.id,
      universityId: universityId ?? this.universityId,
      universityName: universityName ?? this.universityName,
      stage: stage ?? this.stage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'universityId': universityId,
      'universityName': universityName,
      'stage': stage.name,
    };
  }

  factory ApplicationEntry.fromJson(Map<String, dynamic> json) {
    return ApplicationEntry(
      id: json['id'] as String? ?? '',
      universityId: json['universityId'] as String? ?? '',
      universityName: json['universityName'] as String? ?? '',
      stage: applicationStageFromName(json['stage'] as String?),
    );
  }
}

List<University> buildDefaultUniversities() {
  return const [
    University(
      id: 'uoft',
      name: 'University of Toronto',
      country: 'Canada',
      city: 'Toronto',
      flag: '🇨🇦',
      ranking: '#18 World',
      tuition: '\$30,000/yr',
      matchScore: '96%',
      matchReason:
          'Strong CS program, flexible entry points, and good fit for international students.',
      deadline: 'Jan 15, 2027',
      colorHex: '#4E9AF1',
      programs: ['Computer Science', 'Data Science', 'AI & ML'],
      acceptanceRate: '43%',
      duration: '4 years',
      languageRequirement: 'IELTS 6.5+',
      scholarshipInfo: 'Merit scholarships',
      applicationFee: '\$180',
      intake: 'Fall 2027',
    ),
    University(
      id: 'edinburgh',
      name: 'University of Edinburgh',
      country: 'United Kingdom',
      city: 'Edinburgh',
      flag: '🇬🇧',
      ranking: '#22 World',
      tuition: '\$26,000/yr',
      matchScore: '91%',
      matchReason:
          'Strong informatics track, scholarship routes, and a clear international admissions path.',
      deadline: 'Mar 31, 2027',
      colorHex: '#9B59B6',
      programs: ['Informatics', 'Software Engineering', 'AI'],
      acceptanceRate: '44%',
      duration: '4 years',
      languageRequirement: 'IELTS 6.5+',
      scholarshipInfo: 'Global scholarships',
      applicationFee: '\$85',
      intake: 'September 2027',
    ),
    University(
      id: 'tum',
      name: 'TU Munich',
      country: 'Germany',
      city: 'Munich',
      flag: '🇩🇪',
      ranking: '#37 World',
      tuition: '\$5,000/yr',
      matchScore: '88%',
      matchReason:
          'Affordable tuition, strong engineering reputation, and growing English-language options.',
      deadline: 'May 31, 2027',
      colorHex: '#27AE60',
      programs: ['Computer Science', 'Robotics', 'Engineering'],
      acceptanceRate: '8%',
      duration: '3 years',
      languageRequirement: 'IELTS 6.0+',
      scholarshipInfo: 'Low tuition support',
      applicationFee: '\$0',
      intake: 'Winter 2027',
    ),
    University(
      id: 'mcgill',
      name: 'McGill University',
      country: 'Canada',
      city: 'Montreal',
      flag: '🇨🇦',
      ranking: '#46 World',
      tuition: '\$22,000/yr',
      matchScore: '84%',
      matchReason:
          'Strong research profile, good value, and a student-friendly city.',
      deadline: 'Jan 15, 2027',
      colorHex: '#E74C3C',
      programs: ['Computer Science', 'Mathematics', 'Statistics'],
      acceptanceRate: '46%',
      duration: '4 years',
      languageRequirement: 'IELTS 6.5+',
      scholarshipInfo: 'Entrance awards',
      applicationFee: '\$125',
      intake: 'Fall 2027',
    ),
  ];
}

List<RoadmapStep> buildDefaultRoadmapSteps() {
  return const [
    RoadmapStep(
      id: 'research_university',
      title: 'Research and choose university',
      description:
          'Choose your target university and explain why it fits your goals, budget, and future plan.',
      icon: '🔍',
      deadline: 'Step 1',
      documents: [
        'Open university matches',
        'Save strong options',
        'Choose one target university',
        'Explain why it fits you',
      ],
    ),
    RoadmapStep(
      id: 'english_preparation',
      title: 'Prepare English step by step',
      description:
          'Build a study schedule, choose a prep resource, and record your course or certificate progress.',
      icon: '📝',
      deadline: 'Step 2',
      documents: [
        'Pick IELTS, TOEFL, or Duolingo',
        'Write a weekly schedule',
        'Choose a course or official practice source',
        'Save certificate or course completion proof',
      ],
    ),
    RoadmapStep(
      id: 'upload_documents',
      title: 'Upload documents',
      description:
          'Track your upload progress for transcripts, passport, scores, and financial documents.',
      icon: '📂',
      deadline: 'Step 3',
      documents: [
        'Prepare passport and transcript',
        'Add English score or booking proof',
        'Upload financial documents',
        'Check which documents need correction',
      ],
    ),
    RoadmapStep(
      id: 'essay_support',
      title: 'Write essays and get feedback',
      description:
          'Use guidance, templates, and advice to draft your essay, then review feedback on your text.',
      icon: '✍️',
      deadline: 'Step 4',
      documents: [
        'Read the essay template',
        'Write your main story and motivation',
        'Save your essay draft',
        'Review feedback and revise',
      ],
    ),
    RoadmapStep(
      id: 'application_submission',
      title: 'Apply step by step',
      description:
          'Follow the application sequence carefully, add each university, and record your next action.',
      icon: '🚀',
      deadline: 'Step 5',
      documents: [
        'Open the university portal',
        'Fill in the form section by section',
        'Upload documents and essays',
        'Track each university stage',
      ],
    ),
    RoadmapStep(
      id: 'interview_and_results',
      title: 'Interview, decisions, and next moves',
      description:
          'Prepare for interviews, track offers, and write your plan for the final decision or visa next steps.',
      icon: '🎯',
      deadline: 'Step 6',
      documents: [
        'Prepare common interview answers',
        'Check portals and email weekly',
        'Compare offers and deadlines',
        'Write your final next-step plan',
      ],
    ),
  ];
}

List<TrackerDocument> buildDefaultDocuments() {
  return const [
    TrackerDocument(
      id: 'passport',
      name: 'Passport Copy',
      category: 'Identity',
      status: DocumentStatus.uploaded,
    ),
    TrackerDocument(
      id: 'transcript',
      name: 'Official Transcript',
      category: 'Academic',
      status: DocumentStatus.approved,
    ),
    TrackerDocument(
      id: 'motivation',
      name: 'Motivation Letter',
      category: 'Essays',
      status: DocumentStatus.inProgress,
    ),
    TrackerDocument(
      id: 'recommendation',
      name: 'Recommendation Letters',
      category: 'References',
      status: DocumentStatus.notStarted,
    ),
    TrackerDocument(
      id: 'ielts',
      name: 'IELTS Certificate',
      category: 'Tests',
      status: DocumentStatus.notStarted,
    ),
  ];
}

List<DeadlineItem> buildDefaultDeadlines() {
  final now = DateTime.now();
  return [
    DeadlineItem(
      id: 'deadline_essay',
      title: 'Personal statement first draft',
      date: DateTime(now.year, now.month, now.day + 14),
      reminderLabel: '3 days before',
    ),
    DeadlineItem(
      id: 'deadline_exam',
      title: 'Book IELTS exam',
      date: DateTime(now.year, now.month, now.day + 25),
      reminderLabel: '1 week before',
    ),
  ];
}

List<EssayDraft> buildDefaultEssayDrafts() {
  return [
    EssayDraft(
      id: 'essay_1',
      title: 'Why I want to study abroad',
      lastEdited: DateTime.now(),
      content:
          'I want to study in an international environment that pushes my academic and personal growth...',
    ),
  ];
}
