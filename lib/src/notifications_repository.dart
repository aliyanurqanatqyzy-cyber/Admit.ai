import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_state.dart';
import 'firebase_bootstrap.dart';
import 'profile_repository.dart';

class AppNotificationRecord {
  const AppNotificationRecord({
    required this.documentId,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
    required this.targetRoute,
    required this.payload,
  });

  final String documentId;
  final String userId;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime createdAt;
  final String targetRoute;
  final Map<String, dynamic> payload;

  factory AppNotificationRecord.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) {
    final rawPayload = json['payload'];
    return AppNotificationRecord(
      documentId: documentId,
      userId: (json['userId'] as String? ?? '').trim(),
      title: (json['title'] as String? ?? 'AdmitPath update').trim(),
      message: (json['message'] as String? ?? json['body'] as String? ?? '')
          .trim(),
      type: (json['type'] as String? ?? 'general').trim(),
      isRead: json['isRead'] as bool? ?? json['read'] as bool? ?? false,
      createdAt:
          _notificationDate(
            json['createdAt'] ?? json['date'] ?? json['updatedAt'],
          ) ??
          DateTime.now(),
      targetRoute:
          (json['targetRoute'] as String? ??
                  json['route'] as String? ??
                  json['page'] as String? ??
                  '/notifications')
              .trim(),
      payload: rawPayload is Map<String, dynamic>
          ? Map<String, dynamic>.from(rawPayload)
          : rawPayload is Map
          ? rawPayload.map((key, value) => MapEntry(key.toString(), value))
          : <String, dynamic>{},
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'title': title,
      'message': message,
      'type': type,
      'isRead': isRead,
      'targetRoute': targetRoute,
      'payload': payload,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class NotificationsSnapshot {
  const NotificationsSnapshot({
    required this.notifications,
    required this.userId,
    required this.usingFirestoreData,
  });

  final List<AppNotificationRecord> notifications;
  final String? userId;
  final bool usingFirestoreData;

  factory NotificationsSnapshot.empty({String? userId}) {
    return NotificationsSnapshot(
      notifications: const [],
      userId: userId,
      usingFirestoreData: false,
    );
  }

  int get unreadCount => notifications.where((item) => !item.isRead).length;
}

class NotificationsRepository {
  const NotificationsRepository({
    this.profileRepository = const UserProfileRepository(),
  });

  final UserProfileRepository profileRepository;

  Future<String?> resolveUserId(AppState state) {
    return profileRepository.lookupDocumentId(state.profile);
  }

  Stream<NotificationsSnapshot> watchNotifications(AppState state) async* {
    final userId = await resolveUserId(state);
    final firestore = await _firestore();
    if (userId == null || userId.isEmpty || firestore == null) {
      yield NotificationsSnapshot.empty(userId: userId);
      return;
    }

    yield* firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final notifications =
              snapshot.docs
                  .map(
                    (doc) =>
                        AppNotificationRecord.fromFirestore(doc.id, doc.data()),
                  )
                  .toList()
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return NotificationsSnapshot(
            notifications: notifications,
            userId: userId,
            usingFirestoreData: true,
          );
        });
  }

  Future<bool> markAsRead(String documentId) async {
    final firestore = await _firestore();
    if (firestore == null || documentId.isEmpty) {
      return false;
    }

    await firestore.collection('notifications').doc(documentId).set({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return true;
  }

  Future<bool> saveDeviceToken({
    required String userId,
    required String token,
    required String platform,
    required String permissionStatus,
    required String accountEmail,
    required String fullName,
  }) async {
    final firestore = await _firestore();
    if (firestore == null || userId.isEmpty || token.isEmpty) {
      return false;
    }

    final tokenId = _tokenDocumentId(token);
    await firestore.collection('users').doc(userId).set({
      'userId': userId,
      'email': accountEmail,
      'fullName': fullName,
      'notificationsEnabled': permissionStatus != 'denied',
      'lastKnownPlatform': platform,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await firestore
        .collection('users')
        .doc(userId)
        .collection('devices')
        .doc(tokenId)
        .set({
          'token': token,
          'platform': platform,
          'permissionStatus': permissionStatus,
          'isActive': permissionStatus != 'denied',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'lastSeenAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
    return true;
  }

  Future<bool> deactivateDeviceToken({
    required String userId,
    required String token,
  }) async {
    final firestore = await _firestore();
    if (firestore == null || userId.isEmpty || token.isEmpty) {
      return false;
    }

    await firestore
        .collection('users')
        .doc(userId)
        .collection('devices')
        .doc(_tokenDocumentId(token))
        .set({
          'isActive': false,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
    return true;
  }

  Future<FirebaseFirestore?> _firestore() async {
    final app = await ensureFirebaseApp();
    if (app == null) {
      return null;
    }
    return FirebaseFirestore.instanceFor(app: app);
  }

  String _tokenDocumentId(String token) {
    return base64UrlEncode(utf8.encode(token)).replaceAll('=', '');
  }
}

DateTime? _notificationDate(dynamic value) {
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

String describeNotificationPermissionStatus(Object status) {
  return status is Enum ? status.name : status.toString();
}
