import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';
import '../../core/app_routes.dart';
import '../sos/sos_screen.dart';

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
      date: DateTime.tryParse(
            (row['created_at'] ?? '').toString(),
          )?.toLocal() ??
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

  String selectedFilter = 'All';
  bool _isLoading = true;
  String? _loadError;
  List<SecureNotification> notifications = [];
  RealtimeChannel? _notificationChannel;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _subscribeToNotificationChanges();
  }

  @override
  void dispose() {
    final channel = _notificationChannel;
    if (channel != null) {
      unawaited(_db.removeChannel(channel));
    }
    super.dispose();
  }

  void _subscribeToNotificationChanges() {
    final user = _db.auth.currentUser;
    if (user == null) return;

    _notificationChannel = _db
        .channel('secureu-alerts-list-${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'Notification',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (_) => _loadNotifications(),
        )
        .subscribe();
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final user = _db.auth.currentUser;
      if (user == null) {
        throw Exception('Please log in to view your notifications.');
      }

      final rows = await _db
          .from('Notification')
          .select(
            'notificationID, user_id, title, message, notificationType, created_at, is_read',
          )
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final loaded = rows
          .map(
            (row) => SecureNotification.fromMap(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();

      if (!mounted) return;
      setState(() {
        notifications = loaded;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _isLoading = false;
      });
    }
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

  Future<void> deleteNotification(
    SecureNotification notification,
  ) async {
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
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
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
    if (category.contains('announcement') ||
        title.contains('announcement')) {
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
    if (category.contains('announcement') ||
        title.contains('announcement')) {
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
      backgroundColor: const Color(0xFFF4F7F6),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildPageHeader(),
            _buildFilters(),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: teal),
                    )
                  : _loadError != null
                      ? _buildErrorState()
                      : visible.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              onRefresh: _loadNotifications,
                              color: teal,
                              child: ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  16, 10, 16, 28,
                                ),
                                itemCount: visible.length,
                                separatorBuilder: (_, index) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  return _buildNotificationCard(visible[index]);
                                },
                              ),
                            ),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildPageHeader() {
    return Container(
      height: 174,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF103F3A),
            Color(0xFF14786D),
            Color(0xFF218B79),
          ],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -78,
              right: -40,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.075),
                    width: 25,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -100,
              left: -48,
              child: Container(
                width: 175,
                height: 175,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.045),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(21, 15, 20, 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_rounded,
                              color: Color(0xFFE4F5EF),
                              size: 13,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'IIUM CAMPUS SAFETY',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 42,
                        height: 42,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/SecureU_logo.jpg',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.shield_rounded,
                                color: Color(0xFF14786D),
                                size: 24,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Notifications',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.55,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Stay updated on your campus safety.',
                    style: TextStyle(
                      color: Color(0xFFD5E8E2),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      if (unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: Text(
                            '$unreadCount unread ${unreadCount == 1 ? 'notification' : 'notifications'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (unreadCount > 0)
                        TextButton.icon(
                          onPressed: markAllAsRead,
                          icon: const Icon(
                            Icons.done_all_rounded,
                            size: 13,
                          ),
                          label: const Text('Read all'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.14),
                            textStyle: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.20),
                              ),
                            ),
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
    );
  }

  Widget _buildFilters() {
    const filters = ['All', 'Unread', 'Read'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 3, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFE9EFEC),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: filters.map((filter) {
            final selected = selectedFilter == filter;

            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    selectedFilter = filter;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: selected
                        ? const [
                            BoxShadow(
                              color: Color(0x100D3D35),
                              blurRadius: 7,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      filter,
                      style: TextStyle(
                        color: selected ? navy : const Color(0xFF778580),
                        fontSize: 11,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(SecureNotification notification) {
    final color = notificationColor(notification);
    final isUnread = !notification.isRead;

    return Dismissible(
      key: ValueKey(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => deleteNotification(notification),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.white,
          size: 23,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () async {
            await markAsRead(notification);
            if (!mounted) return;
            _showNotificationDetails(notification);
          },
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isUnread
                    ? color.withValues(alpha: 0.22)
                    : const Color(0xFFE8EFEC),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x080D3D35),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 112,
                  decoration: BoxDecoration(
                    color: isUnread ? color : const Color(0xFFE3EAE7),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(18),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 13, 13, 13),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 43,
                          height: 43,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            notificationIcon(notification),
                            color: color,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      notification.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: navy,
                                        fontSize: 12.2,
                                        height: 1.25,
                                        fontWeight: isUnread
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (isUnread) ...[
                                    const SizedBox(width: 7),
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(top: 4),
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                notification.message,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF687772),
                                  fontSize: 10.5,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  Icon(
                                    Icons.access_time_rounded,
                                    size: 11,
                                    color: const Color(0xFF91A09A),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      formatDate(notification.date),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF87938F),
                                        fontSize: 9,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (isUnread)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.09),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'NEW',
                                        style: TextStyle(
                                          color: color,
                                          fontSize: 8,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFFB2BFBA),
                            size: 19,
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
    );
  }

  void _showNotificationDetails(SecureNotification notification) {
    final color = notificationColor(notification);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(25),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCE5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        notificationIcon(notification),
                        color: color,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            notification.title,
                            style: const TextStyle(
                              color: navy,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatDate(notification.date),
                            style: const TextStyle(
                              color: Color(0xFF87938F),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  notification.message,
                  style: const TextStyle(
                    color: Color(0xFF52615C),
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: FilledButton.styleFrom(
                      backgroundColor: teal,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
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
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 11,
              ),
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
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // BOTTOM NAVIGATION — matches the homepage navigation.
  Widget _buildBottomNavigation() {
    return Container(
      height: 88,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.dashboardSurface,
        boxShadow: [
          BoxShadow(
            color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.09),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            height: 62,
            decoration: BoxDecoration(
              color: AppColors.dashboardSurface,
              borderRadius: BorderRadius.circular(21),
              border: Border.all(color: AppColors.dashboardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  onTap: () => Navigator.popUntil(context, (route) => route.isFirst),
                ),
                _navItem(
                  icon: Icons.description_outlined,
                  label: 'Reports',
                  active: false,
                  onTap: () => Navigator.pushNamed(context, AppRoutes.myReports),
                ),
                const SizedBox(width: 62),
                _navItem(
                  icon: Icons.notifications_none_rounded,
                  label: 'Alerts',
                  active: true,
                  badgeCount: unreadCount,
                  onTap: () {},
                ),
                _navItem(
                  icon: Icons.person_outline_rounded,
                  label: 'Profile',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.profile),
                ),
              ],
            ),
          ),
          Positioned(
            top: -14,
            child: _HoldToSosButton(
              onActivated: () => _showSosDialog(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
    int badgeCount = 0,
  }) {
    final itemColor = active
        ? AppColors.dashboardPrimary
        : AppColors.dashboardMuted;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: SizedBox(
        width: 57,
        height: 60,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 21, color: itemColor),
                if (badgeCount > 0)
                  Positioned(
                    top: -7,
                    right: -10,
                    child: _UnreadNotificationBadge(count: badgeCount),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                color: itemColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSosDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const SosScreen(),
    );
  }

}


// Same four-second press-and-hold SOS control used on the homepage.
class _UnreadNotificationBadge extends StatelessWidget {
  const _UnreadNotificationBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : count.toString();
    return Container(
      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE53945),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }
}

class _HoldToSosButton extends StatefulWidget {
  const _HoldToSosButton({required this.onActivated});

  final VoidCallback onActivated;

  @override
  State<_HoldToSosButton> createState() => _HoldToSosButtonState();
}

class _HoldToSosButtonState extends State<_HoldToSosButton> {
  Timer? _timer;
  double progress = 0;
  bool isHolding = false;
  static const int holdDuration = 4;

  void _startHolding() {
    if (isHolding) return;

    setState(() {
      isHolding = true;
      progress = 0;
    });

    int elapsedMilliseconds = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      elapsedMilliseconds += 50;

      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        progress = elapsedMilliseconds / (holdDuration * 1000);
      });

      if (elapsedMilliseconds >= holdDuration * 1000) {
        timer.cancel();
        setState(() {
          progress = 1;
          isHolding = false;
        });
        widget.onActivated();
      }
    });
  }

  void _stopHolding() {
    if (!isHolding) return;
    _timer?.cancel();
    setState(() {
      isHolding = false;
      progress = 0;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _startHolding(),
      onPointerUp: (_) => _stopHolding(),
      onPointerCancel: (_) => _stopHolding(),
      child: Container(
        height: 65,
        width: 65,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF5361), Color(0xFFB00020), Color(0xFF7D0018)],
          ),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8E001C).withValues(alpha: 0.34),
              blurRadius: 15,
              offset: const Offset(0, 7),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.35),
              blurRadius: 2,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 57,
              width: 57,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 3,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sos, color: Colors.white, size: 27),
                Text(
                  'SOS',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
