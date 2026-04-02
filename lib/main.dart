import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/ai_guidance_screen.dart';
import 'src/app_state.dart';
import 'src/auth_flow.dart';
import 'src/deadlines_screen.dart';
import 'src/design_system.dart';
import 'src/firebase_bootstrap.dart';
import 'src/notification_service.dart';
import 'src/notifications_screen.dart';
import 'src/screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  await ensureFirebaseApp();
  final prefs = await SharedPreferences.getInstance();
  final appState = AppState.fromPrefs(prefs);
  final navigatorKey = GlobalKey<NavigatorState>();
  final notificationService = AdmitPathNotificationService(
    navigatorKey: navigatorKey,
  );
  runApp(
    AdmitlyApp(
      appState: appState,
      navigatorKey: navigatorKey,
      notificationService: notificationService,
    ),
  );
}

class AdmitlyApp extends StatefulWidget {
  const AdmitlyApp({
    super.key,
    required this.appState,
    required this.navigatorKey,
    required this.notificationService,
  });

  final AppState appState;
  final GlobalKey<NavigatorState> navigatorKey;
  final AdmitPathNotificationService notificationService;

  @override
  State<AdmitlyApp> createState() => _AdmitlyAppState();
}

class _AdmitlyAppState extends State<AdmitlyApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.notificationService.initialize(widget.appState);
    });
  }

  @override
  void dispose() {
    widget.notificationService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateProvider(
      notifier: widget.appState,
      child: MaterialApp(
        navigatorKey: widget.navigatorKey,
        title: 'AdmitPath',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Sora',
          scaffoldBackgroundColor: AppColors.bg,
          colorScheme: const ColorScheme.dark(
            primary: AppColors.primary,
            secondary: AppColors.accent,
            surface: AppColors.surface,
            error: AppColors.error,
          ),
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: AppColors.surface,
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => const SplashScreen(),
          '/auth': (context) => const AuthScreen(),
          '/register': (context) => const AuthScreen(),
          '/onboarding': (context) => const OnboardingScreen(),
          '/home': (context) => const HomeScreen(),
          '/match': (context) => const MatchScreen(),
          '/roadmap': (context) => const RoadmapScreen(),
          '/tracker': (context) => const TrackerScreen(),
          '/edit-profile': (context) => const EditProfileScreen(),
          '/edit-goals': (context) => const EditGoalsScreen(),
          '/manage-progress': (context) => const ManageProgressScreen(),
          '/saved-universities': (context) => const SavedUniversitiesScreen(),
          '/deadlines': (context) => const DeadlinesScreen(),
          '/notifications': (context) => const NotificationsScreen(),
          '/ai-guidance': (context) => const AiGuidanceScreen(),
        },
      ),
    );
  }
}
