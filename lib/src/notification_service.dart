import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'app_state.dart';
import 'firebase_bootstrap.dart';
import 'notifications_repository.dart';

const _admitPathNotificationChannelId = 'admitpath_high_priority';

@pragma('vm:entry-point')
Future<void> admitPathFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  final app = await ensureFirebaseApp();
  if (app == null) {
    return;
  }

  final notificationId = message.data['notificationId'] as String? ?? '';
  if (notificationId.isEmpty) {
    return;
  }

  await FirebaseFirestore.instanceFor(
    app: app,
  ).collection('notifications').doc(notificationId).set({
    'lastDeliveredAt': FieldValue.serverTimestamp(),
    'deliveryState': 'received_background',
  }, SetOptions(merge: true));
}

class NotificationNavigationPayload {
  const NotificationNavigationPayload({
    required this.routeName,
    this.notificationId,
    this.universityId,
    this.deadlineId,
    this.documentType,
  });

  final String routeName;
  final String? notificationId;
  final String? universityId;
  final String? deadlineId;
  final String? documentType;

  factory NotificationNavigationPayload.fromMessage(RemoteMessage message) {
    return NotificationNavigationPayload.fromMap(message.data);
  }

  factory NotificationNavigationPayload.fromMap(Map<String, dynamic> data) {
    final route =
        (data['targetRoute']?.toString() ??
                data['route']?.toString() ??
                data['page']?.toString() ??
                '/notifications')
            .trim();
    return NotificationNavigationPayload(
      routeName: route.isEmpty ? '/notifications' : route,
      notificationId: data['notificationId']?.toString(),
      universityId: data['universityId']?.toString(),
      deadlineId: data['deadlineId']?.toString(),
      documentType: data['documentType']?.toString(),
    );
  }

  factory NotificationNavigationPayload.fromJsonString(String value) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) {
        return NotificationNavigationPayload.fromMap(decoded);
      }
      if (decoded is Map) {
        return NotificationNavigationPayload.fromMap(
          decoded.map((key, item) => MapEntry(key.toString(), item)),
        );
      }
    } catch (_) {}

    return const NotificationNavigationPayload(routeName: '/notifications');
  }

  Map<String, dynamic> toMap() {
    return {
      'targetRoute': routeName,
      if (notificationId != null) 'notificationId': notificationId,
      if (universityId != null) 'universityId': universityId,
      if (deadlineId != null) 'deadlineId': deadlineId,
      if (documentType != null) 'documentType': documentType,
    };
  }

  String toJsonString() => jsonEncode(toMap());
}

Future<void> openNotificationDestination({
  required NavigatorState navigator,
  required AppState appState,
  required NotificationNavigationPayload payload,
}) async {
  if (payload.universityId != null && payload.universityId!.isNotEmpty) {
    appState.selectUniversity(payload.universityId!);
  }

  final currentRoute = ModalRoute.of(navigator.context)?.settings.name;
  if (currentRoute == payload.routeName) {
    return;
  }
  await navigator.pushNamed(payload.routeName);
}

class AdmitPathNotificationService {
  AdmitPathNotificationService({
    required this.navigatorKey,
    this.notificationsRepository = const NotificationsRepository(),
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final NotificationsRepository notificationsRepository;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;
  AppState? _appState;
  bool _initialized = false;
  String _identityKey = '';

  Future<void> initialize(AppState state) async {
    _appState = state;
    state.removeListener(_handleAppStateChanged);
    state.addListener(_handleAppStateChanged);

    if (_initialized || kIsWeb) {
      await _syncTokenWithCurrentIdentity();
      return;
    }

    final app = await ensureFirebaseApp();
    if (app == null) {
      return;
    }

    _initialized = true;
    await _initializeLocalNotifications();

    FirebaseMessaging.onBackgroundMessage(
      admitPathFirebaseMessagingBackgroundHandler,
    );

    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      _handleForegroundMessage,
    );
    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleOpenedMessage,
    );
    _tokenRefreshSubscription = messaging.onTokenRefresh.listen((token) async {
      await _saveDeviceToken(
        token: token,
        permissionStatus: describeNotificationPermissionStatus(
          settings.authorizationStatus,
        ),
      );
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_handleOpenedMessage(initialMessage));
      });
    }

    await _syncTokenWithCurrentIdentity(
      permissionStatus: describeNotificationPermissionStatus(
        settings.authorizationStatus,
      ),
    );
  }

  Future<void> dispose() async {
    _appState?.removeListener(_handleAppStateChanged);
    await _tokenRefreshSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
  }

  Future<void> _initializeLocalNotifications() async {
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
      macOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (response) async {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) {
          return;
        }
        await _openPayload(
          NotificationNavigationPayload.fromJsonString(payload),
        );
      },
    );

    final androidImplementation = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImplementation?.createNotificationChannel(
      const AndroidNotificationChannel(
        _admitPathNotificationChannelId,
        'AdmitPath Alerts',
        description: 'Deadlines, document reminders, and roadmap updates.',
        importance: Importance.max,
      ),
    );
  }

  void _handleAppStateChanged() {
    unawaited(_syncTokenWithCurrentIdentity());
  }

  Future<void> _syncTokenWithCurrentIdentity({String? permissionStatus}) async {
    final state = _appState;
    if (state == null || kIsWeb) {
      return;
    }

    final nextIdentityKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.profile.fullName,
      state.profile.hasCompletedRegistration.toString(),
    ].join('|');
    if (_identityKey == nextIdentityKey && permissionStatus == null) {
      return;
    }

    final app = await ensureFirebaseApp();
    if (app == null) {
      return;
    }

    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.getNotificationSettings();
    final token = await messaging.getToken();
    if (token == null || token.isEmpty) {
      return;
    }

    _identityKey = nextIdentityKey;
    await _saveDeviceToken(
      token: token,
      permissionStatus:
          permissionStatus ??
          describeNotificationPermissionStatus(settings.authorizationStatus),
    );
  }

  Future<void> _saveDeviceToken({
    required String token,
    required String permissionStatus,
  }) async {
    final state = _appState;
    if (state == null) {
      return;
    }

    final userId = await notificationsRepository.resolveUserId(state);
    if (userId == null || userId.isEmpty) {
      return;
    }

    await notificationsRepository.saveDeviceToken(
      userId: userId,
      token: token,
      platform: defaultTargetPlatform.name,
      permissionStatus: permissionStatus,
      accountEmail: state.profile.accountEmail,
      fullName: state.profile.fullName,
    );
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? 'AdmitPath reminder';
    final body =
        notification?.body ??
        (message.data['message'] as String? ??
            message.data['body'] as String? ??
            'You have a new update in your admission plan.');
    final payload = NotificationNavigationPayload.fromMessage(message);

    await _localNotifications.show(
      title.hashCode ^ body.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _admitPathNotificationChannelId,
          'AdmitPath Alerts',
          channelDescription:
              'Deadlines, document reminders, and roadmap updates.',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
      payload: payload.toJsonString(),
    );
  }

  Future<void> _handleOpenedMessage(RemoteMessage message) async {
    final payload = NotificationNavigationPayload.fromMessage(message);
    await _markNotificationRead(payload.notificationId);
    await _openPayload(payload);
  }

  Future<void> _openPayload(NotificationNavigationPayload payload) async {
    final navigator = navigatorKey.currentState;
    final state = _appState;
    if (navigator == null || state == null) {
      return;
    }
    await openNotificationDestination(
      navigator: navigator,
      appState: state,
      payload: payload,
    );
  }

  Future<void> _markNotificationRead(String? notificationId) async {
    if (notificationId == null || notificationId.isEmpty) {
      return;
    }
    await notificationsRepository.markAsRead(notificationId);
  }
}
