import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:admitai/main.dart';
import 'package:admitai/src/app_state.dart';
import 'package:admitai/src/models.dart';
import 'package:admitai/src/notification_service.dart';
import 'package:admitai/src/profile_access_policy.dart';

Future<void> _pumpApp(WidgetTester tester, AppState appState) async {
  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    AdmitlyApp(
      appState: appState,
      navigatorKey: navigatorKey,
      notificationService: AdmitPathNotificationService(
        navigatorKey: navigatorKey,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 450));
}

void _seedDashboardAccess(
  AppState appState, {
  String fullName = 'Aruzhan',
  String targetCountry = 'Canada',
  String totalBudget = '\$20k-\$35k',
  String intendedMajor = 'Computer Science',
  String englishLevel = 'Advanced (C1)',
  DegreeLevel degreeLevel = DegreeLevel.bachelor,
  ApplicationStatus applicationStatus = ApplicationStatus.researching,
}) {
  appState.completeOnboarding(
    targetCountry: targetCountry,
    totalBudget: totalBudget,
    intendedMajor: intendedMajor,
    englishLevel: englishLevel,
  );
  appState.completeRegistration(authProvider: AuthProviderType.google);
  appState.updateProfile(
    fullName: fullName,
    age: '17',
    country: 'Kazakhstan',
    city: 'Almaty',
    schoolOrUniversity: 'NIS',
    studyYear: 'Grade 11',
    gpa: '3.8/4.0',
    curriculum: 'National Curriculum',
    graduationYear: '2027',
    achievements: 'Olympiad finalist',
  );
  appState.updateGoals(
    targetCountry: targetCountry,
    degreeLevel: degreeLevel,
    intendedMajor: intendedMajor,
    intakeYear: '2027',
    totalBudget: totalBudget,
    scholarshipNeeded: true,
    tuitionRange: '\$10k-\$25k',
    livingCostComfort: 'Mid-range',
  );
  appState.updateProgressOverview(
    englishLevel: englishLevel,
    applicationStatus: applicationStatus,
    examType: 'IELTS',
    testStatus: TestStatus.planned,
    testScore: '',
    plannedDate: '2026-11-15',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('first launch shows splash then auth', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      AdmitlyApp(
        appState: appState,
        navigatorKey: navigatorKey,
        notificationService: AdmitPathNotificationService(
          navigatorKey: navigatorKey,
        ),
      ),
    );
    expect(find.text('AdmitPath'), findsOneWidget);
    expect(find.text('Your AI study abroad assistant'), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Sign up'), findsOneWidget);
    expect(find.text('Create an account, it’s free'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('saved onboarding data routes unauthenticated user to auth', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    appState.completeOnboarding(
      targetCountry: 'Canada',
      totalBudget: '\$20k-\$35k',
      intendedMajor: 'Computer Science',
      englishLevel: 'Advanced (C1)',
    );

    await _pumpApp(tester, appState);

    expect(find.text('Sign up'), findsOneWidget);
    expect(find.text('Create an account, it’s free'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  test('profile access policy requires the core onboarding fields', () {
    const incompleteProfile = UserProfile(
      onboardingCompleted: true,
      targetCountry: 'Canada',
      intendedMajor: 'Computer Science',
      totalBudget: '\$20k-\$35k',
      englishLevel: 'Advanced (C1)',
    );

    final missing = ProfileAccessPolicy.missingRequiredFields(
      profile: incompleteProfile,
      testProgress: const TestProgress(),
    );

    expect(missing, contains('fullName'));
    expect(missing, isNot(contains('applicationStage')));
  });

  test('profile access policy flags missing Firestore stage fields', () {
    const completeProfile = UserProfile(
      onboardingCompleted: true,
      fullName: 'Aruzhan',
      targetCountry: 'Canada',
      intendedMajor: 'Computer Science',
      englishLevel: 'Advanced (C1)',
      totalBudget: '\$20k-\$35k',
      applicationStatus: ApplicationStatus.researching,
    );

    final missing = ProfileAccessPolicy.missingRequiredFields(
      profile: completeProfile,
      testProgress: const TestProgress(),
      firestoreDocument: const {
        'profile': {
          'onboardingCompleted': true,
          'fullName': 'Aruzhan',
          'targetCountry': 'Canada',
          'degreeLevel': 'bachelor',
          'intendedMajor': 'Computer Science',
          'englishLevel': 'Advanced (C1)',
          'totalBudget': '\$20k-\$35k',
        },
        'testProgress': {'status': 'notTaken'},
      },
    );

    expect(missing, contains('applicationStage'));
  });

  test(
    'profile access policy allows dashboard access once required fields exist',
    () {
      const completeProfile = UserProfile(
        onboardingCompleted: true,
        hasCompletedRegistration: true,
        fullName: 'Aruzhan',
        targetCountry: 'Canada',
        intendedMajor: 'Computer Science',
        englishLevel: 'Advanced (C1)',
        totalBudget: '\$20k-\$35k',
        applicationStatus: ApplicationStatus.researching,
      );

      expect(
        ProfileAccessPolicy.canAccessDashboard(
          profile: completeProfile,
          testProgress: const TestProgress(),
        ),
        isTrue,
      );
    },
  );

  testWidgets('onboarding shows the full editable study profile sections', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    appState.completeRegistration(authProvider: AuthProviderType.google);

    await _pumpApp(tester, appState);

    expect(find.byKey(const ValueKey('onboarding-cover')), findsOneWidget);
    expect(find.text('Tap to continue'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding-cover')));
    await tester.pumpAndSettle();

    expect(find.text('Smart University Matching'), findsOneWidget);
    expect(
      find.text(
        'Get personalized university suggestions based on your goals, budget, and academic background.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Documents Made Simple'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Your AI Admission Assistant'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Build Your AdmitPath Profile'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('1. Personal Info'),
      find.byType(ListView).first,
      const Offset(0, -260),
    );
    expect(find.text('1. Personal Info'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('2. Study Goals'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('2. Study Goals'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('3. Academic Background'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('3. Academic Background'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('4. English / Test Status'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('4. English / Test Status'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('5. Budget'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('5. Budget'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('6. Application Stage'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('6. Application Stage'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Save Profile'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('Save Profile'), findsOneWidget);
  });

  testWidgets(
    'home dashboard shows main AdmitPath progress actions and cards',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final appState = AppState.empty(prefs: prefs);
      _seedDashboardAccess(appState);

      await _pumpApp(tester, appState);

      expect(find.text('Welcome, Aruzhan'), findsOneWidget);
      expect(
        find.text('Your study abroad journey in one place'),
        findsOneWidget,
      );
      expect(find.text('Main Progress Summary'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Next Urgent Actions'),
        find.byType(ListView).first,
        const Offset(0, -120),
      );
      expect(find.text('Next Urgent Actions'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Saved Universities Preview'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Saved Universities Preview'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Deadlines Preview'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Deadlines Preview'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Documents Preview'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Documents Preview'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Language and Test Status'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Language and Test Status'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Goals and Budget Preview'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Goals and Budget Preview'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('AI Guidance'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('AI Guidance'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Notifications and Reminders'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Notifications and Reminders'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('Quick Actions'),
        find.byType(ListView).first,
        const Offset(0, -250),
      );
      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('Update Goals'), findsWidgets);
      expect(find.text('Manage Progress'), findsWidgets);
      expect(find.text('My Universities'), findsOneWidget);
      expect(find.text('Documents'), findsWidgets);
      expect(find.text('Deadlines'), findsWidgets);
      expect(find.text('AI Guidance'), findsWidgets);
    },
  );

  testWidgets('editing profile updates home summary immediately', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    _seedDashboardAccess(
      appState,
      fullName: 'Amina',
      targetCountry: 'Germany',
      totalBudget: '\$10k-\$20k',
      intendedMajor: 'Engineering',
      englishLevel: 'Intermediate (B1-B2)',
    );

    await _pumpApp(tester, appState);

    await tester.dragUntilVisible(
      find.text('Quick Actions'),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    await tester.ensureVisible(find.text('Edit Profile').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Aruzhan Sarsen');
    await tester.enterText(
      find.byType(TextField).at(3),
      'Nazarbayev University',
    );

    final saveButton = find.byKey(const ValueKey('form-save-button'));
    await tester.dragUntilVisible(
      saveButton,
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(appState.profile.fullName, 'Aruzhan Sarsen');
    expect(appState.profile.schoolOrUniversity, 'Nazarbayev University');
  });

  testWidgets('AI guidance shows suggested questions and disclaimer', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    _seedDashboardAccess(
      appState,
      targetCountry: 'Germany',
      totalBudget: '\$10k-\$20k',
      intendedMajor: 'Engineering',
      englishLevel: 'Intermediate (B1-B2)',
    );

    await _pumpApp(tester, appState);

    await tester.dragUntilVisible(
      find.text('Ask AI'),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    await tester.ensureVisible(find.text('Ask AI').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask AI').first);
    await tester.pumpAndSettle();

    expect(find.text('AI Guidance'), findsOneWidget);
    expect(find.text('Suggested questions'), findsOneWidget);
    expect(find.text('What should I do first?'), findsOneWidget);
    expect(find.textContaining('AI guidance is supportive'), findsOneWidget);
  });

  testWidgets('deadlines page opens from the dashboard quick action', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    _seedDashboardAccess(appState);

    await _pumpApp(tester, appState);

    await tester.dragUntilVisible(
      find.text('Manage deadlines'),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    await tester.ensureVisible(find.text('Manage deadlines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage deadlines').first);
    await tester.pumpAndSettle();

    expect(find.text('Deadlines'), findsOneWidget);
    expect(find.text('Next deadline'), findsOneWidget);
  });

  testWidgets('documents page shows upload workflow guidance', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    _seedDashboardAccess(
      appState,
      targetCountry: 'Germany',
      totalBudget: '\$10k-\$20k',
      intendedMajor: 'Engineering',
      englishLevel: 'Intermediate (B1-B2)',
    );

    await _pumpApp(tester, appState);

    await tester.dragUntilVisible(
      find.text('Manage documents'),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    await tester.ensureVisible(find.text('Manage documents'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage documents').first);
    await tester.pumpAndSettle();

    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('How uploads work'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Required documents'),
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    expect(find.text('Required documents'), findsOneWidget);
  });

  testWidgets('university match shows suggestions and saves a university', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);
    _seedDashboardAccess(appState);

    await _pumpApp(tester, appState);

    await tester.dragUntilVisible(
      find.text('Find more'),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    await tester.ensureVisible(find.text('Find more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find more').first);
    await tester.pumpAndSettle();

    expect(find.text('University Match'), findsOneWidget);
    expect(find.text('Using local profile data'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('University of Toronto'),
      find.byType(ListView).first,
      const Offset(0, -250),
    );
    expect(find.text('University of Toronto'), findsOneWidget);
    await tester.ensureVisible(find.text('Save university').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save university').first);
    await tester.pumpAndSettle();

    expect(appState.shortlistedUniversityIds, isNotEmpty);
    expect(appState.shortlistedUniversityIds.length, 1);
    expect(find.text('Remove saved'), findsOneWidget);
  });

  test('state persists to shared preferences', () async {
    final prefs = await SharedPreferences.getInstance();
    final appState = AppState.empty(prefs: prefs);

    appState.completeOnboarding(
      targetCountry: 'United Kingdom',
      totalBudget: '\$35k-\$50k',
      intendedMajor: 'Business',
      englishLevel: 'Advanced (C1)',
    );
    appState.completeRegistration(authProvider: AuthProviderType.google);
    appState.updateGoals(
      targetCountry: 'United Kingdom',
      degreeLevel: DegreeLevel.master,
      intendedMajor: 'Business',
      intakeYear: '2027',
      totalBudget: '\$35k-\$50k',
      scholarshipNeeded: true,
      tuitionRange: '\$15k-\$25k',
      livingCostComfort: 'Mid-range',
    );

    await Future<void>.delayed(const Duration(milliseconds: 1));

    final reloadedState = AppState.fromPrefs(prefs);
    expect(reloadedState.profile.targetCountry, 'United Kingdom');
    expect(reloadedState.profile.degreeLevel, DegreeLevel.master);
    expect(reloadedState.profile.intakeYear, '2027');
    expect(reloadedState.profile.scholarshipNeeded, isTrue);
    expect(reloadedState.profile.hasCompletedRegistration, isTrue);
    expect(reloadedState.profile.authProvider, AuthProviderType.google);
  });
}
