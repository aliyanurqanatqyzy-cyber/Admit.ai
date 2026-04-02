import 'package:flutter/material.dart';

import 'app_state.dart';
import 'design_system.dart';
import 'notification_service.dart';
import 'notifications_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const NotificationsRepository _notificationsRepository =
      NotificationsRepository();

  Stream<NotificationsSnapshot>? _notificationsStream;
  String _streamKey = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.profile.fullName,
    ].join('|');
    if (_notificationsStream == null || _streamKey != nextKey) {
      _streamKey = nextKey;
      _notificationsStream = _notificationsRepository.watchNotifications(state);
    }
  }

  Future<void> _openNotification(
    AppNotificationRecord notification,
    AppState state,
  ) async {
    await _notificationsRepository.markAsRead(notification.documentId);
    if (!mounted) {
      return;
    }

    await openNotificationDestination(
      navigator: Navigator.of(context),
      appState: state,
      payload: NotificationNavigationPayload.fromMap({
        'targetRoute': notification.targetRoute,
        'notificationId': notification.documentId,
        ...notification.payload,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: StreamBuilder<NotificationsSnapshot>(
          stream: _notificationsStream,
          initialData: NotificationsSnapshot.empty(
            userId: state.profile.remoteDocumentId,
          ),
          builder: (context, snapshot) {
            final notificationsSnapshot =
                snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : NotificationsSnapshot.empty(
                    userId: state.profile.remoteDocumentId,
                  );

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              children: [
                ScreenHeader(
                  title: 'Notifications',
                  subtitle:
                      'See deadline reminders, missing-document alerts, and roadmap nudges in one inbox.',
                  onBack: () => Navigator.of(context).pop(),
                  trailing: StatusBadge(
                    label: '${notificationsSnapshot.unreadCount} unread',
                    color: notificationsSnapshot.unreadCount == 0
                        ? AppColors.primary
                        : AppColors.accent,
                  ),
                ),
                const SizedBox(height: 18),
                if (!notificationsSnapshot.usingFirestoreData)
                  const GlassCard(
                    child: Text(
                      'Firebase notifications will appear here once your project config and Cloud Functions are connected.',
                      style: AppText.body,
                    ),
                  ),
                if (!notificationsSnapshot.usingFirestoreData)
                  const SizedBox(height: 14),
                if (notificationsSnapshot.notifications.isEmpty)
                  const GlassCard(child: _EmptyNotificationsState())
                else
                  ...notificationsSnapshot.notifications.map(
                    (notification) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _NotificationInboxCard(
                        notification: notification,
                        onTap: () => _openNotification(notification, state),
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

class _NotificationInboxCard extends StatelessWidget {
  const _NotificationInboxCard({
    required this.notification,
    required this.onTap,
  });

  final AppNotificationRecord notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accentColor = notification.isRead
        ? AppColors.textSecondary
        : _notificationColor(notification.type);

    return GlassCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        style: AppText.title.copyWith(fontSize: 18),
                      ),
                    ),
                    StatusBadge(label: notification.type, color: accentColor),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  notification.message.isEmpty
                      ? 'Open this update to see the next recommended action.'
                      : notification.message,
                  style: AppText.body,
                ),
                const SizedBox(height: 10),
                Text(
                  _formatNotificationTime(notification.createdAt),
                  style: AppText.label,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyNotificationsState extends StatelessWidget {
  const _EmptyNotificationsState();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.notifications_none_rounded,
          color: AppColors.textSecondary,
          size: 28,
        ),
        const SizedBox(height: 10),
        Text(
          'No notifications yet',
          style: AppText.title.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 6),
        const Text(
          'Once you add deadlines, documents, and roadmap progress, AdmitPath will show practical reminders here and via push notifications.',
          style: AppText.body,
        ),
      ],
    );
  }
}

Color _notificationColor(String type) {
  switch (type) {
    case 'deadline':
      return AppColors.warning;
    case 'document':
      return AppColors.accentOrange;
    case 'roadmap':
      return AppColors.primary;
    default:
      return AppColors.accent;
  }
}

String _formatNotificationTime(DateTime value) {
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
