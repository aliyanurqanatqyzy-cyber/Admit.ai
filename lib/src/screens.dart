import 'dart:async';

import 'package:flutter/material.dart';

import 'app_logo.dart';
import 'app_state.dart';
import 'dashboard_repository.dart';
import 'design_system.dart';
import 'document_upload_widgets.dart';
import 'documents_repository.dart';
import 'models.dart';
import 'profile_access_policy.dart';
import 'roadmap_repository.dart';
import 'university_match_repository.dart';

String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

InputDecoration _inputDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: AppColors.surface,
    labelStyle: const TextStyle(color: AppColors.textSecondary),
    hintStyle: const TextStyle(color: AppColors.textMuted),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.primary),
    ),
  );
}

void _showSavedMessage(BuildContext context, String label) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(label), behavior: SnackBarBehavior.floating),
  );
}

String _formatDashboardDate(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[value.month - 1]} ${value.day}, ${value.year}';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const DashboardRepository _dashboardRepository = DashboardRepository();

  Stream<DashboardSnapshot>? _dashboardStream;
  String _dashboardStreamKey = '';
  bool _redirectScheduled = false;

  void _navigate(BuildContext context, int index) {
    const routes = ['/home', '/match', '/roadmap', '/tracker'];
    if (index != 0) {
      Navigator.pushReplacementNamed(context, routes[index]);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.profile.hasCompletedRegistration.toString(),
      state.profile.onboardingCompleted.toString(),
    ].join('|');
    if (_dashboardStream == null || _dashboardStreamKey != nextKey) {
      _dashboardStreamKey = nextKey;
      _dashboardStream = _dashboardRepository.watchDashboard(state);
    }
  }

  void _scheduleProtectedRedirect(String routeName) {
    if (_redirectScheduled) {
      return;
    }
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.pushReplacementNamed(context, routeName);
    });
  }

  _DashboardNavAction _continueJourneyAction(DashboardSnapshot dashboard) {
    if (dashboard.nextUpcomingDeadline != null) {
      return const _DashboardNavAction(
        label: 'Continue journey',
        routeName: '/deadlines',
      );
    }
    if (dashboard.firstMissingImportantDocument != null) {
      return const _DashboardNavAction(
        label: 'Continue journey',
        routeName: '/tracker',
      );
    }
    if (dashboard.hasIncompleteLanguageInfo) {
      return const _DashboardNavAction(
        label: 'Continue journey',
        routeName: '/manage-progress',
      );
    }
    if (dashboard.pendingApplication != null) {
      return const _DashboardNavAction(
        label: 'Continue journey',
        routeName: '/roadmap',
      );
    }
    if (dashboard.savedUniversitiesCount == 0) {
      return const _DashboardNavAction(
        label: 'Continue journey',
        routeName: '/match',
      );
    }
    return const _DashboardNavAction(
      label: 'Continue journey',
      routeName: '/saved-universities',
    );
  }

  List<_UrgentActionData> _buildUrgentActions(DashboardSnapshot dashboard) {
    final actions = <_UrgentActionData>[];
    final nextDeadline = dashboard.nextUpcomingDeadline;
    if (nextDeadline != null) {
      actions.add(
        _UrgentActionData(
          title: nextDeadline.title,
          subtitle:
              'Due ${_formatDashboardDate(nextDeadline.date)} • ${nextDeadline.reminderLabel.isEmpty ? 'Reminder ready' : nextDeadline.reminderLabel}',
          buttonLabel: 'Manage',
          routeName: '/deadlines',
          icon: Icons.alarm_rounded,
          color: AppColors.warning,
        ),
      );
    }

    final missingDocument = dashboard.firstMissingImportantDocument;
    if (missingDocument != null) {
      actions.add(
        _UrgentActionData(
          title: 'Missing document: ${missingDocument.name}',
          subtitle:
              '${missingDocument.category} • ${missingDocument.status.label}',
          buttonLabel: 'Open',
          routeName: '/tracker',
          icon: Icons.description_rounded,
          color: AppColors.accentOrange,
        ),
      );
    }

    if (dashboard.hasIncompleteLanguageInfo) {
      actions.add(
        _UrgentActionData(
          title: 'Complete your language test info',
          subtitle: dashboard.profile.englishLevel.isEmpty
              ? 'English level is still missing'
              : 'Test details are still incomplete',
          buttonLabel: 'Update',
          routeName: '/manage-progress',
          icon: Icons.record_voice_over_rounded,
          color: AppColors.accentPink,
        ),
      );
    }

    final pendingApplication = dashboard.pendingApplication;
    if (pendingApplication != null) {
      actions.add(
        _UrgentActionData(
          title: 'Pending application step',
          subtitle:
              '${pendingApplication.universityName} • ${pendingApplication.stage.label}',
          buttonLabel: 'Continue',
          routeName: '/manage-progress',
          icon: Icons.task_alt_rounded,
          color: AppColors.primary,
        ),
      );
    } else if (dashboard.savedUniversitiesCount > 0) {
      actions.add(
        const _UrgentActionData(
          title: 'Create your first application entry',
          subtitle: 'Turn your shortlist into a real application plan.',
          buttonLabel: 'Start',
          routeName: '/manage-progress',
          icon: Icons.playlist_add_check_circle_rounded,
          color: AppColors.primary,
        ),
      );
    }

    return actions.take(4).toList();
  }

  List<_DashboardQuickAction> _buildQuickActions() {
    return const [
      _DashboardQuickAction(
        label: 'Edit Profile',
        subtitle: 'Personal info and background',
        icon: Icons.manage_accounts_rounded,
        routeName: '/edit-profile',
      ),
      _DashboardQuickAction(
        label: 'Update Goals',
        subtitle: 'Country, major, intake, budget',
        icon: Icons.flag_rounded,
        routeName: '/edit-goals',
      ),
      _DashboardQuickAction(
        label: 'Manage Progress',
        subtitle: 'Applications, tests, essays',
        icon: Icons.timeline_rounded,
        routeName: '/manage-progress',
      ),
      _DashboardQuickAction(
        label: 'My Universities',
        subtitle: 'Saved shortlist and priorities',
        icon: Icons.school_rounded,
        routeName: '/saved-universities',
      ),
      _DashboardQuickAction(
        label: 'Documents',
        subtitle: 'Uploads and document status',
        icon: Icons.folder_open_rounded,
        routeName: '/tracker',
      ),
      _DashboardQuickAction(
        label: 'Deadlines',
        subtitle: 'Upcoming reminders and due dates',
        icon: Icons.event_rounded,
        routeName: '/deadlines',
      ),
      _DashboardQuickAction(
        label: 'AI Guidance',
        subtitle: 'Ask focused admission questions',
        icon: Icons.auto_awesome_rounded,
        routeName: '/ai-guidance',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<DashboardSnapshot>(
          stream: _dashboardStream,
          initialData: DashboardSnapshot.fromLocal(state),
          builder: (context, snapshot) {
            final dashboard = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : DashboardSnapshot.fromLocal(state);
            final isRegistered =
                dashboard.profile.hasCompletedRegistration ||
                state.hasCompletedRegistration;
            final canAccessDashboard = ProfileAccessPolicy.canAccessDashboard(
              profile: dashboard.profile,
              testProgress: dashboard.testProgress,
            );
            if (!isRegistered) {
              _scheduleProtectedRedirect('/auth');
              return const _DashboardRedirectState(
                title: 'Preparing your workspace',
                subtitle: 'Checking your secure sign-in state...',
              );
            }
            if (!canAccessDashboard) {
              _scheduleProtectedRedirect('/onboarding');
              return const _DashboardRedirectState(
                title: 'Finish your profile first',
                subtitle:
                    'AdmitPath needs your required onboarding details before opening the homepage.',
              );
            }

            _redirectScheduled = false;

            final name = dashboard.profile.fullName.trim();
            final firstName = name.isEmpty ? '' : name.split(' ').first;
            final welcomeTitle = firstName.isEmpty
                ? 'Welcome back'
                : 'Welcome, $firstName';
            final continueJourney = _continueJourneyAction(dashboard);
            final urgentActions = _buildUrgentActions(dashboard);
            final quickActions = _buildQuickActions();
            final savedPreview = dashboard.savedUniversitiesPreview;
            final upcomingDeadlines = dashboard.upcomingDeadlines;
            final missingDocuments = dashboard.missingOrPendingDocuments
                .take(3)
                .toList();
            final targetCountry = dashboard.profile.targetCountry.isEmpty
                ? 'Choose target country'
                : dashboard.profile.targetCountry;
            final intendedMajor = dashboard.profile.intendedMajor.isEmpty
                ? 'Choose intended major'
                : dashboard.profile.intendedMajor;
            final scoreLabel = dashboard.testProgress.score.trim().isEmpty
                ? 'No score yet'
                : dashboard.testProgress.score.trim();
            final plannedDate =
                dashboard.testProgress.plannedDate.trim().isEmpty
                ? 'No planned date'
                : dashboard.testProgress.plannedDate.trim();

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
              children: [
                _DashboardWelcomeCard(
                  title: welcomeTitle,
                  subtitle: 'Your study abroad journey in one place',
                  initials: _initialsFromName(name),
                  profileCompletionPercent: dashboard.profileCompletionPercent,
                  onboardingCompleted: dashboard.profile.onboardingCompleted,
                  onAvatarTap: () =>
                      Navigator.pushNamed(context, '/edit-profile'),
                ),
                const SizedBox(height: 16),
                _DashboardHeroCard(
                  targetCountry: targetCountry,
                  intendedMajor: intendedMajor,
                  degreeLevelLabel: dashboard.profile.degreeLevel.label,
                  stageLabel: dashboard.profile.applicationStatus.label,
                  progressPercent: dashboard.readinessPercent,
                  profileCompletionPercent: dashboard.profileCompletionPercent,
                  continueJourneyLabel: continueJourney.label,
                  onContinueJourney: () =>
                      Navigator.pushNamed(context, continueJourney.routeName),
                  dataSourceLabel: dashboard.usingFirestoreData
                      ? 'Live sync'
                      : 'Local preview',
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Next Urgent Actions',
                  subtitle:
                      'The dashboard surfaces the changing tasks that matter most right now.',
                  primaryAction: StatusBadge(
                    label: '${urgentActions.length} active',
                    color: urgentActions.isEmpty
                        ? AppColors.primary
                        : AppColors.warning,
                  ),
                  child: urgentActions.isEmpty
                      ? const _DashboardEmptyState(
                          icon: Icons.task_alt_rounded,
                          title: 'You are caught up for now',
                          message:
                              'Add more deadlines, documents, or application steps and new urgent actions will appear here.',
                        )
                      : _UrgentActionsGrid(actions: urgentActions),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Saved Universities Preview',
                  subtitle:
                      'Keep your shortlist visible so research turns into a real application plan.',
                  primaryAction: GradientButton(
                    label: 'View all',
                    small: true,
                    icon: Icons.open_in_new_rounded,
                    onTap: () =>
                        Navigator.pushNamed(context, '/saved-universities'),
                  ),
                  child: savedPreview.isEmpty
                      ? _SectionEmptyCard(
                          icon: Icons.school_rounded,
                          title: 'You haven’t saved any universities yet',
                          message:
                              'Save your first options so AdmitPath can personalize deadlines, documents, and next steps.',
                          primaryLabel: 'Find more',
                          onPrimaryTap: () =>
                              Navigator.pushNamed(context, '/match'),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusBadge(
                              label:
                                  '${dashboard.savedUniversitiesCount} saved',
                              color: AppColors.accent,
                            ),
                            const SizedBox(height: 12),
                            ...savedPreview.map(
                              (university) => _PreviewItemRow(
                                icon: Icons.school_rounded,
                                title: university,
                                subtitle: 'Saved university',
                                trailing: const StatusBadge(
                                  label: 'Saved',
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: SecondaryAction(
                                label: 'Find more',
                                icon: Icons.search_rounded,
                                onTap: () =>
                                    Navigator.pushNamed(context, '/match'),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Deadlines Preview',
                  subtitle:
                      'See the next dates that could change your application timeline.',
                  primaryAction: GradientButton(
                    label: 'Manage deadlines',
                    small: true,
                    icon: Icons.calendar_month_rounded,
                    onTap: () => Navigator.pushNamed(context, '/deadlines'),
                  ),
                  child: upcomingDeadlines.isEmpty
                      ? _SectionEmptyCard(
                          icon: Icons.event_busy_rounded,
                          title: 'Add your first deadline',
                          message:
                              'Application, scholarship, language test, and visa reminders will show up here.',
                          primaryLabel: 'Add deadline',
                          onPrimaryTap: () =>
                              Navigator.pushNamed(context, '/deadlines'),
                        )
                      : Column(
                          children: upcomingDeadlines
                              .map(
                                (deadline) => _PreviewItemRow(
                                  icon: Icons.event_rounded,
                                  title: deadline.title,
                                  subtitle:
                                      '${_formatDashboardDate(deadline.date)} • ${deadline.reminderLabel.isEmpty ? 'Reminder ready' : deadline.reminderLabel}',
                                  trailing: StatusBadge(
                                    label: deadline.completed
                                        ? 'Done'
                                        : 'Upcoming',
                                    color: deadline.completed
                                        ? AppColors.accent
                                        : AppColors.warning,
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Documents Preview',
                  subtitle:
                      'Track what is complete, what is missing, and what still needs attention.',
                  primaryAction: GradientButton(
                    label: 'Manage documents',
                    small: true,
                    icon: Icons.folder_open_rounded,
                    onTap: () => Navigator.pushNamed(context, '/tracker'),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          InfoPill(
                            label: 'Completion',
                            value:
                                '${dashboard.completedDocumentsCount}/${dashboard.documents.length}',
                            highlightColor: AppColors.accent,
                          ),
                          InfoPill(
                            label: 'Missing',
                            value: '${dashboard.missingDocumentsCount}',
                            highlightColor: AppColors.accentOrange,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (missingDocuments.isEmpty)
                        const Text(
                          'All current documents are uploaded or approved.',
                          style: AppText.body,
                        )
                      else
                        ...missingDocuments.map(
                          (document) => _PreviewItemRow(
                            icon: Icons.description_outlined,
                            title: document.name,
                            subtitle: document.status.label,
                            trailing: StatusBadge(
                              label: document.status.label,
                              color: AppColors.accentOrange,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Language and Test Status',
                  subtitle:
                      'Keep your English level and exam progress updated so matching stays useful.',
                  primaryAction: GradientButton(
                    label: 'Update test info',
                    small: true,
                    icon: Icons.edit_note_rounded,
                    onTap: () =>
                        Navigator.pushNamed(context, '/manage-progress'),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      InfoPill(
                        label: 'English level',
                        value: dashboard.profile.englishLevel.isEmpty
                            ? 'Not added'
                            : dashboard.profile.englishLevel,
                        highlightColor: AppColors.primary,
                      ),
                      InfoPill(
                        label: 'Test type',
                        value: dashboard.testProgress.examType,
                        highlightColor: AppColors.accent,
                      ),
                      InfoPill(
                        label: 'Status',
                        value: dashboard.testProgress.status.label,
                        highlightColor: AppColors.warning,
                      ),
                      InfoPill(
                        label: 'Score',
                        value: scoreLabel,
                        highlightColor: AppColors.accentOrange,
                      ),
                      InfoPill(
                        label: 'Planned date',
                        value: plannedDate,
                        highlightColor: AppColors.accentPink,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Goals and Budget Preview',
                  subtitle:
                      'These details change over time, so they stay easy to review and update here.',
                  primaryAction: GradientButton(
                    label: 'Update goals',
                    small: true,
                    icon: Icons.flag_rounded,
                    onTap: () => Navigator.pushNamed(context, '/edit-goals'),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      InfoPill(
                        label: 'Target country',
                        value: targetCountry,
                        highlightColor: AppColors.primary,
                      ),
                      InfoPill(
                        label: 'Budget',
                        value: dashboard.profile.totalBudget.isEmpty
                            ? 'Not set'
                            : dashboard.profile.totalBudget,
                        highlightColor: AppColors.warning,
                      ),
                      InfoPill(
                        label: 'Scholarship',
                        value: dashboard.profile.scholarshipNeeded
                            ? 'Needed'
                            : 'Not required',
                        highlightColor: AppColors.accent,
                      ),
                      InfoPill(
                        label: 'Intake year',
                        value: dashboard.profile.intakeYear.isEmpty
                            ? 'Not set'
                            : dashboard.profile.intakeYear,
                        highlightColor: AppColors.accentPink,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'AI Guidance',
                  subtitle:
                      'Need help with your next step without leaving the main workflow?',
                  primaryAction: GradientButton(
                    label: 'Ask AI',
                    small: true,
                    icon: Icons.auto_awesome_rounded,
                    onTap: () => Navigator.pushNamed(context, '/ai-guidance'),
                  ),
                  child: _AiTipCard(
                    tip: 'Need help with your next step?',
                    nextStep:
                        'AI guidance is supportive, so always verify official university requirements.',
                  ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Notifications and Reminders',
                  subtitle:
                      'Recent updates and unread reminders stay visible without overwhelming the page.',
                  primaryAction: GradientButton(
                    label: 'View all notifications',
                    small: true,
                    icon: Icons.notifications_rounded,
                    onTap: () => Navigator.pushNamed(context, '/notifications'),
                  ),
                  child: dashboard.notifications.isEmpty
                      ? _SectionEmptyCard(
                          icon: Icons.notifications_none_rounded,
                          title: 'No reminders yet',
                          message:
                              'Once your deadlines, documents, and roadmap start changing, updates will appear here.',
                          primaryLabel: 'Open inbox',
                          onPrimaryTap: () =>
                              Navigator.pushNamed(context, '/notifications'),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusBadge(
                              label:
                                  '${dashboard.unreadNotificationsCount} unread',
                              color: dashboard.unreadNotificationsCount == 0
                                  ? AppColors.primary
                                  : AppColors.accent,
                            ),
                            const SizedBox(height: 12),
                            ...dashboard.notifications
                                .take(3)
                                .map(
                                  (notification) => _NotificationRow(
                                    notification: notification,
                                  ),
                                ),
                          ],
                        ),
                ),
                const SizedBox(height: 16),
                _HomeSectionCard(
                  title: 'Quick Actions',
                  subtitle:
                      'Open the pages students use most while goals, deadlines, and requirements change.',
                  primaryAction: StatusBadge(
                    label: dashboard.usingFirestoreData
                        ? 'Firestore live'
                        : 'Local preview',
                    color: dashboard.usingFirestoreData
                        ? AppColors.accent
                        : AppColors.primary,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final crossAxisCount = constraints.maxWidth > 900
                          ? 3
                          : constraints.maxWidth > 620
                          ? 2
                          : 1;
                      const spacing = 12.0;
                      final width =
                          (constraints.maxWidth -
                              spacing * (crossAxisCount - 1)) /
                          crossAxisCount;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: quickActions
                            .map(
                              (action) => SizedBox(
                                width: width,
                                child: _DashboardActionTile(
                                  label: action.label,
                                  subtitle: action.subtitle,
                                  icon: action.icon,
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    action.routeName,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: UniBottomNav(
        currentIndex: 0,
        onTap: (index) => _navigate(context, index),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  _OnboardingStage? _stage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stage ??= AppStateProvider.of(context).hasStarterData
        ? _OnboardingStage.form
        : _OnboardingStage.cover;
  }

  @override
  Widget build(BuildContext context) {
    switch (_stage) {
      case _OnboardingStage.cover:
        return _OnboardingBrandCoverPage(
          onFinished: () => setState(() => _stage = _OnboardingStage.intro),
        );
      case _OnboardingStage.intro:
        return _OnboardingIntroFlow(
          onFinished: () => setState(() => _stage = _OnboardingStage.form),
        );
      case _OnboardingStage.form:
        return const _StudentProfileFormScreen(isOnboarding: true);
      case null:
        return const SizedBox.shrink();
    }
  }
}

enum _OnboardingStage { cover, intro, form }

class RegistrationScreen extends StatelessWidget {
  const RegistrationScreen({super.key});

  void _continueWithGoogle(BuildContext context) {
    final state = AppStateProvider.of(context);
    state.completeRegistration(authProvider: AuthProviderType.google);
    _showSavedMessage(
      context,
      'Google registration prepared locally. Real Google auth can be connected later.',
    );
    Navigator.pushReplacementNamed(context, '/home');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            const ScreenHeader(
              title: 'Registration',
              subtitle:
                  'Connect Google after onboarding. The Google/local database backend is prepared in structure, but not fully integrated yet.',
            ),
            const SizedBox(height: 24),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'G',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Continue with Google',
                              style: AppText.title.copyWith(fontSize: 18),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Prepared account step stored locally for now.',
                              style: AppText.body,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      InfoPill(
                        label: 'Target country',
                        value: state.profile.targetCountry.isEmpty
                            ? 'Not set'
                            : state.profile.targetCountry,
                      ),
                      InfoPill(
                        label: 'Major',
                        value: state.profile.intendedMajor.isEmpty
                            ? 'Not set'
                            : state.profile.intendedMajor,
                        highlightColor: AppColors.accent,
                      ),
                      InfoPill(
                        label: 'Budget',
                        value: state.profile.totalBudget.isEmpty
                            ? 'Not set'
                            : state.profile.totalBudget,
                        highlightColor: AppColors.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  GradientButton(
                    label: 'Continue with Google',
                    icon: Icons.login_rounded,
                    onTap: () => _continueWithGoogle(context),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'This prepares the registration step and saves it locally. Real Google sign-in and a dedicated local database can be plugged in later without changing the screen flow.',
                    style: AppText.body,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  @override
  Widget build(BuildContext context) {
    return const _StudentProfileFormScreen(isOnboarding: false);
  }
}

class _StudentProfileFormScreen extends StatefulWidget {
  const _StudentProfileFormScreen({required this.isOnboarding});

  final bool isOnboarding;

  @override
  State<_StudentProfileFormScreen> createState() =>
      _StudentProfileFormScreenState();
}

class _StudentProfileFormScreenState extends State<_StudentProfileFormScreen> {
  bool _initialized = false;
  bool _isSaving = false;

  late final TextEditingController _fullNameController;
  late final TextEditingController _ageController;
  late final TextEditingController _cityController;
  late final TextEditingController _schoolController;
  late final TextEditingController _studyYearController;
  late final TextEditingController _targetCountriesController;
  late final TextEditingController _majorController;
  late final TextEditingController _intakeYearController;
  late final TextEditingController _preferredUniversitiesController;
  late final TextEditingController _gpaController;
  late final TextEditingController _curriculumController;
  late final TextEditingController _graduationYearController;
  late final TextEditingController _achievementsController;
  late final TextEditingController _testScoreController;
  late final TextEditingController _plannedDateController;
  late final TextEditingController _budgetController;
  late final TextEditingController _tuitionPreferenceController;

  static const List<String> _englishLevels = [
    'Beginner (A2)',
    'Intermediate (B1-B2)',
    'Upper intermediate (B2)',
    'Advanced (C1)',
    'Fluent (C2)',
  ];

  static const List<String> _examTypes = ['IELTS', 'TOEFL', 'Duolingo'];

  late DegreeLevel _degreeLevel;
  late String _englishLevel;
  late String _examType;
  late TestStatus _testStatus;
  late bool _scholarshipNeeded;
  late ApplicationStatus _applicationStatus;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }

    final state = AppStateProvider.of(context);
    final profile = state.profile;
    final targetCountries = profile.targetCountries.isNotEmpty
        ? profile.targetCountries.join(', ')
        : profile.targetCountry;

    _fullNameController = TextEditingController(text: profile.fullName);
    _ageController = TextEditingController(text: profile.age);
    _cityController = TextEditingController(text: profile.city);
    _schoolController = TextEditingController(text: profile.schoolOrUniversity);
    _studyYearController = TextEditingController(text: profile.studyYear);
    _targetCountriesController = TextEditingController(text: targetCountries);
    _majorController = TextEditingController(text: profile.intendedMajor);
    _intakeYearController = TextEditingController(text: profile.intakeYear);
    _preferredUniversitiesController = TextEditingController(
      text: profile.preferredUniversities.join(', '),
    );
    _gpaController = TextEditingController(text: profile.gpa);
    _curriculumController = TextEditingController(text: profile.curriculum);
    _graduationYearController = TextEditingController(
      text: profile.graduationYear,
    );
    _achievementsController = TextEditingController(text: profile.achievements);
    _testScoreController = TextEditingController(
      text: state.testProgress.score,
    );
    _plannedDateController = TextEditingController(
      text: state.testProgress.plannedDate,
    );
    _budgetController = TextEditingController(text: profile.totalBudget);
    _tuitionPreferenceController = TextEditingController(
      text: profile.tuitionRange,
    );

    _degreeLevel = profile.degreeLevel;
    _englishLevel = _englishLevels.contains(profile.englishLevel)
        ? profile.englishLevel
        : _englishLevels[1];
    _examType = _examTypes.contains(state.testProgress.examType)
        ? state.testProgress.examType
        : _examTypes.first;
    _testStatus = state.testProgress.status;
    _scholarshipNeeded = profile.scholarshipNeeded;
    _applicationStatus = profile.applicationStatus;
    _initialized = true;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _ageController.dispose();
    _cityController.dispose();
    _schoolController.dispose();
    _studyYearController.dispose();
    _targetCountriesController.dispose();
    _majorController.dispose();
    _intakeYearController.dispose();
    _preferredUniversitiesController.dispose();
    _gpaController.dispose();
    _curriculumController.dispose();
    _graduationYearController.dispose();
    _achievementsController.dispose();
    _testScoreController.dispose();
    _plannedDateController.dispose();
    _budgetController.dispose();
    _tuitionPreferenceController.dispose();
    super.dispose();
  }

  List<String> _splitValues(String raw) {
    return raw
        .split(RegExp(r'[\n,]'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }

    final state = AppStateProvider.of(context);
    final targetCountries = _splitValues(_targetCountriesController.text);
    final preferredUniversities = _splitValues(
      _preferredUniversitiesController.text,
    );

    setState(() => _isSaving = true);

    final updatedProfile = state.profile.copyWith(
      onboardingCompleted:
          widget.isOnboarding || state.profile.onboardingCompleted,
      fullName: _fullNameController.text.trim(),
      age: _ageController.text.trim(),
      city: _cityController.text.trim(),
      schoolOrUniversity: _schoolController.text.trim(),
      studyYear: _studyYearController.text.trim(),
      targetCountries: targetCountries,
      targetCountry: targetCountries.isEmpty ? '' : targetCountries.first,
      degreeLevel: _degreeLevel,
      intendedMajor: _majorController.text.trim(),
      intakeYear: _intakeYearController.text.trim(),
      preferredUniversities: preferredUniversities,
      gpa: _gpaController.text.trim(),
      curriculum: _curriculumController.text.trim(),
      graduationYear: _graduationYearController.text.trim(),
      achievements: _achievementsController.text.trim(),
      englishLevel: _englishLevel,
      totalBudget: _budgetController.text.trim(),
      scholarshipNeeded: _scholarshipNeeded,
      tuitionRange: _tuitionPreferenceController.text.trim(),
      applicationStatus: _applicationStatus,
    );

    final updatedTestProgress = state.testProgress.copyWith(
      examType: _examType,
      status: _testStatus,
      score: _testScoreController.text.trim(),
      plannedDate: _plannedDateController.text.trim(),
    );

    final saveMode = await state.saveStudentProfile(
      updatedProfile: updatedProfile,
      updatedTestProgress: updatedTestProgress,
      markOnboardingComplete: widget.isOnboarding,
    );

    if (!mounted) {
      return;
    }

    setState(() => _isSaving = false);

    _showSavedMessage(
      context,
      saveMode == ProfilePersistenceMode.firestore
          ? widget.isOnboarding
                ? 'Profile saved to Firestore'
                : 'Changes saved to Firestore'
          : 'Profile saved locally. Connect Firebase to sync Firestore.',
    );

    if (widget.isOnboarding) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return _FormScaffold(
      title: widget.isOnboarding
          ? 'Build Your AdmitPath Profile'
          : 'Edit Profile',
      subtitle: widget.isOnboarding
          ? 'Save your study-abroad profile once, then update it anytime as your plans change.'
          : 'Update your study-abroad profile, goals, tests, budget, and stage in one place.',
      onSave: _isSaving ? null : _save,
      saveLabel: _isSaving
          ? 'Saving...'
          : widget.isOnboarding
          ? 'Save Profile'
          : 'Save Changes',
      showBack: !widget.isOnboarding,
      onboardingBackground: widget.isOnboarding,
      child: [
        if (widget.isOnboarding) ...[
          const _OnboardingBrandHero(),
          const SizedBox(height: 20),
        ],
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.isOnboarding
                    ? 'This profile powers personalization across university matching, roadmap steps, document guidance, and deadlines.'
                    : 'Your profile is the core MVP record for recommendations, planning, and progress updates.',
                style: AppText.body.copyWith(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  InfoPill(
                    label: 'Collection',
                    value: 'user_profiles',
                    highlightColor: AppColors.primary,
                  ),
                  InfoPill(
                    label: 'Sync',
                    value: state.profile.remoteDocumentId.isEmpty
                        ? 'Ready for Firestore'
                        : 'Live document linked',
                    highlightColor: AppColors.accent,
                  ),
                  InfoPill(
                    label: 'Status',
                    value: state.hasCompletedOnboarding
                        ? 'Editable anytime'
                        : 'First setup',
                    highlightColor: AppColors.warning,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _ProfileSectionCard(
          title: '1. Personal Info',
          subtitle:
              'Basic identity and current study context for a more relevant application path.',
          child: [
            TextField(
              controller: _fullNameController,
              decoration: _inputDecoration('Full name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ageController,
              keyboardType: TextInputType.number,
              decoration: _inputDecoration('Age'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cityController,
              decoration: _inputDecoration('City'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _schoolController,
              decoration: _inputDecoration('Current school or university'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _studyYearController,
              decoration: _inputDecoration('Current grade / year'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileSectionCard(
          title: '2. Study Goals',
          subtitle:
              'These are the goals most likely to change, so this section stays editable later.',
          child: [
            TextField(
              controller: _targetCountriesController,
              maxLines: 2,
              decoration: _inputDecoration(
                'Target countries',
                hint: 'Canada, Germany, United Kingdom',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DegreeLevel>(
              initialValue: _degreeLevel,
              dropdownColor: AppColors.surface,
              decoration: _inputDecoration('Degree level'),
              items: DegreeLevel.values
                  .map(
                    (level) => DropdownMenuItem(
                      value: level,
                      child: Text(level.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _degreeLevel = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _majorController,
              decoration: _inputDecoration('Intended major'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _intakeYearController,
              decoration: _inputDecoration('Preferred intake year'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _preferredUniversitiesController,
              maxLines: 3,
              decoration: _inputDecoration(
                'Preferred universities (optional)',
                hint: 'University of Toronto, UCL, TU Munich',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileSectionCard(
          title: '3. Academic Background',
          subtitle:
              'Matching quality depends on grades, curriculum, graduation timing, and achievements.',
          child: [
            TextField(
              controller: _gpaController,
              decoration: _inputDecoration('GPA or average grade'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _curriculumController,
              decoration: _inputDecoration('Curriculum / school system'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _graduationYearController,
              decoration: _inputDecoration('Graduation year'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _achievementsController,
              maxLines: 4,
              decoration: _inputDecoration(
                'Extracurriculars or achievements',
                hint: 'Olympiads, clubs, volunteering, competitions, awards',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileSectionCard(
          title: '4. English / Test Status',
          subtitle:
              'Language readiness strongly affects university matching and admissions timing.',
          child: [
            DropdownButtonFormField<String>(
              initialValue: _englishLevel,
              dropdownColor: AppColors.surface,
              decoration: _inputDecoration('English level'),
              items: _englishLevels
                  .map(
                    (level) =>
                        DropdownMenuItem(value: level, child: Text(level)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _englishLevel = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _examType,
              dropdownColor: AppColors.surface,
              decoration: _inputDecoration('IELTS / TOEFL / Duolingo'),
              items: _examTypes
                  .map(
                    (exam) => DropdownMenuItem(value: exam, child: Text(exam)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _examType = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TestStatus>(
              initialValue: _testStatus,
              dropdownColor: AppColors.surface,
              decoration: _inputDecoration('Test status'),
              items: TestStatus.values
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(status.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _testStatus = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _testScoreController,
              decoration: _inputDecoration('Score if available'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _plannedDateController,
              decoration: _inputDecoration(
                'Test planned date if any',
                hint: 'September 2026',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileSectionCard(
          title: '5. Budget',
          subtitle:
              'Finance changes often, so this section should stay easy to revisit and update.',
          child: [
            TextField(
              controller: _budgetController,
              decoration: _inputDecoration('Approximate total budget'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<bool>(
              initialValue: _scholarshipNeeded,
              dropdownColor: AppColors.surface,
              decoration: _inputDecoration('Scholarship needed'),
              items: const [
                DropdownMenuItem(value: true, child: Text('Yes')),
                DropdownMenuItem(value: false, child: Text('No')),
              ],
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _scholarshipNeeded = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tuitionPreferenceController,
              decoration: _inputDecoration(
                'Tuition preference',
                hint: 'Affordable, mid-range, scholarship-focused...',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ProfileSectionCard(
          title: '6. Application Stage',
          subtitle:
              'The app can guide the next best action better when it knows your current stage.',
          child: [
            DropdownButtonFormField<ApplicationStatus>(
              initialValue: _applicationStatus,
              dropdownColor: AppColors.surface,
              decoration: _inputDecoration('Application stage'),
              items: ApplicationStatus.values
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(status.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() => _applicationStatus = value);
              },
            ),
          ],
        ),
        if (!widget.isOnboarding) ...[
          const SizedBox(height: 16),
          _ProfileSectionCard(
            title: 'Account',
            subtitle:
                'Your profile can keep syncing with the signed-in account when Firebase auth is connected.',
            child: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      state.profile.accountLabel,
                      style: AppText.body,
                    ),
                  ),
                  SecondaryAction(
                    label: state.profile.hasCompletedRegistration
                        ? 'Open sign in'
                        : 'Connect account',
                    icon: Icons.login_rounded,
                    onTap: () => Navigator.pushNamed(context, '/auth'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ProfileSectionCard extends StatelessWidget {
  const _ProfileSectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final List<Widget> child;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FormSectionTitle(title: title, subtitle: subtitle),
          const SizedBox(height: 14),
          ...child,
        ],
      ),
    );
  }
}

class _OnboardingBrandCoverPage extends StatefulWidget {
  const _OnboardingBrandCoverPage({required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<_OnboardingBrandCoverPage> createState() =>
      _OnboardingBrandCoverPageState();
}

class _OnboardingBrandCoverPageState extends State<_OnboardingBrandCoverPage> {
  Timer? _timer;
  bool _didFinish = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1400), _finish);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _finish() {
    if (_didFinish || !mounted) {
      return;
    }
    _didFinish = true;
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('onboarding-cover'),
      backgroundColor: const Color(0xFFF4B232),
      body: InkWell(
        onTap: _finish,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.center,
              child: Container(
                width: 24,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
            Center(
              child: Container(
                width: 232,
                height: 472,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF141414),
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 22,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB30410), Color(0xFF9E0815)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          margin: const EdgeInsets.only(top: 10),
                          width: 76,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AdmitPathLogo(size: 118),
                            const SizedBox(height: 22),
                            Text(
                              'AdmitPath',
                              style: AppText.headline.copyWith(
                                color: Colors.white,
                                fontSize: 30,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 34,
              child: Text(
                'Tap to continue',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(
                  color: const Color(0xFF7A4200),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingIntroFlow extends StatefulWidget {
  const _OnboardingIntroFlow({required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<_OnboardingIntroFlow> createState() => _OnboardingIntroFlowState();
}

class _OnboardingIntroFlowState extends State<_OnboardingIntroFlow> {
  late final PageController _pageController;
  int _currentIndex = 0;

  static const List<_OnboardingIntroPageData> _pages = [
    _OnboardingIntroPageData(
      title: 'Smart University Matching',
      subtitle:
          'Get personalized university suggestions based on your goals, budget, and academic background.',
      illustration: _OnboardingIntroIllustration.matching,
    ),
    _OnboardingIntroPageData(
      title: 'Documents Made Simple',
      subtitle:
          'Know what you need, what is missing, and what to do next without the usual confusion.',
      illustration: _OnboardingIntroIllustration.documents,
    ),
    _OnboardingIntroPageData(
      title: 'Your AI Admission Assistant',
      subtitle:
          'Plan, track, and manage your entire application journey in one organized app.',
      illustration: _OnboardingIntroIllustration.assistant,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_currentIndex == _pages.length - 1) {
      widget.onFinished();
      return;
    }
    await _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentIndex == _pages.length - 1;

    return Scaffold(
      backgroundColor: const Color(0xFFDCE6FF),
      body: Stack(
        children: [
          Positioned(
            top: 12,
            left: -40,
            child: AdmitPathLogoWatermark(size: 220, opacity: 0.08),
          ),
          Positioned(
            right: -34,
            bottom: 24,
            child: AdmitPathLogoWatermark(size: 180, opacity: 0.06),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 390),
                  child: Column(
                    children: [
                      const SizedBox(height: 6),
                      const AdmitPathLogo(size: 78),
                      const SizedBox(height: 14),
                      Text(
                        'AdmitPath',
                        style: AppText.headline.copyWith(
                          color: const Color(0xFF0E1322),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(34),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x22000000),
                                blurRadius: 32,
                                offset: Offset(0, 18),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: widget.onFinished,
                                    child: const Text('Skip'),
                                  ),
                                ],
                              ),
                              Expanded(
                                child: PageView.builder(
                                  controller: _pageController,
                                  itemCount: _pages.length,
                                  onPageChanged: (index) {
                                    setState(() => _currentIndex = index);
                                  },
                                  itemBuilder: (context, index) {
                                    final page = _pages[index];
                                    return LayoutBuilder(
                                      builder: (context, constraints) {
                                        return SingleChildScrollView(
                                          physics:
                                              const BouncingScrollPhysics(),
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                              minHeight: constraints.maxHeight,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                SizedBox(
                                                  height: 250,
                                                  child:
                                                      _OnboardingIllustration(
                                                        illustration:
                                                            page.illustration,
                                                      ),
                                                ),
                                                const SizedBox(height: 22),
                                                Text(
                                                  page.title,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 28,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xFF111827),
                                                    height: 1.15,
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  page.subtitle,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    color: Color(0xFF6B7280),
                                                    height: 1.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(
                                  _pages.length,
                                  (index) => AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    width: index == _currentIndex ? 22 : 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: index == _currentIndex
                                          ? const Color(0xFF2563EB)
                                          : const Color(0xFFD1D5DB),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _next,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2563EB),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: Text(
                                    isLast ? 'Get Started' : 'Next',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingIntroPageData {
  const _OnboardingIntroPageData({
    required this.title,
    required this.subtitle,
    required this.illustration,
  });

  final String title;
  final String subtitle;
  final _OnboardingIntroIllustration illustration;
}

enum _OnboardingIntroIllustration { matching, documents, assistant }

class _OnboardingIllustration extends StatelessWidget {
  const _OnboardingIllustration({required this.illustration});

  final _OnboardingIntroIllustration illustration;

  @override
  Widget build(BuildContext context) {
    switch (illustration) {
      case _OnboardingIntroIllustration.matching:
        return const _MatchingIllustration();
      case _OnboardingIntroIllustration.documents:
        return const _DocumentsIllustration();
      case _OnboardingIntroIllustration.assistant:
        return const _AssistantIllustration();
    }
  }
}

class _MatchingIllustration extends StatelessWidget {
  const _MatchingIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 210,
          height: 170,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        Positioned(
          left: 24,
          child: Container(
            width: 54,
            height: 74,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _line(const Color(0xFF60A5FA), 24),
                const SizedBox(height: 6),
                _line(const Color(0xFFA5B4FC), 16),
                const SizedBox(height: 6),
                _line(const Color(0xFF34D399), 20),
              ],
            ),
          ),
        ),
        Container(
          width: 94,
          height: 94,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFD1D5DB)),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.smart_toy_rounded,
                size: 42,
                color: Color(0xFF4B5563),
              ),
              Positioned(
                bottom: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF111827),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'ATS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Positioned(
          right: 30,
          child: Icon(
            Icons.favorite_rounded,
            size: 38,
            color: Color(0xFFF97316),
          ),
        ),
        Positioned(
          right: 66,
          child: Icon(
            Icons.compare_arrows_rounded,
            size: 24,
            color: Colors.black.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }

  Widget _line(Color color, double width) {
    return Container(
      width: width,
      height: 4,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _DocumentsIllustration extends StatelessWidget {
  const _DocumentsIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: 32,
          top: 18,
          child: Container(
            width: 84,
            height: 126,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        Container(
          width: 168,
          height: 198,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFBFDBFE), width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 16,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                height: 34,
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
              ),
              const SizedBox(height: 18),
              _docRow(48, const Color(0xFF60A5FA)),
              const SizedBox(height: 10),
              _docRow(84, const Color(0xFFCBD5E1)),
              const SizedBox(height: 10),
              _docRow(74, const Color(0xFF34D399)),
              const SizedBox(height: 18),
              Container(
                width: 92,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(999),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'PROFILE',
                  style: TextStyle(
                    color: Color(0xFF2563EB),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 20,
          child: Icon(
            Icons.person_rounded,
            size: 74,
            color: const Color(0xFF1F2937).withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }

  Widget _docRow(double width, Color color) {
    return Container(
      width: width,
      height: 6,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _AssistantIllustration extends StatelessWidget {
  const _AssistantIllustration();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          right: 24,
          top: 18,
          child: Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 122,
              height: 146,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF2563EB),
                    size: 30,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: 66,
                    height: 22,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF60A5FA)),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'DONE',
                      style: TextStyle(
                        color: Color(0xFF2563EB),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 54,
          bottom: 26,
          child: Container(
            width: 120,
            height: 16,
            decoration: BoxDecoration(
              color: const Color(0xFFD1FAE5),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        Positioned(
          left: 30,
          bottom: 36,
          child: Icon(
            Icons.person_rounded,
            size: 80,
            color: const Color(0xFF1D4ED8),
          ),
        ),
        Positioned(
          right: 76,
          bottom: 48,
          child: Container(
            width: 82,
            height: 62,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: const Icon(
              Icons.monitor_rounded,
              size: 34,
              color: Color(0xFF2563EB),
            ),
          ),
        ),
        const Positioned(
          right: 20,
          bottom: 22,
          child: Icon(
            Icons.local_florist_rounded,
            size: 34,
            color: Color(0xFF34D399),
          ),
        ),
      ],
    );
  }
}

class _OnboardingBrandHero extends StatelessWidget {
  const _OnboardingBrandHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
      decoration: BoxDecoration(
        color: const Color(0xFF0F315D),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFF6EA7F7).withValues(alpha: 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 30,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                const AdmitPathLogo(size: 180),
                const SizedBox(height: 14),
                Text(
                  'AdmitPath',
                  style: AppText.headline.copyWith(
                    fontSize: 32,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your study abroad journey starts with a clear, complete profile.',
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: const [
              _OnboardingHeroPill(
                label: 'Universities',
                value: 'Smart matching',
                color: AppColors.primary,
              ),
              _OnboardingHeroPill(
                label: 'Deadlines',
                value: 'Stay organized',
                color: AppColors.accent,
              ),
              _OnboardingHeroPill(
                label: 'Documents',
                value: 'One place',
                color: AppColors.warning,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnboardingHeroPill extends StatelessWidget {
  const _OnboardingHeroPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 122),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.label.copyWith(
              color: Colors.white.withValues(alpha: 0.68),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class EditGoalsScreen extends StatefulWidget {
  const EditGoalsScreen({super.key});

  @override
  State<EditGoalsScreen> createState() => _EditGoalsScreenState();
}

class _EditGoalsScreenState extends State<EditGoalsScreen> {
  bool _initialized = false;
  late final TextEditingController _targetCountryController;
  late final TextEditingController _majorController;
  late final TextEditingController _intakeYearController;
  late final TextEditingController _budgetController;
  late final TextEditingController _tuitionRangeController;
  late final TextEditingController _livingCostController;
  late DegreeLevel _degreeLevel;
  late bool _scholarshipNeeded;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    final profile = AppStateProvider.of(context).profile;
    _targetCountryController = TextEditingController(
      text: profile.targetCountry,
    );
    _majorController = TextEditingController(text: profile.intendedMajor);
    _intakeYearController = TextEditingController(text: profile.intakeYear);
    _budgetController = TextEditingController(text: profile.totalBudget);
    _tuitionRangeController = TextEditingController(text: profile.tuitionRange);
    _livingCostController = TextEditingController(
      text: profile.livingCostComfort,
    );
    _degreeLevel = profile.degreeLevel;
    _scholarshipNeeded = profile.scholarshipNeeded;
    _initialized = true;
  }

  @override
  void dispose() {
    _targetCountryController.dispose();
    _majorController.dispose();
    _intakeYearController.dispose();
    _budgetController.dispose();
    _tuitionRangeController.dispose();
    _livingCostController.dispose();
    super.dispose();
  }

  void _save() {
    final state = AppStateProvider.of(context);
    state.updateGoals(
      targetCountry: _targetCountryController.text.trim(),
      degreeLevel: _degreeLevel,
      intendedMajor: _majorController.text.trim(),
      intakeYear: _intakeYearController.text.trim(),
      totalBudget: _budgetController.text.trim(),
      scholarshipNeeded: _scholarshipNeeded,
      tuitionRange: _tuitionRangeController.text.trim(),
      livingCostComfort: _livingCostController.text.trim(),
    );
    _showSavedMessage(context, 'Goals updated');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    return _FormScaffold(
      title: 'Update Goals',
      subtitle: 'Country, major, degree, intake, and finance preferences',
      onSave: _save,
      child: [
        const _FormSectionTitle(
          title: 'Study Goals',
          subtitle:
              'These are the most important things students change over time.',
        ),
        TextField(
          controller: _targetCountryController,
          decoration: _inputDecoration('Target country'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<DegreeLevel>(
          initialValue: _degreeLevel,
          decoration: _inputDecoration('Degree level'),
          dropdownColor: AppColors.surface,
          items: DegreeLevel.values
              .map(
                (item) =>
                    DropdownMenuItem(value: item, child: Text(item.label)),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _degreeLevel = value);
            }
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _majorController,
          decoration: _inputDecoration('Intended major'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _intakeYearController,
          decoration: _inputDecoration('Preferred start year or intake'),
        ),
        const SizedBox(height: 24),
        const _FormSectionTitle(
          title: 'Budget and Finance',
          subtitle: 'Budget can change, so keep this editable and current.',
        ),
        TextField(
          controller: _budgetController,
          decoration: _inputDecoration('Total budget'),
        ),
        const SizedBox(height: 12),
        SwitchListTile.adaptive(
          value: _scholarshipNeeded,
          onChanged: (value) => setState(() => _scholarshipNeeded = value),
          activeThumbColor: AppColors.accent,
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Scholarship needed',
            style: TextStyle(color: AppColors.textPrimary),
          ),
          subtitle: const Text(
            'Turn this on if affordability is important.',
            style: AppText.body,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tuitionRangeController,
          decoration: _inputDecoration('Preferred tuition range'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _livingCostController,
          decoration: _inputDecoration('Living cost comfort level'),
        ),
        const SizedBox(height: 24),
        const _FormSectionTitle(
          title: 'Preferred Universities',
          subtitle:
              'Preferred universities are managed in your saved shortlist.',
        ),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${state.shortlistedUniversities.length} universities saved right now.',
                  style: AppText.body,
                ),
              ),
              SecondaryAction(
                label: 'Manage saved',
                onTap: () =>
                    Navigator.pushNamed(context, '/saved-universities'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ManageProgressScreen extends StatefulWidget {
  const ManageProgressScreen({super.key});

  @override
  State<ManageProgressScreen> createState() => _ManageProgressScreenState();
}

class _ManageProgressScreenState extends State<ManageProgressScreen> {
  bool _initialized = false;
  late final TextEditingController _scoreController;
  late final TextEditingController _plannedDateController;
  late String _englishLevel;
  late String _examType;
  late TestStatus _testStatus;
  late ApplicationStatus _applicationStatus;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    final state = AppStateProvider.of(context);
    _englishLevel = state.profile.englishLevel;
    _examType = state.testProgress.examType;
    _testStatus = state.testProgress.status;
    _applicationStatus = state.profile.applicationStatus;
    _scoreController = TextEditingController(text: state.testProgress.score);
    _plannedDateController = TextEditingController(
      text: state.testProgress.plannedDate,
    );
    _initialized = true;
  }

  @override
  void dispose() {
    _scoreController.dispose();
    _plannedDateController.dispose();
    super.dispose();
  }

  void _saveOverview() {
    final state = AppStateProvider.of(context);
    state.updateProgressOverview(
      englishLevel: _englishLevel,
      applicationStatus: _applicationStatus,
      examType: _examType,
      testStatus: _testStatus,
      testScore: _scoreController.text.trim(),
      plannedDate: _plannedDateController.text.trim(),
    );
    _showSavedMessage(context, 'Progress overview updated');
  }

  Future<void> _editDeadline({DeadlineItem? current}) async {
    final state = AppStateProvider.of(context);
    final titleController = TextEditingController(text: current?.title ?? '');
    final reminderController = TextEditingController(
      text: current?.reminderLabel ?? '',
    );
    var selectedDate =
        current?.date ?? DateTime.now().add(const Duration(days: 14));

    final result = await showDialog<DeadlineItem>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              title: Text(
                current == null ? 'Add Deadline' : 'Edit Deadline',
                style: AppText.title.copyWith(fontSize: 18),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: _inputDecoration('Title'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reminderController,
                      decoration: _inputDecoration(
                        'Reminder',
                        hint: '3 days before',
                      ),
                    ),
                    const SizedBox(height: 12),
                    SecondaryAction(
                      label: formatCompactDate(selectedDate),
                      icon: Icons.event_rounded,
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    if (titleController.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.pop(
                      dialogContext,
                      DeadlineItem(
                        id: current?.id ?? _newId(),
                        title: titleController.text.trim(),
                        date: selectedDate,
                        completed: current?.completed ?? false,
                        reminderLabel: reminderController.text.trim(),
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (result != null) {
      state.addOrUpdateDeadline(result);
      _showSavedMessage(context, 'Deadline saved');
    }
  }

  Future<void> _editApplication({ApplicationEntry? current}) async {
    final state = AppStateProvider.of(context);
    final universityController = TextEditingController(
      text: current?.universityName ?? '',
    );
    var selectedStage = current?.stage ?? ApplicationStage.notStarted;

    final result = await showDialog<ApplicationEntry>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              title: Text(
                current == null ? 'Add Application' : 'Edit Application',
                style: AppText.title.copyWith(fontSize: 18),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: universityController,
                    decoration: _inputDecoration('University name'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ApplicationStage>(
                    initialValue: selectedStage,
                    decoration: _inputDecoration('Stage'),
                    dropdownColor: AppColors.surface,
                    items: ApplicationStage.values
                        .map(
                          (item) => DropdownMenuItem(
                            value: item,
                            child: Text(item.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedStage = value);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    if (universityController.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.pop(
                      dialogContext,
                      ApplicationEntry(
                        id: current?.id ?? _newId(),
                        universityId: current?.universityId ?? '',
                        universityName: universityController.text.trim(),
                        stage: selectedStage,
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (result != null) {
      state.addOrUpdateApplication(result);
      _showSavedMessage(context, 'Application updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    const englishLevels = [
      '',
      'Beginner (A2)',
      'Intermediate (B1-B2)',
      'Advanced (C1)',
      'Fluent (C2)',
    ];
    const examTypes = ['IELTS', 'TOEFL', 'Duolingo', 'Cambridge', 'None'];

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            ScreenHeader(
              title: 'Manage Progress',
              subtitle:
                  'Language, tests, documents, deadlines, essays, and applications',
              onBack: () => Navigator.pop(context),
            ),
            const SizedBox(height: 20),
            const _FormSectionTitle(
              title: 'Language and Test Info',
              subtitle:
                  'This strongly affects which universities fit the user.',
            ),
            DropdownButtonFormField<String>(
              initialValue: englishLevels.contains(_englishLevel)
                  ? _englishLevel
                  : '',
              decoration: _inputDecoration('English level'),
              dropdownColor: AppColors.surface,
              items: englishLevels
                  .map(
                    (item) => DropdownMenuItem(
                      value: item,
                      child: Text(item.isEmpty ? 'Select English level' : item),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _englishLevel = value ?? ''),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: examTypes.contains(_examType) ? _examType : 'IELTS',
              decoration: _inputDecoration('Test type'),
              dropdownColor: AppColors.surface,
              items: examTypes
                  .map(
                    (item) => DropdownMenuItem(value: item, child: Text(item)),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _examType = value ?? 'IELTS'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TestStatus>(
              initialValue: _testStatus,
              decoration: _inputDecoration('Test status'),
              dropdownColor: AppColors.surface,
              items: TestStatus.values
                  .map(
                    (item) =>
                        DropdownMenuItem(value: item, child: Text(item.label)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _testStatus = value);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _scoreController,
              decoration: _inputDecoration('Test score'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _plannedDateController,
              decoration: _inputDecoration(
                'Test planned date',
                hint: 'September 2026',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ApplicationStatus>(
              initialValue: _applicationStatus,
              decoration: _inputDecoration('Overall application status'),
              dropdownColor: AppColors.surface,
              items: ApplicationStatus.values
                  .map(
                    (item) =>
                        DropdownMenuItem(value: item, child: Text(item.label)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _applicationStatus = value);
                }
              },
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: GradientButton(
                label: 'Save Language Info',
                small: true,
                onTap: _saveOverview,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(
                  child: _FormSectionTitle(
                    title: 'Documents',
                    subtitle: 'Multi-state document tracking.',
                  ),
                ),
                StatusBadge(
                  label:
                      '${state.approvedDocumentsCount}/${state.documents.length}',
                  color: AppColors.accent,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...state.documents.map(
              (document) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.name,
                        style: AppText.title.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(document.category, style: AppText.body),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<DocumentStatus>(
                        initialValue: document.status,
                        decoration: _inputDecoration('Status'),
                        dropdownColor: AppColors.surface,
                        items: DocumentStatus.values
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item.label),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            state.updateDocumentStatus(document.id, value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: _FormSectionTitle(
                    title: 'Deadlines',
                    subtitle:
                        'Add custom deadlines, mark complete, and edit reminders.',
                  ),
                ),
                SecondaryAction(
                  label: 'Add',
                  icon: Icons.add_rounded,
                  onTap: _editDeadline,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (state.deadlines.isEmpty)
              const Text('No deadlines yet.', style: AppText.body),
            ...state.deadlines.map(
              (deadline) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: deadline.completed,
                        onChanged: (_) =>
                            state.toggleDeadlineCompleted(deadline.id),
                        activeColor: AppColors.accent,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              deadline.title,
                              style: AppText.title.copyWith(fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatCompactDate(deadline.date),
                              style: AppText.body,
                            ),
                            if (deadline.reminderLabel.isNotEmpty)
                              Text(
                                'Reminder: ${deadline.reminderLabel}',
                                style: AppText.body.copyWith(fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          IconButton(
                            onPressed: () => _editDeadline(current: deadline),
                            icon: const Icon(
                              Icons.edit_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          IconButton(
                            onPressed: () => state.removeDeadline(deadline.id),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: _FormSectionTitle(
                    title: 'Essays and Drafts',
                    subtitle: 'Save drafts and update them over time.',
                  ),
                ),
                SecondaryAction(
                  label: 'Add Draft',
                  icon: Icons.note_add_rounded,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const EssayDraftEditorScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...state.essayDrafts.map(
              (draft) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EssayDraftEditorScreen(draft: draft),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              draft.title,
                              style: AppText.title.copyWith(fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Last edited ${formatCompactDate(draft.lastEdited)}',
                              style: AppText.body.copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => state.removeEssayDraft(draft.id),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: _FormSectionTitle(
                    title: 'Applications',
                    subtitle: 'Track per-university progress.',
                  ),
                ),
                SecondaryAction(
                  label: 'Add',
                  icon: Icons.add_rounded,
                  onTap: _editApplication,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...state.applications.map(
              (application) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              application.universityName,
                              style: AppText.title.copyWith(fontSize: 16),
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                state.removeApplication(application.id),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<ApplicationStage>(
                        initialValue: application.stage,
                        decoration: _inputDecoration('Stage'),
                        dropdownColor: AppColors.surface,
                        items: ApplicationStage.values
                            .map(
                              (item) => DropdownMenuItem(
                                value: item,
                                child: Text(item.label),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            state.updateApplicationStage(application.id, value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EssayDraftEditorScreen extends StatefulWidget {
  const EssayDraftEditorScreen({super.key, this.draft});

  final EssayDraft? draft;

  @override
  State<EssayDraftEditorScreen> createState() => _EssayDraftEditorScreenState();
}

class _EssayDraftEditorScreenState extends State<EssayDraftEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.draft?.title ?? '');
    _contentController = TextEditingController(
      text: widget.draft?.content ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _save() {
    final state = AppStateProvider.of(context);
    state.addOrUpdateEssayDraft(
      EssayDraft(
        id: widget.draft?.id ?? _newId(),
        title: _titleController.text.trim().isEmpty
            ? 'Untitled draft'
            : _titleController.text.trim(),
        lastEdited: DateTime.now(),
        content: _contentController.text.trim(),
      ),
    );
    _showSavedMessage(context, 'Draft saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return _FormScaffold(
      title: widget.draft == null ? 'New Draft' : 'Edit Draft',
      subtitle: 'Save and revise essays over time',
      onSave: _save,
      child: [
        TextField(
          controller: _titleController,
          decoration: _inputDecoration('Draft title'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _contentController,
          maxLines: 14,
          decoration: _inputDecoration(
            'Draft content',
            hint: 'Write your essay or personal statement draft here...',
          ),
        ),
      ],
    );
  }
}

class SavedUniversitiesScreen extends StatefulWidget {
  const SavedUniversitiesScreen({super.key});

  @override
  State<SavedUniversitiesScreen> createState() =>
      _SavedUniversitiesScreenState();
}

class _SavedUniversitiesScreenState extends State<SavedUniversitiesScreen> {
  static const UniversityMatchRepository _matchRepository =
      UniversityMatchRepository();
  final TextEditingController _searchController = TextEditingController();

  Stream<UniversityMatchSnapshot>? _matchStream;
  String _matchStreamKey = '';
  String _searchQuery = '';
  String _countryFilter = '';
  String _matchTypeFilter = '';
  _SavedUniversitySortOption _sortBy = _SavedUniversitySortOption.priority;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = _buildUniversityMatchStreamKey(state);
    if (_matchStream == null || _matchStreamKey != nextKey) {
      _matchStreamKey = nextKey;
      _matchStream = _matchRepository.watchMatchSnapshot(state);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _syncRemoteShortlist(AppState state, UniversityMatchSnapshot snapshot) {
    if (!snapshot.usingFirestoreData) {
      return;
    }
    final remoteIds = snapshot.savedUniversities
        .map((item) => item.sourceUniversityId)
        .where((item) => item.isNotEmpty)
        .toList();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      state.syncShortlistedUniversityIds(remoteIds);
    });
  }

  Future<void> _deleteSavedUniversity(
    AppState state,
    UniversityMatchSnapshot snapshot,
    SavedUniversityRecord record,
  ) async {
    final success = await _removeSavedUniversity(
      repository: _matchRepository,
      state: state,
      snapshot: snapshot,
      record: record,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      success ? 'University removed' : 'Removed from local shortlist',
    );
  }

  Future<void> _updatePriority(
    AppState state,
    UniversityMatchSnapshot snapshot,
    SavedUniversityRecord record,
    int priority,
  ) async {
    final syncedToFirestore = await _updateSavedUniversityPriority(
      repository: _matchRepository,
      state: state,
      snapshot: snapshot,
      record: record,
      priority: priority,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      syncedToFirestore ? 'Priority updated' : 'Priority updated locally',
    );
  }

  Future<void> _saveNotes(
    UniversityMatchSnapshot snapshot,
    SavedUniversityRecord record,
    String notes,
  ) async {
    final syncedToFirestore = await _saveSavedUniversityNotes(
      repository: _matchRepository,
      snapshot: snapshot,
      record: record,
      notes: notes,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      syncedToFirestore
          ? 'Notes saved'
          : 'Firebase is not connected yet, so notes are not synced',
    );
  }

  void _clearFilters() {
    setState(() {
      _searchQuery = '';
      _countryFilter = '';
      _matchTypeFilter = '';
      _sortBy = _SavedUniversitySortOption.priority;
      _searchController.clear();
    });
  }

  void _openRoadmap(AppState state, SavedUniversityRecord record) {
    final university = state.universityById(record.sourceUniversityId);
    if (university == null) {
      _showSavedMessage(
        context,
        'Roadmap is available for universities in the current sample database',
      );
      return;
    }
    state.selectUniversity(university.id);
    Navigator.pushNamed(context, '/roadmap');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<UniversityMatchSnapshot>(
          stream: _matchStream,
          initialData: UniversityMatchSnapshot.fromLocal(state),
          builder: (context, snapshot) {
            final matchSnapshot = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : UniversityMatchSnapshot.fromLocal(state);
            _syncRemoteShortlist(state, matchSnapshot);
            final allSavedUniversities = matchSnapshot.savedUniversities;
            final filteredUniversities = _filterAndSortSavedUniversities(
              savedUniversities: allSavedUniversities,
              searchQuery: _searchQuery,
              countryFilter: _countryFilter,
              matchTypeFilter: _matchTypeFilter,
              sortBy: _sortBy,
            );
            final countryOptions = _savedUniversityCountryOptions(
              allSavedUniversities,
            );
            final hasActiveFilters =
                _searchQuery.trim().isNotEmpty ||
                _countryFilter.isNotEmpty ||
                _matchTypeFilter.isNotEmpty ||
                _sortBy != _SavedUniversitySortOption.priority;

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                ScreenHeader(
                  title: 'My Universities',
                  subtitle:
                      'Keep your saved universities organized with notes, priorities, filters, and roadmap links.',
                  trailing: StatusBadge(
                    label: '${allSavedUniversities.length} saved',
                    color: AppColors.primary,
                  ),
                  onBack: () => Navigator.pop(context),
                ),
                const SizedBox(height: 20),
                if (!matchSnapshot.usingFirestoreData)
                  const _MatchSyncBanner(
                    title: 'Local shortlist mode',
                    message:
                        'Your saved universities are still visible, but notes sync will turn on after Firebase is connected.',
                  ),
                if (!matchSnapshot.usingFirestoreData)
                  const SizedBox(height: 12),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Organize your list',
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Search your saved options, filter by country or match type, and sort by the information you care about most.',
                        style: AppText.body,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() => _searchQuery = value);
                        },
                        decoration: _inputDecoration(
                          'Search saved universities',
                          hint:
                              'Search by university, country, program, or notes',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 220,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'saved-country-filter-${_countryFilter.isEmpty ? 'all' : _countryFilter}',
                              ),
                              initialValue: _countryFilter,
                              isExpanded: true,
                              decoration: _inputDecoration('Filter by country'),
                              dropdownColor: AppColors.surface,
                              items: [
                                const DropdownMenuItem<String>(
                                  value: '',
                                  child: Text('All countries'),
                                ),
                                ...countryOptions.map(
                                  (country) => DropdownMenuItem<String>(
                                    value: country,
                                    child: Text(country),
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() => _countryFilter = value ?? '');
                              },
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'saved-match-filter-${_matchTypeFilter.isEmpty ? 'all' : _matchTypeFilter}',
                              ),
                              initialValue: _matchTypeFilter,
                              isExpanded: true,
                              decoration: _inputDecoration(
                                'Filter by match type',
                              ),
                              dropdownColor: AppColors.surface,
                              items: const [
                                DropdownMenuItem<String>(
                                  value: '',
                                  child: Text('All match types'),
                                ),
                                DropdownMenuItem<String>(
                                  value: 'safe',
                                  child: Text('Safe'),
                                ),
                                DropdownMenuItem<String>(
                                  value: 'match',
                                  child: Text('Match'),
                                ),
                                DropdownMenuItem<String>(
                                  value: 'ambitious',
                                  child: Text('Ambitious'),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() => _matchTypeFilter = value ?? '');
                              },
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child:
                                DropdownButtonFormField<
                                  _SavedUniversitySortOption
                                >(
                                  key: ValueKey('saved-sort-${_sortBy.name}'),
                                  initialValue: _sortBy,
                                  isExpanded: true,
                                  decoration: _inputDecoration('Sort by'),
                                  dropdownColor: AppColors.surface,
                                  items: _SavedUniversitySortOption.values
                                      .map(
                                        (option) =>
                                            DropdownMenuItem<
                                              _SavedUniversitySortOption
                                            >(
                                              value: option,
                                              child: Text(option.label),
                                            ),
                                      )
                                      .toList(),
                                  onChanged: (value) {
                                    if (value == null) {
                                      return;
                                    }
                                    setState(() => _sortBy = value);
                                  },
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Showing ${filteredUniversities.length} of ${allSavedUniversities.length} saved universities',
                              style: AppText.body.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (hasActiveFilters)
                            SecondaryAction(
                              label: 'Clear filters',
                              icon: Icons.refresh_rounded,
                              onTap: _clearFilters,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (allSavedUniversities.isEmpty)
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No saved universities yet',
                          style: AppText.title,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Save universities from University Match to start comparing your shortlist and planning the next steps.',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 14),
                        GradientButton(
                          label: 'Find Universities',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/match'),
                        ),
                      ],
                    ),
                  )
                else if (filteredUniversities.isEmpty)
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No universities match these filters',
                          style: AppText.title,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Try a different search, country, or match-type filter to bring your saved universities back into view.',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 14),
                        SecondaryAction(
                          label: 'Clear filters',
                          icon: Icons.refresh_rounded,
                          onTap: _clearFilters,
                        ),
                      ],
                    ),
                  )
                else
                  ...filteredUniversities.map(
                    (record) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _SavedUniversityEditorCard(
                        record: record,
                        sourceUniversity: state.universityById(
                          record.sourceUniversityId,
                        ),
                        totalCount: allSavedUniversities.length,
                        isTarget:
                            state.selectedUniversityId ==
                            record.sourceUniversityId,
                        notesEnabled: matchSnapshot.usingFirestoreData,
                        onSelectTarget: () {
                          if (record.sourceUniversityId.isEmpty) {
                            return;
                          }
                          state.selectUniversity(record.sourceUniversityId);
                          _showSavedMessage(
                            context,
                            'Target university updated',
                          );
                        },
                        onDelete: () => _deleteSavedUniversity(
                          state,
                          matchSnapshot,
                          record,
                        ),
                        onPriorityChanged: (priority) => _updatePriority(
                          state,
                          matchSnapshot,
                          record,
                          priority,
                        ),
                        onSaveNotes: (notes) =>
                            _saveNotes(matchSnapshot, record, notes),
                        canOpenRoadmap:
                            state.universityById(record.sourceUniversityId) !=
                            null,
                        onOpenRoadmap: () => _openRoadmap(state, record),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  static const UniversityMatchRepository _matchRepository =
      UniversityMatchRepository();

  final TextEditingController _majorController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();
  final TextEditingController _englishController = TextEditingController();

  Stream<UniversityMatchSnapshot>? _matchStream;
  String _matchStreamKey = '';
  String _filterSeedKey = '';
  String _countryFilter = '';
  DegreeLevel? _degreeFilter;
  bool _filtersDirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = _buildUniversityMatchStreamKey(state);
    if (_matchStream == null || _matchStreamKey != nextKey) {
      _matchStreamKey = nextKey;
      _matchStream = _matchRepository.watchMatchSnapshot(state);
    }
  }

  @override
  void dispose() {
    _majorController.dispose();
    _budgetController.dispose();
    _englishController.dispose();
    super.dispose();
  }

  void _navigate(BuildContext context, int index) {
    const routes = ['/home', '/match', '/roadmap', '/tracker'];
    if (index != 1) {
      Navigator.pushReplacementNamed(context, routes[index]);
    }
  }

  void _syncRemoteShortlist(AppState state, UniversityMatchSnapshot snapshot) {
    if (!snapshot.usingFirestoreData) {
      return;
    }
    final remoteIds = snapshot.savedUniversities
        .map((item) => item.sourceUniversityId)
        .where((item) => item.isNotEmpty)
        .toList();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      state.syncShortlistedUniversityIds(remoteIds);
    });
  }

  void _seedFiltersIfNeeded(UniversityMatchSnapshot snapshot) {
    final profile = snapshot.profile;
    final targetCountry = profile.targetCountry.isNotEmpty
        ? profile.targetCountry
        : (profile.targetCountries.firstOrNull ?? '');
    final englishSeed = snapshot.testProgress.score.trim().isNotEmpty
        ? snapshot.testProgress.score.trim()
        : profile.englishLevel.trim();
    final nextSeedKey = [
      targetCountry,
      profile.degreeLevel.name,
      profile.intendedMajor.trim(),
      profile.totalBudget.trim(),
      englishSeed,
    ].join('|');

    if (_filtersDirty || _filterSeedKey == nextSeedKey) {
      return;
    }

    _filterSeedKey = nextSeedKey;
    _countryFilter = targetCountry;
    _degreeFilter = profile.degreeLevel;
    _majorController.text = profile.intendedMajor.trim();
    _budgetController.text = profile.totalBudget.trim();
    _englishController.text = englishSeed;
  }

  void _markFiltersDirty() {
    if (_filtersDirty) {
      return;
    }
    setState(() => _filtersDirty = true);
  }

  void _resetToProfileFilters(UniversityMatchSnapshot snapshot) {
    setState(() {
      _filtersDirty = false;
      _filterSeedKey = '';
      _seedFiltersIfNeeded(snapshot);
    });
  }

  Future<void> _saveSuggestion(
    AppState state,
    UniversityMatchSnapshot snapshot,
    _MatchSuggestion suggestion,
  ) async {
    final saved = await _saveUniversitySuggestion(
      repository: _matchRepository,
      state: state,
      snapshot: snapshot,
      suggestion: suggestion,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      saved ? 'University saved' : 'Saved locally until Firebase is connected',
    );
  }

  Future<void> _deleteSavedUniversity(
    AppState state,
    UniversityMatchSnapshot snapshot,
    SavedUniversityRecord record,
  ) async {
    final success = await _removeSavedUniversity(
      repository: _matchRepository,
      state: state,
      snapshot: snapshot,
      record: record,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      success ? 'University removed' : 'Removed from local shortlist',
    );
  }

  Future<void> _updatePriority(
    AppState state,
    UniversityMatchSnapshot snapshot,
    SavedUniversityRecord record,
    int priority,
  ) async {
    final syncedToFirestore = await _updateSavedUniversityPriority(
      repository: _matchRepository,
      state: state,
      snapshot: snapshot,
      record: record,
      priority: priority,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      syncedToFirestore ? 'Priority updated' : 'Priority updated locally',
    );
  }

  Future<void> _saveNotes(
    UniversityMatchSnapshot snapshot,
    SavedUniversityRecord record,
    String notes,
  ) async {
    final syncedToFirestore = await _saveSavedUniversityNotes(
      repository: _matchRepository,
      snapshot: snapshot,
      record: record,
      notes: notes,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      syncedToFirestore
          ? 'Notes saved'
          : 'Firebase is not connected yet, so notes are not synced',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<UniversityMatchSnapshot>(
          stream: _matchStream,
          initialData: UniversityMatchSnapshot.fromLocal(state),
          builder: (context, snapshot) {
            final matchSnapshot = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : UniversityMatchSnapshot.fromLocal(state);
            _syncRemoteShortlist(state, matchSnapshot);
            _seedFiltersIfNeeded(matchSnapshot);

            final suggestions = _buildMatchSuggestions(
              universities: state.universities,
              savedUniversities: matchSnapshot.savedUniversities,
              countryFilter: _countryFilter,
              degreeFilter: _degreeFilter,
              majorFilter: _majorController.text,
              budgetFilter: _budgetController.text,
              englishFilter: _englishController.text,
            );
            final countryOptions = _buildMatchCountryOptions(
              state,
              matchSnapshot.profile,
            );
            final savedCount = matchSnapshot.savedUniversities.length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                ScreenHeader(
                  title: 'University Match',
                  subtitle:
                      'Use your AdmitPath profile to discover realistic universities and save the ones you want to apply to.',
                  trailing: SecondaryAction(
                    label: 'Saved ($savedCount)',
                    icon: Icons.bookmark_rounded,
                    onTap: () =>
                        Navigator.pushNamed(context, '/saved-universities'),
                  ),
                ),
                const SizedBox(height: 20),
                if (!matchSnapshot.usingFirestoreData)
                  const _MatchSyncBanner(
                    title: 'Using local profile data',
                    message:
                        'Profile filters and shortlist still work. Firestore sync will activate automatically after Firebase is configured.',
                  ),
                if (!matchSnapshot.usingFirestoreData)
                  const SizedBox(height: 12),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile signals',
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'These filters are seeded from your onboarding profile and can be changed any time.',
                        style: AppText.body,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          InfoPill(
                            label: 'Country',
                            value: matchSnapshot.profile.targetCountriesLabel,
                          ),
                          InfoPill(
                            label: 'Degree',
                            value: matchSnapshot.profile.degreeLevel.label,
                            highlightColor: AppColors.accent,
                          ),
                          InfoPill(
                            label: 'English',
                            value: _preferredEnglishValue(
                              matchSnapshot.profile,
                              matchSnapshot.testProgress,
                            ),
                            highlightColor: AppColors.warning,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Refine your match',
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 220,
                            child: DropdownButtonFormField<String>(
                              initialValue: _countryFilter.isEmpty
                                  ? null
                                  : _countryFilter,
                              isExpanded: true,
                              decoration: _inputDecoration(
                                'Country preference',
                              ),
                              dropdownColor: AppColors.surface,
                              items: countryOptions
                                  .map(
                                    (country) => DropdownMenuItem<String>(
                                      value: country,
                                      child: Text(country),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                setState(() {
                                  _filtersDirty = true;
                                  _countryFilter = value ?? '';
                                });
                              },
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: DropdownButtonFormField<DegreeLevel>(
                              initialValue: _degreeFilter,
                              isExpanded: true,
                              decoration: _inputDecoration('Degree level'),
                              dropdownColor: AppColors.surface,
                              items: DegreeLevel.values
                                  .map(
                                    (level) => DropdownMenuItem<DegreeLevel>(
                                      value: level,
                                      child: Text(level.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) {
                                  return;
                                }
                                setState(() {
                                  _filtersDirty = true;
                                  _degreeFilter = value;
                                });
                              },
                            ),
                          ),
                          SizedBox(
                            width: 260,
                            child: TextField(
                              controller: _majorController,
                              decoration: _inputDecoration(
                                'Intended major',
                                hint: 'Computer Science, Engineering...',
                              ),
                              onChanged: (_) => _markFiltersDirty(),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: TextField(
                              controller: _budgetController,
                              decoration: _inputDecoration(
                                'Budget range',
                                hint: '\$20k-\$35k',
                              ),
                              onChanged: (_) => _markFiltersDirty(),
                            ),
                          ),
                          SizedBox(
                            width: 220,
                            child: TextField(
                              controller: _englishController,
                              decoration: _inputDecoration(
                                'English score or level',
                                hint: 'IELTS 6.5 or Advanced (C1)',
                              ),
                              onChanged: (_) => _markFiltersDirty(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SecondaryAction(
                            label: 'Use profile data',
                            icon: Icons.refresh_rounded,
                            onTap: () => _resetToProfileFilters(matchSnapshot),
                          ),
                          SecondaryAction(
                            label: 'Edit profile',
                            icon: Icons.edit_rounded,
                            onTap: () =>
                                Navigator.pushNamed(context, '/edit-profile'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Suggested universities',
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                    ),
                    Text(
                      '${suggestions.length} results',
                      style: AppText.body.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    StatusBadge(label: 'Safe', color: AppColors.success),
                    StatusBadge(label: 'Match', color: AppColors.primary),
                    StatusBadge(label: 'Ambitious', color: AppColors.warning),
                  ],
                ),
                const SizedBox(height: 14),
                if (suggestions.isEmpty)
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No universities match these filters',
                          style: AppText.title,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Try a broader country or major filter. The current sample dataset is small, but the page is structured to connect to a larger database later.',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 14),
                        SecondaryAction(
                          label: 'Reset filters',
                          icon: Icons.refresh_rounded,
                          onTap: () => _resetToProfileFilters(matchSnapshot),
                        ),
                      ],
                    ),
                  ),
                ...suggestions.map(
                  (suggestion) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _UniversityMatchCard(
                      suggestion: suggestion,
                      isTarget:
                          state.selectedUniversityId ==
                          suggestion.university.id,
                      onSave: () =>
                          _saveSuggestion(state, matchSnapshot, suggestion),
                      onRemove: () {
                        final record = matchSnapshot.savedUniversities
                            .firstWhere(
                              (item) =>
                                  item.sourceUniversityId ==
                                  suggestion.university.id,
                            );
                        _deleteSavedUniversity(state, matchSnapshot, record);
                      },
                      onViewRoadmap: () {
                        state.selectUniversity(suggestion.university.id);
                        Navigator.pushReplacementNamed(context, '/roadmap');
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _SavedUniversitiesSection(
                  savedUniversities: matchSnapshot.savedUniversities,
                  state: state,
                  usingFirestoreData: matchSnapshot.usingFirestoreData,
                  onDelete: (record) =>
                      _deleteSavedUniversity(state, matchSnapshot, record),
                  onPriorityChanged: (record, priority) =>
                      _updatePriority(state, matchSnapshot, record, priority),
                  onSaveNotes: (record, notes) =>
                      _saveNotes(matchSnapshot, record, notes),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: UniBottomNav(
        currentIndex: 1,
        onTap: (index) => _navigate(context, index),
      ),
    );
  }
}

class _MatchSyncBanner extends StatelessWidget {
  const _MatchSyncBanner({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.cloud_off_rounded,
              color: AppColors.warning,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.title.copyWith(fontSize: 16)),
                const SizedBox(height: 4),
                Text(message, style: AppText.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UniversityMatchCard extends StatelessWidget {
  const _UniversityMatchCard({
    required this.suggestion,
    required this.isTarget,
    required this.onSave,
    required this.onRemove,
    required this.onViewRoadmap,
  });

  final _MatchSuggestion suggestion;
  final bool isTarget;
  final VoidCallback onSave;
  final VoidCallback onRemove;
  final VoidCallback onViewRoadmap;

  @override
  Widget build(BuildContext context) {
    final university = suggestion.university;

    return GlassCard(
      borderColor: isTarget ? AppColors.primary.withValues(alpha: 0.32) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(university.flag, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      university.name,
                      style: AppText.title.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${university.country} • ${university.city} • ${university.ranking}',
                      style: AppText.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(
                    label: _displayMatchType(suggestion.matchType),
                    color: _matchTypeColor(suggestion.matchType),
                  ),
                  if (suggestion.isSaved) ...[
                    const SizedBox(height: 8),
                    const StatusBadge(label: 'Saved', color: AppColors.accent),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            suggestion.explanation,
            style: AppText.body.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _UniversityCriteriaChip(
                label: 'Program',
                value: suggestion.program,
              ),
              _UniversityCriteriaChip(
                label: 'Affordability',
                value: suggestion.affordabilityLabel,
                color: _affordabilityColor(suggestion.affordabilityLabel),
              ),
              _UniversityCriteriaChip(
                label: 'Tuition',
                value: university.tuition,
              ),
              _UniversityCriteriaChip(
                label: 'Deadline',
                value: university.deadline,
                color: AppColors.warning,
              ),
              _UniversityCriteriaChip(
                label: 'Language',
                value: university.languageRequirement,
                color: AppColors.accentOrange,
              ),
              _UniversityCriteriaChip(
                label: 'Acceptance',
                value: university.acceptanceRate,
                color: AppColors.accent,
              ),
              _UniversityCriteriaChip(
                label: 'Intake',
                value: university.intake,
                color: AppColors.success,
              ),
              _UniversityCriteriaChip(
                label: 'Fee',
                value: university.applicationFee,
                color: AppColors.accentPink,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: university.programs
                .map(
                  (program) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      program,
                      style: const TextStyle(
                        color: AppColors.primaryLight,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (suggestion.isSaved)
                SecondaryAction(
                  label: 'Remove saved',
                  icon: Icons.bookmark_remove_rounded,
                  onTap: onRemove,
                )
              else
                SecondaryAction(
                  label: 'Save university',
                  icon: Icons.bookmark_add_rounded,
                  onTap: onSave,
                ),
              GradientButton(
                label: isTarget ? 'View roadmap' : 'Select & View Roadmap',
                small: true,
                onTap: onViewRoadmap,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SavedUniversitiesSection extends StatelessWidget {
  const _SavedUniversitiesSection({
    required this.savedUniversities,
    required this.state,
    required this.usingFirestoreData,
    required this.onDelete,
    required this.onPriorityChanged,
    required this.onSaveNotes,
  });

  final List<SavedUniversityRecord> savedUniversities;
  final AppState state;
  final bool usingFirestoreData;
  final ValueChanged<SavedUniversityRecord> onDelete;
  final void Function(SavedUniversityRecord record, int priority)
  onPriorityChanged;
  final void Function(SavedUniversityRecord record, String notes) onSaveNotes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Saved Universities',
                style: AppText.title.copyWith(fontSize: 18),
              ),
            ),
            Text(
              '${savedUniversities.length} saved',
              style: AppText.body.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (savedUniversities.isEmpty)
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('No saved universities yet', style: AppText.title),
                const SizedBox(height: 8),
                const Text(
                  'Save universities from the suggestions above to build your shortlist and compare priorities.',
                  style: AppText.body,
                ),
                const SizedBox(height: 14),
                SecondaryAction(
                  label: 'Explore matches',
                  icon: Icons.school_rounded,
                  onTap: () =>
                      Navigator.pushReplacementNamed(context, '/match'),
                ),
              ],
            ),
          )
        else ...[
          if (!usingFirestoreData)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Priority changes still work locally. Notes sync will be available after Firebase is configured.',
                style: AppText.body.copyWith(color: AppColors.warning),
              ),
            ),
          ...savedUniversities.map(
            (record) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _SavedUniversityEditorCard(
                record: record,
                sourceUniversity: state.universityById(
                  record.sourceUniversityId,
                ),
                totalCount: savedUniversities.length,
                isTarget:
                    state.selectedUniversityId == record.sourceUniversityId,
                notesEnabled: usingFirestoreData,
                onSelectTarget: () {
                  if (record.sourceUniversityId.isEmpty) {
                    return;
                  }
                  state.selectUniversity(record.sourceUniversityId);
                  _showSavedMessage(context, 'Target university updated');
                },
                onDelete: () => onDelete(record),
                onPriorityChanged: (priority) =>
                    onPriorityChanged(record, priority),
                onSaveNotes: (notes) => onSaveNotes(record, notes),
                canOpenRoadmap:
                    state.universityById(record.sourceUniversityId) != null,
                onOpenRoadmap: () {
                  final university = state.universityById(
                    record.sourceUniversityId,
                  );
                  if (university == null) {
                    return;
                  }
                  state.selectUniversity(university.id);
                  Navigator.pushNamed(context, '/roadmap');
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SavedUniversityEditorCard extends StatefulWidget {
  const _SavedUniversityEditorCard({
    required this.record,
    required this.totalCount,
    required this.isTarget,
    required this.notesEnabled,
    required this.onSelectTarget,
    required this.onDelete,
    required this.onPriorityChanged,
    required this.onSaveNotes,
    required this.canOpenRoadmap,
    required this.onOpenRoadmap,
    this.sourceUniversity,
  });

  final SavedUniversityRecord record;
  final University? sourceUniversity;
  final int totalCount;
  final bool isTarget;
  final bool notesEnabled;
  final VoidCallback onSelectTarget;
  final VoidCallback onDelete;
  final ValueChanged<int> onPriorityChanged;
  final ValueChanged<String> onSaveNotes;
  final bool canOpenRoadmap;
  final VoidCallback onOpenRoadmap;

  @override
  State<_SavedUniversityEditorCard> createState() =>
      _SavedUniversityEditorCardState();
}

class _SavedUniversityEditorCardState
    extends State<_SavedUniversityEditorCard> {
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.record.notes);
  }

  @override
  void didUpdateWidget(covariant _SavedUniversityEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record.notes != widget.record.notes &&
        widget.record.notes != _notesController.text) {
      _notesController.text = widget.record.notes;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final university = widget.sourceUniversity;
    final priorityOptions = List.generate(
      widget.totalCount < widget.record.priority
          ? widget.record.priority
          : widget.totalCount,
      (index) => index + 1,
    );

    return GlassCard(
      onTap: widget.canOpenRoadmap ? widget.onOpenRoadmap : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                university?.flag ?? '🎓',
                style: const TextStyle(fontSize: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.record.universityName,
                      style: AppText.title.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.record.country} • ${widget.record.program}',
                      style: AppText.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(
                    label: 'Priority ${widget.record.priority}',
                    color: AppColors.primary,
                  ),
                  if (widget.isTarget) ...[
                    const SizedBox(height: 8),
                    const StatusBadge(label: 'Target', color: AppColors.accent),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _UniversityCriteriaChip(
                label: 'Match type',
                value: _displayMatchType(widget.record.matchType),
                color: _matchTypeColor(widget.record.matchType),
              ),
              _UniversityCriteriaChip(
                label: 'Estimated cost',
                value: widget.record.estimatedCost,
              ),
              _UniversityCriteriaChip(
                label: 'Deadline',
                value: widget.record.deadline,
                color: AppColors.warning,
              ),
              if (university != null)
                _UniversityCriteriaChip(
                  label: 'Scholarships',
                  value: university.scholarshipInfo,
                  color: AppColors.accentPink,
                ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: priorityOptions.contains(widget.record.priority)
                ? widget.record.priority
                : priorityOptions.first,
            isExpanded: true,
            decoration: _inputDecoration('Priority'),
            dropdownColor: AppColors.surface,
            items: priorityOptions
                .map(
                  (priority) => DropdownMenuItem<int>(
                    value: priority,
                    child: Text('Priority $priority'),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null || value == widget.record.priority) {
                return;
              }
              widget.onPriorityChanged(value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            enabled: widget.notesEnabled,
            maxLines: 3,
            decoration: _inputDecoration(
              'Notes',
              hint: widget.notesEnabled
                  ? 'Why are you saving this university? Add reminders or next steps.'
                  : 'Connect Firebase to sync notes for this shortlist item.',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SecondaryAction(
                label: 'Set as target',
                icon: Icons.flag_rounded,
                onTap: widget.onSelectTarget,
              ),
              if (widget.canOpenRoadmap)
                GradientButton(
                  label: 'Open roadmap',
                  small: true,
                  onTap: widget.onOpenRoadmap,
                ),
              if (widget.notesEnabled)
                SecondaryAction(
                  label: 'Save notes',
                  icon: Icons.notes_rounded,
                  onTap: () => widget.onSaveNotes(_notesController.text),
                ),
              SecondaryAction(
                label: 'Remove',
                icon: Icons.delete_outline_rounded,
                onTap: widget.onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MatchSuggestion {
  const _MatchSuggestion({
    required this.university,
    required this.program,
    required this.explanation,
    required this.matchType,
    required this.affordabilityLabel,
    required this.score,
    required this.isSaved,
  });

  final University university;
  final String program;
  final String explanation;
  final String matchType;
  final String affordabilityLabel;
  final int score;
  final bool isSaved;
}

enum _SavedUniversitySortOption { priority, deadline, country }

extension on _SavedUniversitySortOption {
  String get label {
    switch (this) {
      case _SavedUniversitySortOption.priority:
        return 'Priority';
      case _SavedUniversitySortOption.deadline:
        return 'Deadline';
      case _SavedUniversitySortOption.country:
        return 'Country';
    }
  }
}

List<String> _savedUniversityCountryOptions(
  List<SavedUniversityRecord> savedUniversities,
) {
  final countries =
      savedUniversities
          .map((record) => record.country.trim())
          .where((country) => country.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  return countries;
}

List<SavedUniversityRecord> _filterAndSortSavedUniversities({
  required List<SavedUniversityRecord> savedUniversities,
  required String searchQuery,
  required String countryFilter,
  required String matchTypeFilter,
  required _SavedUniversitySortOption sortBy,
}) {
  final normalizedSearch = searchQuery.trim().toLowerCase();

  final filtered = savedUniversities.where((record) {
    if (countryFilter.isNotEmpty && record.country != countryFilter) {
      return false;
    }
    if (matchTypeFilter.isNotEmpty && record.matchType != matchTypeFilter) {
      return false;
    }
    if (normalizedSearch.isEmpty) {
      return true;
    }
    final searchableText = [
      record.universityName,
      record.country,
      record.program,
      record.notes,
      _displayMatchType(record.matchType),
    ].join(' ').toLowerCase();
    return searchableText.contains(normalizedSearch);
  }).toList();

  filtered.sort((first, second) {
    switch (sortBy) {
      case _SavedUniversitySortOption.priority:
        final compare = first.priority.compareTo(second.priority);
        if (compare != 0) {
          return compare;
        }
        break;
      case _SavedUniversitySortOption.deadline:
        final firstDate = parseFriendlyDate(first.deadline);
        final secondDate = parseFriendlyDate(second.deadline);
        if (firstDate != null && secondDate != null) {
          final compare = firstDate.compareTo(secondDate);
          if (compare != 0) {
            return compare;
          }
        } else if (firstDate != null) {
          return -1;
        } else if (secondDate != null) {
          return 1;
        }
        break;
      case _SavedUniversitySortOption.country:
        final compare = first.country.compareTo(second.country);
        if (compare != 0) {
          return compare;
        }
        break;
    }
    return first.universityName.compareTo(second.universityName);
  });

  return filtered;
}

List<String> _buildMatchCountryOptions(AppState state, UserProfile profile) {
  final countries = <String>{
    ...state.universities.map((item) => item.country),
    ...profile.targetCountries.where((item) => item.trim().isNotEmpty),
  };
  if (profile.targetCountry.trim().isNotEmpty) {
    countries.add(profile.targetCountry.trim());
  }
  final list = countries.toList()..sort();
  return list;
}

List<_MatchSuggestion> _buildMatchSuggestions({
  required List<University> universities,
  required List<SavedUniversityRecord> savedUniversities,
  required String countryFilter,
  required DegreeLevel? degreeFilter,
  required String majorFilter,
  required String budgetFilter,
  required String englishFilter,
}) {
  final savedIds = savedUniversities
      .map((item) => item.sourceUniversityId)
      .toSet();
  final suggestions = <_MatchSuggestion>[];
  final normalizedCountry = countryFilter.trim().toLowerCase();
  final normalizedMajor = majorFilter.trim();
  final budgetMax = _extractLargestNumber(budgetFilter);
  final englishScore = _estimateEnglishScore(englishFilter);

  for (final university in universities) {
    if (normalizedCountry.isNotEmpty &&
        university.country.toLowerCase() != normalizedCountry) {
      continue;
    }
    if (degreeFilter != null &&
        !_supportedDegreeLevels(university).contains(degreeFilter)) {
      continue;
    }

    final programMatch = _bestProgramMatch(university, normalizedMajor);
    if (normalizedMajor.isNotEmpty && programMatch == null) {
      continue;
    }

    final affordabilityLabel = _affordabilityLabel(
      university.tuition,
      budgetMax,
    );
    final universityRequirement = _extractLargestNumber(
      university.languageRequirement,
    );
    final englishGap = _englishGap(englishScore, universityRequirement);
    final acceptanceRate = _extractLargestNumber(university.acceptanceRate);

    var score = 32;
    if (normalizedCountry.isNotEmpty) {
      score += 18;
    }
    if (programMatch != null) {
      score += programMatch.$2;
    }
    switch (affordabilityLabel) {
      case 'Budget-friendly':
        score += 18;
        break;
      case 'Within range':
        score += 14;
        break;
      case 'Stretch':
        score += 8;
        break;
      default:
        score += 3;
        break;
    }
    if (englishGap <= 0.1) {
      score += 18;
    } else if (englishGap <= 0.5) {
      score += 10;
    } else if (englishGap <= 1.0) {
      score += 5;
    }
    if (acceptanceRate != null && acceptanceRate >= 40) {
      score += 8;
    } else if (acceptanceRate != null && acceptanceRate < 15) {
      score -= 4;
    }

    final matchType = _resolveMatchType(
      score: score,
      affordabilityLabel: affordabilityLabel,
      englishGap: englishGap,
      acceptanceRate: acceptanceRate,
    );

    suggestions.add(
      _MatchSuggestion(
        university: university,
        program: programMatch?.$1 ?? university.programs.first,
        explanation: _buildMatchExplanation(
          university: university,
          countryFilter: countryFilter,
          majorFilter: normalizedMajor,
          chosenProgram: programMatch?.$1 ?? university.programs.first,
          affordabilityLabel: affordabilityLabel,
          englishGap: englishGap,
        ),
        matchType: matchType,
        affordabilityLabel: affordabilityLabel,
        score: score,
        isSaved: savedIds.contains(university.id),
      ),
    );
  }

  suggestions.sort((first, second) {
    final scoreCompare = second.score.compareTo(first.score);
    if (scoreCompare != 0) {
      return scoreCompare;
    }
    return first.university.name.compareTo(second.university.name);
  });
  return suggestions;
}

Set<DegreeLevel> _supportedDegreeLevels(University university) {
  switch (university.id) {
    case 'uoft':
      return {DegreeLevel.bachelor, DegreeLevel.master};
    case 'edinburgh':
      return {DegreeLevel.foundation, DegreeLevel.bachelor, DegreeLevel.master};
    case 'tum':
      return {DegreeLevel.bachelor, DegreeLevel.master};
    case 'mcgill':
      return {DegreeLevel.bachelor, DegreeLevel.master};
    default:
      return DegreeLevel.values.toSet();
  }
}

(String, int)? _bestProgramMatch(University university, String majorFilter) {
  if (majorFilter.trim().isEmpty) {
    return null;
  }

  final normalizedMajor = majorFilter.toLowerCase();
  final keywords = _majorKeywords(normalizedMajor);
  (String, int)? bestMatch;

  for (final program in university.programs) {
    final normalizedProgram = program.toLowerCase();
    var score = 0;
    if (normalizedProgram.contains(normalizedMajor)) {
      score += 28;
    }
    for (final keyword in keywords) {
      if (normalizedProgram.contains(keyword)) {
        score += 14;
      }
    }
    if (score == 0) {
      continue;
    }
    if (bestMatch == null || score > bestMatch.$2) {
      bestMatch = (program, score);
    }
  }

  return bestMatch;
}

List<String> _majorKeywords(String value) {
  if (value.contains('computer') ||
      value.contains('software') ||
      value.contains('cs') ||
      value.contains('ai')) {
    return ['computer', 'software', 'data', 'ai', 'informatics', 'robotics'];
  }
  if (value.contains('data') || value.contains('statistics')) {
    return ['data', 'statistics', 'computer', 'ai', 'mathematics'];
  }
  if (value.contains('engineering')) {
    return ['engineering', 'robotics', 'computer', 'software'];
  }
  if (value.contains('math')) {
    return ['mathematics', 'statistics', 'data'];
  }
  return value
      .split(RegExp(r'\s+'))
      .where((item) => item.trim().isNotEmpty)
      .toList();
}

String _affordabilityLabel(String tuition, double? budgetMax) {
  if (budgetMax == null) {
    return 'Check budget';
  }
  final tuitionValue = _extractLargestNumber(tuition);
  if (tuitionValue == null) {
    return 'Check budget';
  }
  if (tuitionValue <= budgetMax * 0.65) {
    return 'Budget-friendly';
  }
  if (tuitionValue <= budgetMax) {
    return 'Within range';
  }
  if (tuitionValue <= budgetMax * 1.25) {
    return 'Stretch';
  }
  return 'Needs scholarship';
}

String _resolveMatchType({
  required int score,
  required String affordabilityLabel,
  required double englishGap,
  required double? acceptanceRate,
}) {
  if (englishGap > 0.8 ||
      affordabilityLabel == 'Needs scholarship' ||
      (acceptanceRate != null && acceptanceRate < 15)) {
    return 'ambitious';
  }
  if (score >= 74 && englishGap <= 0.2 && affordabilityLabel != 'Stretch') {
    return 'safe';
  }
  return 'match';
}

String _buildMatchExplanation({
  required University university,
  required String countryFilter,
  required String majorFilter,
  required String chosenProgram,
  required String affordabilityLabel,
  required double englishGap,
}) {
  final reasons = <String>[];
  if (countryFilter.trim().isNotEmpty) {
    reasons.add('matches your ${countryFilter.trim()} preference');
  }
  if (majorFilter.trim().isNotEmpty) {
    reasons.add('offers $chosenProgram for your ${majorFilter.trim()} goal');
  } else {
    reasons.add('offers a strong $chosenProgram pathway');
  }
  if (affordabilityLabel == 'Budget-friendly' ||
      affordabilityLabel == 'Within range') {
    reasons.add('looks manageable for your current budget');
  } else if (affordabilityLabel == 'Stretch') {
    reasons.add('may still work if you plan your budget carefully');
  } else {
    reasons.add('may need scholarship support or a wider budget');
  }
  if (englishGap <= 0.2) {
    reasons.add('your English profile is close to the requirement');
  } else if (englishGap <= 0.6) {
    reasons.add(
      'a small English score improvement could strengthen this option',
    );
  } else {
    reasons.add('you may need more English preparation before applying');
  }
  reasons.add(university.matchReason);
  return '${reasons.take(3).join(', ')}.';
}

Color _matchTypeColor(String matchType) {
  switch (matchType) {
    case 'safe':
      return AppColors.success;
    case 'ambitious':
      return AppColors.warning;
    default:
      return AppColors.primary;
  }
}

Color _affordabilityColor(String label) {
  switch (label) {
    case 'Budget-friendly':
      return AppColors.success;
    case 'Within range':
      return AppColors.accent;
    case 'Stretch':
      return AppColors.warning;
    case 'Needs scholarship':
      return AppColors.error;
    default:
      return AppColors.primary;
  }
}

String _displayMatchType(String value) {
  switch (value) {
    case 'safe':
      return 'Safe';
    case 'ambitious':
      return 'Ambitious';
    default:
      return 'Match';
  }
}

String _preferredEnglishValue(UserProfile profile, TestProgress testProgress) {
  if (testProgress.score.trim().isNotEmpty) {
    return '${testProgress.examType} ${testProgress.score.trim()}';
  }
  if (profile.englishLevel.trim().isNotEmpty) {
    return profile.englishLevel.trim();
  }
  return 'Add English level';
}

String _buildUniversityMatchStreamKey(AppState state) {
  return [
    state.profile.remoteDocumentId,
    state.profile.accountEmail,
    state.profile.hasCompletedRegistration.toString(),
    state.profile.onboardingCompleted.toString(),
    state.shortlistedUniversityIds.join(','),
  ].join('|');
}

double? _extractLargestNumber(String value) {
  final matches = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(k)?',
    caseSensitive: false,
  ).allMatches(value);
  final numbers = <double>[];

  for (final match in matches) {
    final rawValue = match.group(1);
    if (rawValue == null) {
      continue;
    }
    final normalized = rawValue.replaceAll(',', '');
    final parsed = double.tryParse(normalized);
    if (parsed == null) {
      continue;
    }
    final hasK = (match.group(2) ?? '').toLowerCase() == 'k';
    numbers.add(hasK ? parsed * 1000 : parsed);
  }

  if (numbers.isEmpty) {
    return null;
  }
  numbers.sort();
  return numbers.last;
}

double _estimateEnglishScore(String value) {
  final parsed = _extractLargestNumber(value);
  if (parsed != null && parsed > 0 && parsed < 10) {
    return parsed;
  }

  final normalized = value.toLowerCase();
  if (normalized.contains('advanced') || normalized.contains('c1')) {
    return 7.0;
  }
  if (normalized.contains('upper-intermediate') || normalized.contains('b2')) {
    return 6.0;
  }
  if (normalized.contains('intermediate') || normalized.contains('b1')) {
    return 5.5;
  }
  if (normalized.contains('elementary') || normalized.contains('a2')) {
    return 4.5;
  }
  if (normalized.contains('beginner') || normalized.contains('a1')) {
    return 4.0;
  }
  return 0;
}

double _englishGap(double userScore, double? requirement) {
  if (requirement == null || userScore <= 0) {
    return 0.6;
  }
  final gap = requirement - userScore;
  return gap <= 0 ? 0 : gap;
}

Future<bool> _saveUniversitySuggestion({
  required UniversityMatchRepository repository,
  required AppState state,
  required UniversityMatchSnapshot snapshot,
  required _MatchSuggestion suggestion,
}) async {
  final currentIds = [
    ...snapshot.savedUniversities.map((item) => item.sourceUniversityId),
  ];
  if (!currentIds.contains(suggestion.university.id)) {
    currentIds.add(suggestion.university.id);
  }
  state.syncShortlistedUniversityIds(currentIds);

  final userId = snapshot.userId;
  if (!snapshot.usingFirestoreData || userId == null || userId.isEmpty) {
    return false;
  }

  await repository.saveUniversity(
    userId: userId,
    university: suggestion.university,
    program: suggestion.program,
    matchType: suggestion.matchType,
    estimatedCost: suggestion.university.tuition,
    deadline: suggestion.university.deadline,
    priority: currentIds.indexOf(suggestion.university.id) + 1,
  );
  return true;
}

Future<bool> _removeSavedUniversity({
  required UniversityMatchRepository repository,
  required AppState state,
  required UniversityMatchSnapshot snapshot,
  required SavedUniversityRecord record,
}) async {
  final updatedIds = [
    ...snapshot.savedUniversities
        .map((item) => item.sourceUniversityId)
        .where((item) => item != record.sourceUniversityId),
  ];
  state.syncShortlistedUniversityIds(updatedIds);

  if (!snapshot.usingFirestoreData) {
    return false;
  }

  await repository.deleteSavedUniversity(record.documentId);
  return true;
}

Future<bool> _updateSavedUniversityPriority({
  required UniversityMatchRepository repository,
  required AppState state,
  required UniversityMatchSnapshot snapshot,
  required SavedUniversityRecord record,
  required int priority,
}) async {
  final currentIds = [
    ...snapshot.savedUniversities.map((item) => item.sourceUniversityId),
  ];
  currentIds.remove(record.sourceUniversityId);
  final targetIndex = priority - 1;
  if (targetIndex < 0 || targetIndex > currentIds.length) {
    currentIds.add(record.sourceUniversityId);
  } else {
    currentIds.insert(targetIndex, record.sourceUniversityId);
  }
  state.syncShortlistedUniversityIds(currentIds);

  if (!snapshot.usingFirestoreData) {
    return false;
  }

  await repository.updateSavedUniversity(
    documentId: record.documentId,
    priority: priority,
  );
  return true;
}

Future<bool> _saveSavedUniversityNotes({
  required UniversityMatchRepository repository,
  required UniversityMatchSnapshot snapshot,
  required SavedUniversityRecord record,
  required String notes,
}) async {
  if (!snapshot.usingFirestoreData) {
    return false;
  }
  await repository.updateSavedUniversity(
    documentId: record.documentId,
    notes: notes,
  );
  return true;
}

class _UniversityCriteriaChip extends StatelessWidget {
  const _UniversityCriteriaChip({
    required this.label,
    required this.value,
    this.color = AppColors.primary,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class RoadmapScreen extends StatefulWidget {
  const RoadmapScreen({super.key});

  @override
  State<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends State<RoadmapScreen> {
  static const RoadmapRepository _roadmapRepository = RoadmapRepository();

  Stream<RoadmapSnapshot>? _roadmapStream;
  String _roadmapStreamKey = '';
  final Map<String, RoadmapProgressStatus> _localStatusOverrides = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.selectedUniversityId ?? '',
      state.shortlistedUniversityIds.join(','),
    ].join('|');
    if (_roadmapStream == null || _roadmapStreamKey != nextKey) {
      _roadmapStreamKey = nextKey;
      _roadmapStream = _roadmapRepository.watchRoadmap(state);
    }
  }

  void _navigate(BuildContext context, int index) {
    const routes = ['/home', '/match', '/roadmap', '/tracker'];
    if (index != 2) {
      Navigator.pushReplacementNamed(context, routes[index]);
    }
  }

  void _syncRemoteShortlist(AppState state, RoadmapSnapshot snapshot) {
    if (!snapshot.usingFirestoreData) {
      return;
    }
    final remoteIds = snapshot.savedUniversities.map((item) => item.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      state.syncShortlistedUniversityIds(remoteIds);
      final selectedUniversity = snapshot.selectedUniversity;
      if (selectedUniversity != null &&
          state.selectedUniversityId != selectedUniversity.id) {
        state.selectUniversity(selectedUniversity.id);
      }
    });
  }

  Future<void> _updateRoadmapStatus(
    AppState state,
    RoadmapSnapshot snapshot,
    RoadmapStepRecord step,
    RoadmapProgressStatus status,
  ) async {
    final selectedUniversity = snapshot.selectedUniversity;
    if (snapshot.usingFirestoreData &&
        snapshot.userId != null &&
        snapshot.userId!.isNotEmpty &&
        selectedUniversity != null) {
      final saved = await _roadmapRepository.saveRoadmapStep(
        userId: snapshot.userId!,
        university: selectedUniversity,
        step: step,
        status: status,
      );
      if (!mounted) {
        return;
      }
      _showSavedMessage(
        context,
        saved ? 'Roadmap progress updated' : 'Unable to sync roadmap progress',
      );
      return;
    }

    setState(() {
      _localStatusOverrides[step.stepKey] = status;
    });
    _showSavedMessage(
      context,
      'Roadmap updated locally until Firebase sync is available',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<RoadmapSnapshot>(
          stream: _roadmapStream,
          initialData: RoadmapSnapshot.fromLocal(state),
          builder: (context, snapshot) {
            final roadmap = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : RoadmapSnapshot.fromLocal(state);
            _syncRemoteShortlist(state, roadmap);

            final steps = roadmap.usingFirestoreData
                ? roadmap.steps
                : roadmap.steps
                      .map(
                        (step) => step.copyWith(
                          status:
                              _localStatusOverrides[step.stepKey] ??
                              step.status,
                        ),
                      )
                      .toList();
            final completedStepsCount = steps
                .where((step) => step.status == RoadmapProgressStatus.done)
                .length;
            final progressPercent = steps.isEmpty
                ? 0.0
                : completedStepsCount / steps.length;
            final nextDueDate = steps
                .where((step) => step.dueDate != null)
                .map((step) => step.dueDate!)
                .fold<DateTime?>(null, (current, value) {
                  if (current == null || value.isBefore(current)) {
                    return value;
                  }
                  return current;
                });

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                ScreenHeader(
                  title: 'My Roadmap',
                  subtitle: roadmap.selectedUniversity == null
                      ? 'Choose a saved university to generate a clearer admission plan.'
                      : '${roadmap.selectedUniversity!.flag} ${roadmap.selectedUniversity!.name}',
                ),
                const SizedBox(height: 20),
                if (!roadmap.usingFirestoreData)
                  const _MatchSyncBanner(
                    title: 'Using local roadmap data',
                    message:
                        'You can still explore your plan now. Progress will sync in real time once Firebase is configured.',
                  ),
                if (!roadmap.usingFirestoreData) const SizedBox(height: 12),
                if (roadmap.savedUniversities.isEmpty)
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No saved universities yet',
                          style: AppText.title,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Save a university first so AdmitPath can build a roadmap tailored to the language requirement, application deadline, and country.',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 14),
                        GradientButton(
                          label: 'Find Universities',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/match'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose your target university',
                          style: AppText.title.copyWith(fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'The roadmap changes based on the university you are focusing on, so your tasks stay concrete and less overwhelming.',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: roadmap.savedUniversities
                              .map(
                                (university) => _RoadmapUniversityChip(
                                  university: university,
                                  isSelected:
                                      roadmap.selectedUniversity?.id ==
                                      university.id,
                                  onTap: () {
                                    state.selectUniversity(university.id);
                                    setState(() {
                                      _localStatusOverrides.clear();
                                    });
                                  },
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${(progressPercent * 100).round()}%',
                                    style: AppText.headline.copyWith(
                                      fontSize: 34,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Roadmap progress',
                                    style: AppText.body,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              label: roadmap.selectedUniversity == null
                                  ? 'Select university'
                                  : 'Personalized',
                              color: AppColors.accent,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ProgressBar(
                          value: progressPercent,
                          color: AppColors.accent,
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            InfoPill(
                              label: 'Next due',
                              value: nextDueDate == null
                                  ? 'No due date yet'
                                  : formatCompactDate(nextDueDate),
                              highlightColor: AppColors.warning,
                            ),
                            InfoPill(
                              label: 'Completed',
                              value: '$completedStepsCount/${steps.length}',
                              highlightColor: AppColors.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How this helps',
                          style: AppText.title.copyWith(fontSize: 18),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'This page turns admission confusion into a clear checklist. Each step explains what to do, when to do it, and how far you have already progressed.',
                          style: AppText.body,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('Step-by-step plan', style: AppText.title),
                  const SizedBox(height: 12),
                  ...steps.asMap().entries.map(
                    (entry) => _RoadmapTimelineCard(
                      step: entry.value,
                      isLast: entry.key == steps.length - 1,
                      onStatusChanged: (status) => _updateRoadmapStatus(
                        state,
                        roadmap,
                        entry.value,
                        status,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: UniBottomNav(
        currentIndex: 2,
        onTap: (index) => _navigate(context, index),
      ),
    );
  }
}

class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  static const DocumentsRepository _documentsRepository = DocumentsRepository();

  Stream<DocumentsSnapshot>? _documentsStream;
  String _documentsStreamKey = '';
  final Map<String, bool> _isUploading = {};
  final Map<String, double> _uploadProgress = {};
  final Map<String, String> _uploadErrors = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.profile.hasCompletedRegistration.toString(),
    ].join('|');
    if (_documentsStream == null || _documentsStreamKey != nextKey) {
      _documentsStreamKey = nextKey;
      _documentsStream = _documentsRepository.watchDocuments(state);
    }
  }

  void _navigate(BuildContext context, int index) {
    const routes = ['/home', '/match', '/roadmap', '/tracker'];
    if (index != 3) {
      Navigator.pushReplacementNamed(context, routes[index]);
    }
  }

  Future<void> _updateDocumentStatus(
    AppState state,
    DocumentsSnapshot snapshot,
    AdmissionDocumentRecord document,
    DocumentStatus status,
  ) async {
    if (snapshot.usingFirestoreData &&
        snapshot.userId != null &&
        snapshot.userId!.isNotEmpty) {
      final saved = await _documentsRepository.updateDocumentStatus(
        userId: snapshot.userId!,
        document: document,
        status: status,
      );
      if (!mounted) {
        return;
      }
      _showSavedMessage(
        context,
        saved ? 'Document status updated' : 'Unable to sync document status',
      );
      return;
    }

    final localDocumentId = _localTrackerDocumentId(document.documentType);
    if (localDocumentId != null) {
      state.updateDocumentStatus(localDocumentId, status);
    }
    _showSavedMessage(
      context,
      'Document status updated locally until Firebase sync is available',
    );
  }

  Future<void> _saveNotes(
    DocumentsSnapshot snapshot,
    AdmissionDocumentRecord document,
    String notes,
  ) async {
    if (!snapshot.usingFirestoreData ||
        snapshot.userId == null ||
        snapshot.userId!.isEmpty) {
      _showSavedMessage(context, 'Notes sync requires Firebase configuration');
      return;
    }

    final saved = await _documentsRepository.saveDocumentNotes(
      userId: snapshot.userId!,
      document: document,
      notes: notes,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      saved ? 'Notes saved' : 'Unable to save notes right now',
    );
  }

  Future<void> _uploadFile(
    DocumentsSnapshot snapshot,
    AdmissionDocumentRecord document,
  ) async {
    if (!snapshot.uploadEnabled ||
        snapshot.userId == null ||
        snapshot.userId!.isEmpty) {
      _showSavedMessage(
        context,
        'Firebase Storage is not configured yet for uploads',
      );
      return;
    }

    final selectedFile = await _documentsRepository.pickSupportedFile();
    if (selectedFile == null) {
      return;
    }

    setState(() {
      _isUploading[document.documentType] = true;
      _uploadProgress[document.documentType] = 0;
      _uploadErrors.remove(document.documentType);
    });

    try {
      await _documentsRepository.uploadDocument(
        userId: snapshot.userId!,
        document: document,
        file: selectedFile,
        onProgress: (progress) {
          if (!mounted) {
            return;
          }
          setState(() {
            _uploadProgress[document.documentType] = progress;
          });
        },
      );
      if (!mounted) {
        return;
      }
      _showSavedMessage(context, 'File uploaded successfully');
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadErrors[document.documentType] = error.toString();
      });
      _showSavedMessage(context, 'Upload failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isUploading[document.documentType] = false;
        });
      }
    }
  }

  Future<void> _deleteFile(
    DocumentsSnapshot snapshot,
    AdmissionDocumentRecord document,
  ) async {
    if (!snapshot.uploadEnabled ||
        snapshot.userId == null ||
        snapshot.userId!.isEmpty) {
      _showSavedMessage(
        context,
        'Firebase Storage is not configured yet for file deletion',
      );
      return;
    }

    final deleted = await _documentsRepository.deleteUploadedFile(
      userId: snapshot.userId!,
      document: document,
    );
    if (!mounted) {
      return;
    }
    _showSavedMessage(
      context,
      deleted ? 'Uploaded file removed' : 'Unable to delete the file right now',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<DocumentsSnapshot>(
          stream: _documentsStream,
          initialData: DocumentsSnapshot.fromLocal(state),
          builder: (context, snapshot) {
            final documentsSnapshot = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : DocumentsSnapshot.fromLocal(state);

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                ScreenHeader(
                  title: 'Documents',
                  subtitle:
                      'Manage required files, upload evidence, and avoid missing admission documents.',
                  trailing: SecondaryAction(
                    label: 'Progress',
                    icon: Icons.insights_rounded,
                    onTap: () =>
                        Navigator.pushNamed(context, '/manage-progress'),
                  ),
                ),
                const SizedBox(height: 20),
                if (!documentsSnapshot.uploadEnabled)
                  const _MatchSyncBanner(
                    title: 'Uploads need Firebase Storage',
                    message:
                        'The document checklist still works now, and real file uploads will turn on automatically after Firebase Storage is configured.',
                  ),
                if (!documentsSnapshot.uploadEnabled)
                  const SizedBox(height: 12),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${(documentsSnapshot.progressPercent * 100).round()}%',
                                  style: AppText.headline.copyWith(
                                    fontSize: 34,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Document completion',
                                  style: AppText.body,
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: documentsSnapshot.uploadEnabled
                                ? 'Uploads live'
                                : 'Checklist ready',
                            color: documentsSnapshot.uploadEnabled
                                ? AppColors.accent
                                : AppColors.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ProgressBar(
                        value: documentsSnapshot.progressPercent,
                        color: AppColors.accent,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          InfoPill(
                            label: 'Completed',
                            value: '${documentsSnapshot.completedCount}',
                            highlightColor: AppColors.accent,
                          ),
                          InfoPill(
                            label: 'Required',
                            value: '${documentsSnapshot.documents.length}',
                            highlightColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'How uploads work',
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Each document card lets you update the status, save notes, upload a PDF or image, replace the file later, and preview the uploaded file when possible.',
                        style: AppText.body,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Required documents', style: AppText.title),
                const SizedBox(height: 12),
                ...documentsSnapshot.documents.map(
                  (document) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DocumentUploadCard(
                      document: document,
                      notesEnabled:
                          documentsSnapshot.usingFirestoreData &&
                          documentsSnapshot.userId != null &&
                          documentsSnapshot.userId!.isNotEmpty,
                      uploadEnabled: documentsSnapshot.uploadEnabled,
                      isUploading: _isUploading[document.documentType] ?? false,
                      uploadProgress:
                          _uploadProgress[document.documentType] ?? 0,
                      uploadError: _uploadErrors[document.documentType],
                      onStatusChanged: (status) => _updateDocumentStatus(
                        state,
                        documentsSnapshot,
                        document,
                        status,
                      ),
                      onSaveNotes: (notes) =>
                          _saveNotes(documentsSnapshot, document, notes),
                      onUpload: () => _uploadFile(documentsSnapshot, document),
                      onDeleteFile: () =>
                          _deleteFile(documentsSnapshot, document),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: UniBottomNav(
        currentIndex: 3,
        onTap: (index) => _navigate(context, index),
      ),
    );
  }
}

class _RoadmapUniversityChip extends StatelessWidget {
  const _RoadmapUniversityChip({
    required this.university,
    required this.isSelected,
    required this.onTap,
  });

  final University university;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(university.flag),
            const SizedBox(width: 8),
            Text(
              university.name,
              style: TextStyle(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoadmapTimelineCard extends StatelessWidget {
  const _RoadmapTimelineCard({
    required this.step,
    required this.isLast,
    required this.onStatusChanged,
  });

  final RoadmapStepRecord step;
  final bool isLast;
  final ValueChanged<RoadmapProgressStatus> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _roadmapStatusColor(step.status),
                  border: Border.all(
                    color: _roadmapStatusColor(
                      step.status,
                    ).withValues(alpha: 0.3),
                    width: 3,
                  ),
                ),
              ),
              if (!isLast)
                Container(width: 2, height: 164, color: AppColors.border),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.title,
                              style: AppText.title.copyWith(fontSize: 17),
                            ),
                            const SizedBox(height: 6),
                            Text(step.explanation, style: AppText.body),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      StatusBadge(
                        label: step.status.label,
                        color: _roadmapStatusColor(step.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _UniversityCriteriaChip(
                        label: 'Step',
                        value: '${step.order}',
                        color: AppColors.primary,
                      ),
                      _UniversityCriteriaChip(
                        label: 'Due date',
                        value: step.dueDate == null
                            ? 'TBD'
                            : formatCompactDate(step.dueDate!),
                        color: AppColors.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<RoadmapProgressStatus>(
                    key: ValueKey(
                      'roadmap-step-${step.stepKey}-${step.status.name}',
                    ),
                    initialValue: step.status,
                    isExpanded: true,
                    decoration: _inputDecoration('Progress status'),
                    dropdownColor: AppColors.surface,
                    items: RoadmapProgressStatus.values
                        .map(
                          (status) => DropdownMenuItem<RoadmapProgressStatus>(
                            value: status,
                            child: Text(status.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      onStatusChanged(value);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _roadmapStatusColor(RoadmapProgressStatus status) {
  switch (status) {
    case RoadmapProgressStatus.notStarted:
      return AppColors.warning;
    case RoadmapProgressStatus.inProgress:
      return AppColors.primary;
    case RoadmapProgressStatus.done:
      return AppColors.success;
  }
}

String? _localTrackerDocumentId(String documentType) {
  switch (documentType) {
    case 'passport':
      return 'passport';
    case 'transcript':
      return 'transcript';
    case 'motivation_letter':
      return 'motivation';
    case 'recommendation_letter':
      return 'recommendation';
    case 'english_test_result':
      return 'ielts';
    default:
      return null;
  }
}

class _HomeSectionCard extends StatelessWidget {
  const _HomeSectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.primaryAction,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget primaryAction;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.title),
                    const SizedBox(height: 4),
                    Text(subtitle, style: AppText.body),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              primaryAction,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

String _initialsFromName(String fullName) {
  final parts = fullName
      .split(' ')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return 'A';
  }
  if (parts.length == 1) {
    return parts.first.characters.first.toUpperCase();
  }
  return '${parts.first.characters.first}${parts.last.characters.first}'
      .toUpperCase();
}

class _DashboardRedirectState extends StatelessWidget {
  const _DashboardRedirectState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
              const SizedBox(height: 14),
              Text(title, style: AppText.title),
              const SizedBox(height: 8),
              Text(subtitle, style: AppText.body, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardWelcomeCard extends StatelessWidget {
  const _DashboardWelcomeCard({
    required this.title,
    required this.subtitle,
    required this.initials,
    required this.profileCompletionPercent,
    required this.onboardingCompleted,
    required this.onAvatarTap,
  });

  final String title;
  final String subtitle;
  final String initials;
  final int profileCompletionPercent;
  final bool onboardingCompleted;
  final VoidCallback onAvatarTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onAvatarTap,
            borderRadius: BorderRadius.circular(20),
            child: Ink(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.accent],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.headline),
                const SizedBox(height: 6),
                Text(subtitle, style: AppText.body),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    StatusBadge(
                      label: onboardingCompleted
                          ? 'Onboarding complete'
                          : 'Profile setup needed',
                      color: onboardingCompleted
                          ? AppColors.accent
                          : AppColors.warning,
                    ),
                    InfoPill(
                      label: 'Profile',
                      value: '$profileCompletionPercent% complete',
                      highlightColor: AppColors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardHeroCard extends StatelessWidget {
  const _DashboardHeroCard({
    required this.targetCountry,
    required this.intendedMajor,
    required this.degreeLevelLabel,
    required this.stageLabel,
    required this.progressPercent,
    required this.profileCompletionPercent,
    required this.continueJourneyLabel,
    required this.onContinueJourney,
    required this.dataSourceLabel,
  });

  final String targetCountry;
  final String intendedMajor;
  final String degreeLevelLabel;
  final String stageLabel;
  final int progressPercent;
  final int profileCompletionPercent;
  final String continueJourneyLabel;
  final VoidCallback onContinueJourney;
  final String dataSourceLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: 0.22),
            AppColors.card,
            AppColors.accent.withValues(alpha: 0.12),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Main Progress Summary', style: AppText.title),
                    const SizedBox(height: 6),
                    Text(
                      'See the core admission details that shape your next actions.',
                      style: AppText.body.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(
                    label: '$progressPercent% ready',
                    color: AppColors.accent,
                  ),
                  const SizedBox(height: 8),
                  StatusBadge(label: dataSourceLabel, color: AppColors.primary),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(targetCountry, style: AppText.headline.copyWith(fontSize: 24)),
          const SizedBox(height: 6),
          Text(
            '$intendedMajor • $degreeLevelLabel • $stageLabel',
            style: AppText.body.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 16),
          ProgressBar(value: progressPercent / 100),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              InfoPill(
                label: 'Profile',
                value: '$profileCompletionPercent% complete',
                highlightColor: AppColors.primary,
              ),
              InfoPill(
                label: 'Progress',
                value: '$progressPercent%',
                highlightColor: AppColors.accent,
              ),
              InfoPill(
                label: 'Stage',
                value: stageLabel,
                highlightColor: AppColors.accentPink,
              ),
            ],
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: continueJourneyLabel,
            icon: Icons.arrow_forward_rounded,
            onTap: onContinueJourney,
          ),
        ],
      ),
    );
  }
}

class _DashboardNavAction {
  const _DashboardNavAction({required this.label, required this.routeName});

  final String label;
  final String routeName;
}

class _DashboardQuickAction {
  const _DashboardQuickAction({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.routeName,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final String routeName;
}

class _UrgentActionData {
  const _UrgentActionData({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.routeName,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final String buttonLabel;
  final String routeName;
  final IconData icon;
  final Color color;
}

class _UrgentActionsGrid extends StatelessWidget {
  const _UrgentActionsGrid({required this.actions});

  final List<_UrgentActionData> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900
            ? 2
            : constraints.maxWidth > 620
            ? 2
            : 1;
        const spacing = 12.0;
        final width =
            (constraints.maxWidth - spacing * (crossAxisCount - 1)) /
            crossAxisCount;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: actions
              .map(
                (action) => SizedBox(
                  width: width,
                  child: _UrgentActionTile(action: action),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _UrgentActionTile extends StatelessWidget {
  const _UrgentActionTile({required this.action});

  final _UrgentActionData action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: action.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(action.icon, color: action.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.title,
                      style: AppText.title.copyWith(fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      action.subtitle,
                      style: AppText.body.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: GradientButton(
              label: action.buttonLabel,
              small: true,
              icon: Icons.arrow_forward_rounded,
              onTap: () => Navigator.pushNamed(context, action.routeName),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewItemRow extends StatelessWidget {
  const _PreviewItemRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.title.copyWith(fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: AppText.body.copyWith(fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _SectionEmptyCard extends StatelessWidget {
  const _SectionEmptyCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimaryTap,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimaryTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DashboardEmptyState(icon: icon, title: title, message: message),
        const SizedBox(height: 10),
        GradientButton(
          label: primaryLabel,
          small: true,
          icon: Icons.arrow_forward_rounded,
          onTap: onPrimaryTap,
        ),
      ],
    );
  }
}

class _DashboardActionTile extends StatelessWidget {
  const _DashboardActionTile({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(height: 12),
            Text(label, style: AppText.title.copyWith(fontSize: 16)),
            const SizedBox(height: 4),
            Text(subtitle, style: AppText.body.copyWith(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _DashboardEmptyState extends StatelessWidget {
  const _DashboardEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.textSecondary),
          const SizedBox(height: 10),
          Text(title, style: AppText.title.copyWith(fontSize: 16)),
          const SizedBox(height: 4),
          Text(message, style: AppText.body),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification});

  final DashboardNotification notification;

  @override
  Widget build(BuildContext context) {
    final color = notification.isRead
        ? AppColors.textSecondary
        : AppColors.accent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: AppText.title.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.message.isEmpty
                        ? 'A new update is available in your application workflow.'
                        : notification.message,
                    style: AppText.body.copyWith(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatDashboardDate(notification.createdAt),
                    style: AppText.label,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            StatusBadge(
              label: notification.type,
              color: notification.isRead ? AppColors.primary : AppColors.accent,
            ),
          ],
        ),
      ),
    );
  }
}

class _AiTipCard extends StatelessWidget {
  const _AiTipCard({required this.tip, required this.nextStep});

  final String tip;
  final String nextStep;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Small guidance, right now',
                  style: AppText.title.copyWith(fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(tip, style: AppText.body.copyWith(color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          Text('Next best step: $nextStep', style: AppText.label),
        ],
      ),
    );
  }
}

class _RoadmapStepCard extends StatefulWidget {
  const _RoadmapStepCard({required this.step, required this.isLast});

  final RoadmapStep step;
  final bool isLast;

  @override
  State<_RoadmapStepCard> createState() => _RoadmapStepCardState();
}

class _RoadmapStepCardState extends State<_RoadmapStepCard> {
  bool _expanded = false;
  late final TextEditingController _answerController;
  late final TextEditingController _evidenceController;

  @override
  void initState() {
    super.initState();
    _answerController = TextEditingController(text: widget.step.answer);
    _evidenceController = TextEditingController(text: widget.step.evidence);
  }

  @override
  void didUpdateWidget(covariant _RoadmapStepCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step.answer != widget.step.answer &&
        _answerController.text != widget.step.answer) {
      _answerController.text = widget.step.answer;
    }
    if (oldWidget.step.evidence != widget.step.evidence &&
        _evidenceController.text != widget.step.evidence) {
      _evidenceController.text = widget.step.evidence;
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    _evidenceController.dispose();
    super.dispose();
  }

  String get _answerLabel {
    switch (widget.step.id) {
      case 'research_university':
        return 'Why did you choose this university?';
      case 'english_preparation':
        return 'Write your English study schedule';
      case 'upload_documents':
        return 'Describe your document upload progress';
      case 'essay_support':
        return 'What story should your essay tell?';
      case 'application_submission':
        return 'What is your next application action?';
      case 'interview_and_results':
        return 'Write your interview or final-decision plan';
      default:
        return 'Your answer';
    }
  }

  String get _answerHint {
    switch (widget.step.id) {
      case 'research_university':
        return 'Example: I chose TU Munich because of low tuition and strong robotics.';
      case 'english_preparation':
        return 'Example: Mon listening, Wed reading, Fri writing, Sat mock test.';
      case 'upload_documents':
        return 'Example: Passport uploaded, transcript approved, IELTS still missing.';
      case 'essay_support':
        return 'Example: My essay should show curiosity, projects, and why this university fits me.';
      case 'application_submission':
        return 'Example: Finish Toronto application form and upload recommendation letter.';
      case 'interview_and_results':
        return 'Example: Practice 5 answers, check portals every Monday, compare offers by May.';
      default:
        return '';
    }
  }

  String? get _evidenceLabel {
    switch (widget.step.id) {
      case 'english_preparation':
        return 'Course link or certificate note';
      case 'essay_support':
        return 'Optional draft or revision note';
      default:
        return null;
    }
  }

  String? get _evidenceHint {
    switch (widget.step.id) {
      case 'english_preparation':
        return 'Example: IELTS Ready course, certificate finished on June 12.';
      case 'essay_support':
        return 'Example: Draft 2 saved, I rewrote the opening paragraph.';
      default:
        return null;
    }
  }

  String _completionHint(AppState state) {
    switch (widget.step.id) {
      case 'research_university':
        if (state.selectedUniversity == null) {
          return 'Select a university in Match first, then explain why you chose it.';
        }
        return 'Write why this university fits you, then save your answer.';
      case 'english_preparation':
        if (_answerController.text.trim().isEmpty) {
          return 'Add your weekly English study schedule.';
        }
        if (_evidenceController.text.trim().isEmpty) {
          return 'Add a prep course link or finished certificate note.';
        }
        return 'Save your plan to mark this step complete.';
      case 'upload_documents':
        if (_answerController.text.trim().isEmpty) {
          return 'Describe your document progress first.';
        }
        return 'Upload or approve at least 2 documents in Tracker.';
      case 'essay_support':
        if (_answerController.text.trim().isEmpty) {
          return 'Explain what your essay should communicate.';
        }
        return 'Create or update an essay draft to complete this step.';
      case 'application_submission':
        if (_answerController.text.trim().isEmpty) {
          return 'Write the next concrete application action.';
        }
        return 'Add at least one application entry in Manage Progress.';
      case 'interview_and_results':
        return 'Save your interview or result plan to complete this step.';
      default:
        return 'Save your answer to complete this step.';
    }
  }

  void _saveStep(AppState state) {
    state.updateRoadmapStepInput(
      widget.step.id,
      answer: _answerController.text,
      evidence: _evidenceLabel == null ? '' : _evidenceController.text,
    );
    _showSavedMessage(
      context,
      widget.step.isCompleted ? 'Step updated' : 'Answer saved',
    );
  }

  Widget _buildResourceLink(String title, String url) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.body.copyWith(fontSize: 12)),
          SelectableText(
            url,
            style: const TextStyle(
              color: AppColors.primaryLight,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<String> _essayFeedback(
    EssayDraft draft,
    University? selectedUniversity,
  ) {
    final content = draft.content.toLowerCase();
    final feedback = <String>[];

    if (draft.content.trim().length < 400) {
      feedback.add(
        'Add more concrete examples so the essay feels personal and convincing.',
      );
    }
    if (!content.contains('project') && !content.contains('experience')) {
      feedback.add(
        'Mention at least one project, competition, club, or activity as proof of your interest.',
      );
    }
    if (!content.contains('future') && !content.contains('goal')) {
      feedback.add(
        'Explain your future goals and how the degree helps you reach them.',
      );
    }
    if (selectedUniversity != null &&
        !content.contains(selectedUniversity.name.toLowerCase())) {
      feedback.add(
        'Add a clear sentence about why ${selectedUniversity.name} matches your ambitions.',
      );
    }

    if (feedback.isEmpty) {
      feedback.add(
        'Your draft already has a strong structure. Focus next on clarity and tightening the opening.',
      );
    }

    return feedback;
  }

  Widget _buildStepContext(AppState state) {
    final selectedUniversity = state.selectedUniversity;
    switch (widget.step.id) {
      case 'research_university':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chosen university', style: AppText.label),
            const SizedBox(height: 8),
            if (selectedUniversity == null)
              const Text(
                'No university selected yet. Open Match and choose one university first.',
                style: AppText.body,
              )
            else
              GlassCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Text(
                      selectedUniversity.flag,
                      style: const TextStyle(fontSize: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedUniversity.name,
                            style: AppText.title.copyWith(fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${selectedUniversity.country} • ${selectedUniversity.city} • ${selectedUniversity.ranking}',
                            style: AppText.body.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: selectedUniversity.matchScore,
                      color: AppColors.accent,
                    ),
                  ],
                ),
              ),
          ],
        );
      case 'english_preparation':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                InfoPill(
                  label: 'Current exam',
                  value: state.testProgress.examType,
                  highlightColor: AppColors.primary,
                ),
                InfoPill(
                  label: 'Status',
                  value: state.testProgress.status.label,
                  highlightColor: AppColors.accent,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Suggested official resources', style: AppText.label),
            const SizedBox(height: 8),
            _buildResourceLink(
              'IELTS official practice',
              'https://www.ielts.org/for-test-takers/sample-test-questions',
            ),
            _buildResourceLink(
              'TOEFL official preparation',
              'https://www.ets.org/toefl/test-takers/ibt/prepare.html',
            ),
            _buildResourceLink(
              'Duolingo English Test preparation',
              'https://englishtest.duolingo.com/prepare',
            ),
          ],
        );
      case 'upload_documents':
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            InfoPill(
              label: 'Uploaded or approved',
              value:
                  '${state.uploadedOrApprovedDocumentsCount}/${state.documents.length}',
              highlightColor: AppColors.accent,
            ),
            InfoPill(
              label: 'Needs correction',
              value:
                  '${state.documents.where((doc) => doc.status == DocumentStatus.needsCorrection).length}',
              highlightColor: AppColors.warning,
            ),
          ],
        );
      case 'essay_support':
        final latestDraft = state.essayDrafts.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Essay template', style: AppText.label),
            const SizedBox(height: 8),
            ...const [
              '1. Start with a personal moment or motivation.',
              '2. Explain why this subject matters to you.',
              '3. Show proof through projects, activities, or achievements.',
              '4. Explain why this university fits your goals.',
              '5. End with future plans and impact.',
            ].map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(item, style: AppText.body.copyWith(fontSize: 12)),
              ),
            ),
            if (latestDraft != null) ...[
              const SizedBox(height: 12),
              Text(
                'Latest draft: ${latestDraft.title}',
                style: AppText.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ..._essayFeedback(latestDraft, selectedUniversity).map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• $item',
                    style: AppText.body.copyWith(fontSize: 12),
                  ),
                ),
              ),
            ],
          ],
        );
      case 'application_submission':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                InfoPill(
                  label: 'Applications',
                  value: '${state.applications.length} added',
                  highlightColor: AppColors.primary,
                ),
                InfoPill(
                  label: 'Active now',
                  value: '${state.activeApplicationsCount}',
                  highlightColor: AppColors.accentOrange,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Step-by-step instructions', style: AppText.label),
            const SizedBox(height: 8),
            ...const [
              '1. Open the portal for the selected university.',
              '2. Fill profile and academic history first.',
              '3. Upload documents and essay only after checking format.',
              '4. Review every field before final submission.',
            ].map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(item, style: AppText.body.copyWith(fontSize: 12)),
              ),
            ),
          ],
        );
      case 'interview_and_results':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Step-by-step help', style: AppText.label),
            const SizedBox(height: 8),
            ...const [
              '1. Write 5 short answers about yourself, goals, and chosen major.',
              '2. Check your portals and email on a fixed weekly schedule.',
              '3. Compare tuition, scholarship, and deadlines before deciding.',
              '4. Write your visa or deposit next-step plan immediately after acceptance.',
            ].map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(item, style: AppText.body.copyWith(fontSize: 12)),
              ),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildHelperActions(AppState state) {
    switch (widget.step.id) {
      case 'research_university':
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SecondaryAction(
              label: 'Open Match',
              onTap: () => Navigator.pushReplacementNamed(context, '/match'),
            ),
            SecondaryAction(
              label: 'Saved Universities',
              onTap: () => Navigator.pushNamed(context, '/saved-universities'),
            ),
          ],
        );
      case 'english_preparation':
        return SecondaryAction(
          label: 'Manage Progress',
          onTap: () => Navigator.pushNamed(context, '/manage-progress'),
        );
      case 'upload_documents':
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SecondaryAction(
              label: 'Open Tracker',
              onTap: () => Navigator.pushReplacementNamed(context, '/tracker'),
            ),
            SecondaryAction(
              label: 'Manage Progress',
              onTap: () => Navigator.pushNamed(context, '/manage-progress'),
            ),
          ],
        );
      case 'essay_support':
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SecondaryAction(
              label: 'Open Essay Editor',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EssayDraftEditorScreen(
                    draft: state.essayDrafts.firstOrNull,
                  ),
                ),
              ),
            ),
            SecondaryAction(
              label: 'Manage Progress',
              onTap: () => Navigator.pushNamed(context, '/manage-progress'),
            ),
          ],
        );
      case 'application_submission':
      case 'interview_and_results':
        return SecondaryAction(
          label: 'Manage Progress',
          onTap: () => Navigator.pushNamed(context, '/manage-progress'),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final state = AppStateProvider.of(context);
    final evidenceLabel = _evidenceLabel;
    final completionHint = _completionHint(state);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              const SizedBox(height: 14),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: step.isCompleted ? AppColors.accent : AppColors.card,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: step.isCompleted
                        ? AppColors.accent
                        : AppColors.border,
                  ),
                ),
                alignment: Alignment.center,
                child: step.isCompleted
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      )
                    : Text(step.icon, style: const TextStyle(fontSize: 14)),
              ),
              if (!widget.isLast)
                Container(
                  width: 2,
                  height: 70,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  color: AppColors.border,
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              borderColor: step.isCompleted
                  ? AppColors.accent.withValues(alpha: 0.3)
                  : _expanded
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    step.title,
                                    style: TextStyle(
                                      color: step.isCompleted
                                          ? AppColors.accent
                                          : AppColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (step.isCompleted)
                                    const Icon(
                                      Icons.verified_rounded,
                                      color: AppColors.accent,
                                      size: 15,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(step.description, style: AppText.body),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            StatusBadge(
                              label: step.deadline,
                              color: step.isCompleted
                                  ? AppColors.accent
                                  : AppColors.warning,
                            ),
                            Icon(
                              _expanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    child: _expanded
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 12),
                              const Divider(color: AppColors.border),
                              const SizedBox(height: 10),
                              _buildStepContext(state),
                              const SizedBox(height: 12),
                              const Text(
                                'Step-by-step checklist',
                                style: AppText.label,
                              ),
                              const SizedBox(height: 8),
                              ...step.documents.map(
                                (document) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    '• $document',
                                    style: AppText.body.copyWith(fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text('Your answer', style: AppText.label),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _answerController,
                                maxLines: 3,
                                decoration: _inputDecoration(
                                  _answerLabel,
                                  hint: _answerHint,
                                ),
                              ),
                              if (evidenceLabel != null) ...[
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _evidenceController,
                                  maxLines: 2,
                                  decoration: _inputDecoration(
                                    evidenceLabel,
                                    hint: _evidenceHint,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              const Text('Need help?', style: AppText.label),
                              const SizedBox(height: 8),
                              _buildHelperActions(state),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: step.isCompleted
                                      ? AppColors.accent.withValues(alpha: 0.08)
                                      : AppColors.warning.withValues(
                                          alpha: 0.08,
                                        ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: step.isCompleted
                                        ? AppColors.accent.withValues(
                                            alpha: 0.18,
                                          )
                                        : AppColors.warning.withValues(
                                            alpha: 0.18,
                                          ),
                                  ),
                                ),
                                child: Text(
                                  step.isCompleted
                                      ? 'Completed automatically because the required answer and supporting progress are saved.'
                                      : completionHint,
                                  style: TextStyle(
                                    color: step.isCompleted
                                        ? AppColors.accent
                                        : AppColors.warning,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              GradientButton(
                                label: step.isCompleted
                                    ? 'Update answer'
                                    : 'Save answer',
                                small: true,
                                onTap: () => _saveStep(state),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormSectionTitle extends StatelessWidget {
  const _FormSectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.title.copyWith(fontSize: 18)),
        const SizedBox(height: 4),
        Text(subtitle, style: AppText.body),
      ],
    );
  }
}

class _FormScaffold extends StatelessWidget {
  const _FormScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.onSave,
    this.saveLabel = 'Save Changes',
    this.showBack = true,
    this.onboardingBackground = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> child;
  final VoidCallback? onSave;
  final String saveLabel;
  final bool showBack;
  final bool onboardingBackground;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          if (onboardingBackground) ...[
            Positioned(
              top: 12,
              right: -70,
              child: AdmitPathLogoWatermark(size: 250, opacity: 0.07),
            ),
            Positioned(
              top: 300,
              left: -110,
              child: AdmitPathLogoWatermark(size: 340, opacity: 0.045),
            ),
            Positioned(
              bottom: 120,
              right: -90,
              child: AdmitPathLogoWatermark(size: 300, opacity: 0.04),
            ),
          ],
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              children: [
                ScreenHeader(
                  title: title,
                  subtitle: subtitle,
                  onBack: showBack ? () => Navigator.pop(context) : null,
                ),
                const SizedBox(height: 20),
                ...child,
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GradientButton(
                    key: const ValueKey('form-save-button'),
                    label: saveLabel,
                    icon: Icons.check_rounded,
                    onTap: onSave,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
