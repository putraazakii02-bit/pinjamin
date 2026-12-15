import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme/pinjamin_colors.dart';
import '../widgets/pinjamin_background.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.authService,
    required this.onBack,
  });

  final AuthService authService;
  final VoidCallback onBack;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _notifications = const [];
  String? _errorMessage;
  bool _isLoading = true;
  final Set<String> _markingNotificationIds = {};
  final Map<String, String> _notificationActionErrors = {};

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final notifications = await widget.authService.loadNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error is AuthFailure
            ? error.message
            : 'Notifikasi belum dapat dimuat. Coba lagi.';
        _isLoading = false;
      });
    }
  }

  Future<void> _markNotificationAsRead(AppNotification notification) async {
    if (!notification.isUnread ||
        _markingNotificationIds.contains(notification.id)) {
      return;
    }

    setState(() {
      _markingNotificationIds.add(notification.id);
      _notificationActionErrors.remove(notification.id);
    });

    try {
      final updatedNotification = await widget.authService
          .markNotificationAsRead(notification.id);
      if (!mounted) return;

      setState(() {
        final index = _notifications.indexWhere(
          (item) => item.id == notification.id,
        );
        if (index >= 0) {
          final updatedNotifications = [..._notifications];
          updatedNotifications[index] = updatedNotification;
          _notifications = updatedNotifications;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _notificationActionErrors[notification.id] = error is AuthFailure
            ? error.message
            : 'Notifikasi belum dapat ditandai dibaca. Coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _markingNotificationIds.remove(notification.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PinjaminBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 12),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('notifications.back'),
                      onPressed: widget.onBack,
                      tooltip: 'Kembali ke katalog',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: PinjaminColors.deepInk,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Notifikasi',
                      key: const Key('notifications.title'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontSize: 26),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(
                        key: Key('notifications.loading'),
                        child: CircularProgressIndicator(
                          color: PinjaminColors.deepInk,
                          semanticsLabel: 'Memuat notifikasi',
                        ),
                      )
                    : _errorMessage != null
                    ? _buildError(context)
                    : _notifications.isEmpty
                    ? _buildEmptyState(context)
                    : _buildNotifications(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 46,
              color: PinjaminColors.deepInk,
            ),
            const SizedBox(height: 13),
            Text(
              _errorMessage!,
              key: const Key('notifications.error'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 17),
            FilledButton.icon(
              key: const Key('notifications.retry'),
              onPressed: _loadNotifications,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
              style: FilledButton.styleFrom(
                backgroundColor: PinjaminColors.deepInk,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              size: 48,
              color: PinjaminColors.deepInk,
            ),
            const SizedBox(height: 13),
            Text(
              'Belum ada notifikasi.',
              key: const Key('notifications.empty'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotifications() {
    return ListView.separated(
      key: const Key('notifications.list'),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
      itemCount: _notifications.length,
      itemBuilder: (context, index) {
        final notification = _notifications[index];
        return _NotificationCard(
          notification: notification,
          isMarking: _markingNotificationIds.contains(notification.id),
          actionError: _notificationActionErrors[notification.id],
          onMarkAsRead: () => _markNotificationAsRead(notification),
        );
      },
      separatorBuilder: (context, index) => const SizedBox(height: 12),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.isMarking,
    required this.actionError,
    required this.onMarkAsRead,
  });

  final AppNotification notification;
  final bool isMarking;
  final String? actionError;
  final VoidCallback onMarkAsRead;

  @override
  Widget build(BuildContext context) {
    final isUnread = notification.isUnread;

    return Card(
      key: Key('notifications.item.${notification.id}'),
      color: Colors.white.withValues(alpha: 0.96),
      elevation: 3,
      shadowColor: PinjaminColors.deepInk.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    notification.type.replaceAll('_', ' '),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: PinjaminColors.deepInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                DecoratedBox(
                  key: Key('notifications.item.${notification.id}.status'),
                  decoration: BoxDecoration(
                    color: isUnread
                        ? PinjaminColors.warmSunsetPeach.withValues(alpha: 0.48)
                        : PinjaminColors.softLavenderWhite,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(
                      isUnread ? 'Belum dibaca' : 'Sudah dibaca',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: PinjaminColors.deepInk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              notification.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: PinjaminColors.deepInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              notification.body,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 11),
            Text(
              _formatCreatedAt(notification.createdAt),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: PinjaminColors.deepInk.withValues(alpha: 0.72),
              ),
            ),
            if (isUnread) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                key: Key('notifications.item.${notification.id}.markRead'),
                onPressed: isMarking ? null : onMarkAsRead,
                icon: isMarking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.mark_email_read_outlined),
                label: Text(isMarking ? 'Menyimpan...' : 'Tandai dibaca'),
                style: FilledButton.styleFrom(
                  backgroundColor: PinjaminColors.deepInk,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
            if (actionError != null) ...[
              const SizedBox(height: 8),
              Text(
                actionError!,
                key: Key('notifications.item.${notification.id}.actionError'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: PinjaminColors.deepInk,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatCreatedAt(DateTime value) {
  final date = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');

  return '${twoDigits(date.day)}/${twoDigits(date.month)}/${date.year} '
      '${twoDigits(date.hour)}:${twoDigits(date.minute)}';
}
