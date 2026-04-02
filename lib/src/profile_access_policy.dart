import 'models.dart';

class ProfileAccessPolicy {
  const ProfileAccessPolicy._();

  static const List<String> requiredFieldKeys = [
    'fullName',
    'targetCountry',
    'degreeLevel',
    'intendedMajor',
    'budget',
    'englishLevelOrTestStatus',
    'applicationStage',
  ];

  static bool canAccessDashboard({
    required UserProfile profile,
    required TestProgress testProgress,
    Map<String, dynamic>? firestoreDocument,
  }) {
    return missingRequiredFields(
      profile: profile,
      testProgress: testProgress,
      firestoreDocument: firestoreDocument,
    ).isEmpty;
  }

  static List<String> missingRequiredFields({
    required UserProfile profile,
    required TestProgress testProgress,
    Map<String, dynamic>? firestoreDocument,
  }) {
    final usingFirestore =
        firestoreDocument != null && firestoreDocument.isNotEmpty;
    final rawProfile = _readProfileMap(firestoreDocument);
    final rawTest = _readTestMap(firestoreDocument);

    final onboardingCompleted = usingFirestore
        ? (_readBool(rawProfile, 'onboardingCompleted') ||
              _readBool(firestoreDocument, 'onboardingCompleted'))
        : profile.onboardingCompleted;

    if (!onboardingCompleted) {
      return List<String>.from(requiredFieldKeys);
    }

    final fullName = usingFirestore
        ? _readString(rawProfile, 'fullName')
        : profile.fullName.trim();
    final targetCountry = usingFirestore
        ? _readTargetCountry(rawProfile)
        : profile.targetCountry.trim();
    final degreeLevel = usingFirestore
        ? _readString(rawProfile, 'degreeLevel')
        : profile.degreeLevel.name;
    final intendedMajor = usingFirestore
        ? _readString(rawProfile, 'intendedMajor')
        : profile.intendedMajor.trim();
    final budget = usingFirestore
        ? _firstNonEmpty([
            _readString(rawProfile, 'totalBudget'),
            _readString(rawProfile, 'budget'),
          ])
        : profile.totalBudget.trim();
    final applicationStage = usingFirestore
        ? _firstNonEmpty([
            _readString(rawProfile, 'applicationStatus'),
            _readString(rawProfile, 'applicationStage'),
          ])
        : profile.applicationStatus.name;

    final englishLevel = usingFirestore
        ? _readString(rawProfile, 'englishLevel')
        : profile.englishLevel.trim();
    final testStatus = usingFirestore
        ? _firstNonEmpty([
            _readString(rawTest, 'status'),
            _readString(rawTest, 'testStatus'),
            _readString(rawProfile, 'testStatus'),
          ])
        : testProgress.status.name;
    final testScore = usingFirestore
        ? _readString(rawTest, 'score')
        : testProgress.score.trim();
    final plannedDate = usingFirestore
        ? _firstNonEmpty([
            _readString(rawTest, 'plannedDate'),
            _readString(rawTest, 'testPlannedDate'),
          ])
        : testProgress.plannedDate.trim();

    final missing = <String>[];
    if (fullName.isEmpty) {
      missing.add('fullName');
    }
    if (targetCountry.isEmpty) {
      missing.add('targetCountry');
    }
    if (degreeLevel.isEmpty) {
      missing.add('degreeLevel');
    }
    if (intendedMajor.isEmpty) {
      missing.add('intendedMajor');
    }
    if (budget.isEmpty) {
      missing.add('budget');
    }
    if (applicationStage.isEmpty) {
      missing.add('applicationStage');
    }

    final hasEnglishRequirement =
        englishLevel.isNotEmpty ||
        _hasMeaningfulTestInfo(
          status: testStatus,
          score: testScore,
          plannedDate: plannedDate,
        );
    if (!hasEnglishRequirement) {
      missing.add('englishLevelOrTestStatus');
    }

    return missing;
  }

  static Map<String, dynamic> _readProfileMap(Map<String, dynamic>? document) {
    if (document == null) {
      return const <String, dynamic>{};
    }
    final nested = document['profile'];
    if (nested is Map<String, dynamic>) {
      return nested;
    }
    if (nested is Map) {
      return nested.map((key, value) => MapEntry(key.toString(), value));
    }
    return document;
  }

  static Map<String, dynamic> _readTestMap(Map<String, dynamic>? document) {
    if (document == null) {
      return const <String, dynamic>{};
    }
    final nested = document['testProgress'];
    if (nested is Map<String, dynamic>) {
      return nested;
    }
    if (nested is Map) {
      return nested.map((key, value) => MapEntry(key.toString(), value));
    }
    return const <String, dynamic>{};
  }

  static String _readTargetCountry(Map<String, dynamic> rawProfile) {
    final directValue = _readString(rawProfile, 'targetCountry');
    if (directValue.isNotEmpty) {
      return directValue;
    }

    final listValue = rawProfile['targetCountries'];
    if (listValue is List) {
      for (final item in listValue) {
        final normalized = item?.toString().trim() ?? '';
        if (normalized.isNotEmpty) {
          return normalized;
        }
      }
    }

    return '';
  }

  static bool _hasMeaningfulTestInfo({
    required String status,
    required String score,
    required String plannedDate,
  }) {
    final normalizedStatus = status.trim();
    if (score.trim().isNotEmpty || plannedDate.trim().isNotEmpty) {
      return true;
    }
    return normalizedStatus == TestStatus.planned.name ||
        normalizedStatus == TestStatus.booked.name ||
        normalizedStatus == TestStatus.resultsReceived.name ||
        normalizedStatus == TestStatus.improving.name;
  }

  static bool _readBool(Map<String, dynamic>? source, String key) {
    if (source == null) {
      return false;
    }
    return source[key] as bool? ?? false;
  }

  static String _readString(Map<String, dynamic>? source, String key) {
    if (source == null) {
      return '';
    }
    final value = source[key];
    if (value == null) {
      return '';
    }
    if (value is String) {
      return value.trim();
    }
    return value.toString().trim();
  }

  static String _firstNonEmpty(List<String> values) {
    for (final value in values) {
      if (value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return '';
  }
}
