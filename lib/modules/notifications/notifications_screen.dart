import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SecureNotification {
  final String id;
  final String title;
  final String message;
  final String category;
  final DateTime date;
  bool isRead;

  SecureNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.date,
    this.isRead = false,
  });

  factory SecureNotification.fromMap(Map<String, dynamic> row) {
    final category = (row['notificationType'] ?? 'General').toString();
    final message = (row['message'] ?? '').toString();
    final storedTitle = (row['title'] ?? '').toString().trim();

    return SecureNotification(
      id: (row['notificationID'] ?? '').toString(),
      title: storedTitle.isNotEmpty
          ? storedTitle
          : _titleFromMessage(category, message),
      message: message,
      category: category,
      date:
          DateTime.tryParse((row['created_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      isRead: row['is_read'] == true,
    );
  }

  static String _titleFromMessage(String category, String message) {
    final lower = message.toLowerCase();

    if (lower.contains('under review')) return 'Report Under Review';
    if (lower.contains('resolved')) return 'Report Resolved';
    if (lower.contains('received')) return 'Report Received';
    if (category.toLowerCase().contains('sos')) return 'SOS Alert Update';
    if (category.toLowerCase().contains('announcement')) {
      return 'Campus Safety Announcement';
    }
    return 'Notification';
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const Color teal = Color(0xFF168F89);
  static const Color navy = Color(0xFF173B39);
  static const Color blue = Color(0xFF2563EB);
  static const Color red = Color(0xFFDC2626);
  static const Color green = Color(0xFF15803D);
  static const Color amber = Color(0xFFD97706);

  final SupabaseClient _db = Supabase.instance.client;
  StreamSubscription<List<Map<String, dynamic>>>? _notificationSubscription;

  String selectedFilter = 'All';
  bool _isLoading = true;
  String? _loadError;
  List<SecureNotification> notifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  // Subscribe to the student's own notification rows. The stream first emits
  // the current rows, then emits updated rows whenever Realtime sends a change.
  Future<void> _loadNotifications() async {
    if (!mounted) return;

    await _notificationSubscription?.cancel();

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final user = _db.auth.currentUser;
      if (user == null) {
        throw Exception('Please log in to view your notifications.');
      }

      final notificationStream = _db
          .from('Notification')
          .stream(primaryKey: ['notificationID'])
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      _notificationSubscription = notificationStream.listen(
        (rows) {
          final loaded = rows
              .map(
                (row) =>
                    SecureNotification.fromMap(Map<String, dynamic>.from(row)),
              )
              .toList();

          if (!mounted) return;
          setState(() {
            notifications = loaded;
            _isLoading = false;
            _loadError = null;
          });
        },
        onError: (Object error) {
          if (!mounted) return;
          setState(() {
            _loadError = error.toString();
            _isLoading = false;
          });
        },
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _isLoading = false;
      });
    }
  }

  // Manual pull-to-refresh remains available as a fallback. Realtime continues
  // listening while this one-off snapshot refreshes the displayed list.
  Future<void> _refreshNotifications() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      _showError('Please log in to view your notifications.');
      return;
    }

    try {
      final rows = await _db
          .from('Notification')
          .select(
            'notificationID, user_id, title, message, notificationType, created_at, is_read',
          )
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final loaded = rows
          .map(
            (row) => SecureNotification.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList();

      if (!mounted) return;
      setState(() {
        notifications = loaded;
      });
    } catch (error) {
      _showError('Could not refresh notifications: $error');
    }
  }

  @override
  void dispose() {
    _notificationSubscription?.cancel();
    super.dispose();
  }

  List<SecureNotification> get filteredNotifications {
    final result = notifications.where((notification) {
      if (selectedFilter == 'Unread') return !notification.isRead;
      if (selectedFilter == 'Read') return notification.isRead;
      return true;
    }).toList();

    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  int get unreadCount =>
      notifications.where((notification) => !notification.isRead).length;

  Future<void> markAllAsRead() async {
    final user = _db.auth.currentUser;
    if (user == null || unreadCount == 0) return;

    try {
      await _db
          .from('Notification')
          .update({'is_read': true})
          .eq('user_id', user.id)
          .eq('is_read', false);

      if (!mounted) return;
      setState(() {
        for (final notification in notifications) {
          notification.isRead = true;
        }
      });
    } catch (error) {
      _showError('Could not update notifications: $error');
    }
  }

  Future<void> markAsRead(SecureNotification notification) async {
    if (notification.isRead) return;

    final user = _db.auth.currentUser;
    if (user == null) return;

    try {
      await _db
          .from('Notification')
          .update({'is_read': true})
          .eq('notificationID', notification.id)
          .eq('user_id', user.id);

      if (!mounted) return;
      setState(() {
        notification.isRead = true;
      });
    } catch (error) {
      _showError('Could not mark this notification as read: $error');
    }
  }

  Future<void> deleteNotification(SecureNotification notification) async {
    final user = _db.auth.currentUser;
    if (user == null) return;

    setState(() {
      notifications.removeWhere((item) => item.id == notification.id);
    });

    try {
      await _db
          .from('Notification')
          .delete()
          .eq('notificationID', notification.id)
          .eq('user_id', user.id);
    } catch (error) {
      await _loadNotifications();
      _showError('Could not delete notification: $error');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  String formatDate(DateTime date) {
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

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${date.day} ${months[date.month - 1]} '
        '${date.year} · $hour:$minute $period';
  }

  Color notificationColor(SecureNotification notification) {
    final category = notification.category.toLowerCase();
    final title = notification.title.toLowerCase();

    if (category.contains('sos') ||
        title.contains('sos') ||
        title.contains('emergency')) {
      return red;
    }
    if (category.contains('announcement') || title.contains('announcement')) {
      return amber;
    }
    if (title.contains('resolved')) return green;
    if (title.contains('review')) return blue;
    if (category.contains('report') || title.contains('report')) {
      return teal;
    }
    return const Color(0xFF64748B);
  }

  IconData notificationIcon(SecureNotification notification) {
    final category = notification.category.toLowerCase();
    final title = notification.title.toLowerCase();

    if (category.contains('sos') ||
        title.contains('sos') ||
        title.contains('emergency')) {
      return Icons.emergency_rounded;
    }
    if (category.contains('announcement') || title.contains('announcement')) {
      return Icons.campaign_rounded;
    }
    if (title.contains('resolved')) return Icons.task_alt_rounded;
    if (title.contains('review')) return Icons.fact_check_rounded;
    if (title.contains('received')) return Icons.mark_email_read_rounded;
    if (category.contains('report') || title.contains('report')) {
      return Icons.description_outlined;
    }
    return Icons.notifications_active_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final visible = filteredNotifications;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: markAllAsRead,
              child: const Text(
                'Read all',
                style: TextStyle(
                  color: teal,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildSummary(),
          _buildFilters(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: teal))
                : _loadError != null
                ? _buildErrorState()
                : visible.isEmpty
                ? _buildEmptyState()
                : RefreshIndicator(
                    onRefresh: _refreshNotifications,
                    color: teal,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(17, 10, 17, 25),
                      itemCount: visible.length,
                      separatorBuilder: (_, index) =>
                          const SizedBox(height: 11),
                      itemBuilder: (context, index) {
                        return _buildNotificationCard(visible[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final total = notifications.length;
    final unread = unreadCount;
    final read = total - unread;

    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 18, 17, 10),
      child: Row(
        children: [
          _summaryCard('All', total, teal),
          const SizedBox(width: 9),
          _summaryCard('Unread', unread, amber),
          const SizedBox(width: 9),
          _summaryCard('Read', read, const Color(0xFF64748B)),
        ],
      ),
    );
  }

  Widget _summaryCard(String title, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: color.withValues(alpha: 0.16)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              title,
              style: const TextStyle(color: Colors.black54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    const filters = ['All', 'Unread', 'Read'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 8, 17, 5),
      child: Row(
        children: filters.map((filter) {
          final selected = selectedFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter),
              selected: selected,
              onSelected: (_) {
                setState(() {
                  selectedFilter = filter;
                });
              },
              selectedColor: teal,
              backgroundColor: Colors.white,
              showCheckmark: false,
              labelStyle: TextStyle(
                color: selected ? Colors.white : navy,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(color: selected ? teal : Colors.grey.shade300),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNotificationCard(SecureNotification notification) {
    final color = notificationColor(notification);
    final tint = color.withValues(alpha: notification.isRead ? 0.055 : 0.12);

    return Dismissible(
      key: ValueKey(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => deleteNotification(notification),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: red,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 25),
      ),
      child: InkWell(
        onTap: () async {
          await markAsRead(notification);
          if (!mounted) return;
          _showNotificationDetails(notification);
        },
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: notification.isRead ? Colors.white : tint,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: notification.isRead
                  ? color.withValues(alpha: 0.20)
                  : color.withValues(alpha: 0.55),
              width: notification.isRead ? 1 : 1.3,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  notificationIcon(notification),
                  color: color,
                  size: 23,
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
                            style: const TextStyle(
                              color: navy,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (!notification.isRead)
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      notification.message,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: color.withValues(alpha: 0.85),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          formatDate(notification.date),
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 10,
                          ),
                        ),
                        const Spacer(),
                        if (!notification.isRead)
                          Text(
                            'UNREAD',
                            style: TextStyle(
                              color: color,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationDetails(SecureNotification notification) {
    final color = notificationColor(notification);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          icon: Icon(notificationIcon(notification), color: color, size: 35),
          title: Text(
            notification.title,
            style: const TextStyle(
              color: navy,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
            textAlign: TextAlign.center,
          ),
          content: Text(
            notification.message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close', style: TextStyle(color: teal)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 55,
              color: Colors.grey.shade500,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load notifications',
              style: TextStyle(
                color: navy,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 11),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _loadNotifications,
              style: ElevatedButton.styleFrom(
                backgroundColor: teal,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.notifications_off_outlined,
            size: 60,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 14),
          const Text(
            'No notifications yet',
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Updates about your reports will appear here.',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
