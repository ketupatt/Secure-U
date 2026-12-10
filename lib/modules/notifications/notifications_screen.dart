
import 'package:flutter/material.dart';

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
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState
    extends State<NotificationsScreen> {

  static const Color teal = Color(0xFF168F89);
  static const Color navy = Color(0xFF173B39);
  static const Color gold = Color(0xFFDDAA24);

  String selectedFilter = 'All';

  final List<SecureNotification> notifications = [
    SecureNotification(
      id: 'N01',
      title: 'Report Under Review',
      message:
          'Your incident report SU-2026-001 is now under review by OSEM.',
      category: 'Reports',
      date: DateTime(2026, 12, 11, 10, 30),
      isRead: false,
    ),
    SecureNotification(
      id: 'N02',
      title: 'SOS Alert Update',
      message:
          'Your emergency alert has been received. OSEM can review your emergency case.',
      category: 'SOS',
      date: DateTime(2026, 12, 11, 9, 15),
      isRead: false,
    ),
    SecureNotification(
      id: 'N03',
      title: 'Report Resolved',
      message:
          'Your incident report SU-2025-002 has been successfully resolved.',
      category: 'Reports',
      date: DateTime(2026, 12, 10, 14, 0),
      isRead: true,
    ),
    SecureNotification(
      id: 'N04',
      title: 'Campus Safety Announcement',
      message:
          'Please remain alert and report suspicious activities around campus.',
      category: 'Announcement',
      date: DateTime(2026, 12, 10, 11, 0),
      isRead: true,
    ),
    SecureNotification(
      id: 'N05',
      title: 'Report Received',
      message:
          'OSEM has received your submitted incident report.',
      category: 'Reports',
      date: DateTime(2026, 12, 9, 16, 30),
      isRead: true,
    ),
  ];

  List<SecureNotification> get filteredNotifications {
    final result = notifications.where((notification) {
      if (selectedFilter == 'Unread') {
        return !notification.isRead;
      }

      if (selectedFilter == 'Read') {
        return notification.isRead;
      }

      return true;
    }).toList();

    result.sort((a, b) => b.date.compareTo(a.date));

    return result;
  }

  int get unreadCount =>
      notifications.where((n) => !n.isRead).length;

  void markAllAsRead() {
    setState(() {
      for (final notification in notifications) {
        notification.isRead = true;
      }
    });
  }

  void markAsRead(SecureNotification notification) {
    setState(() {
      notification.isRead = true;
    });
  }

  void deleteNotification(SecureNotification notification) {
    setState(() {
      notifications.remove(notification);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notification deleted'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  String formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${date.day} ${months[date.month - 1]} '
        '${date.year} · $hour:$minute $period';
  }


IconData notificationIcon(SecureNotification notification) {
  switch (notification.category) {
    case 'Reports':
      if (notification.title.toLowerCase().contains('resolved')) {
        return Icons.task_alt_rounded;
      }
      return Icons.description_outlined;

    case 'SOS':
      return Icons.emergency_rounded;

    case 'Announcement':
      return Icons.campaign_rounded;

    default:
      return Icons.notifications_outlined;
  }
}


  Color notificationColor(String category) {
    switch (category) {
      case 'Reports':
        return teal;
      case 'SOS':
        return const Color(0xFFD34A4A);
      case 'Announcement':
        return const Color(0xFFD68B22);
      default:
        return Colors.grey;
    }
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
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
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
            child: visible.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      17, 10, 17, 25,
                    ),
                    itemCount: visible.length,
                    separatorBuilder: (_, index) =>
                        const SizedBox(height: 11),
                    itemBuilder: (context, index) {
                      return _buildNotificationCard(
                        visible[index],
                      );
                    },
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
          _summaryCard('Unread', unread, gold),
          const SizedBox(width: 9),
          _summaryCard('Read', read, const Color(0xFF687A94)),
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
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 11,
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
              side: BorderSide(
                color: selected ? teal : Colors.grey.shade300,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNotificationCard(
    SecureNotification notification,
  ) {
    final color = notificationColor(notification.category);

    return Dismissible(
      key: ValueKey(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        deleteNotification(notification);
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(
          Icons.delete_outline,
          color: Colors.white,
          size: 25,
        ),
      ),
      child: InkWell(
        onTap: () {
          markAsRead(notification);
          _showNotificationDetails(notification);
        },
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: notification.isRead
                ? Colors.white
                : const Color(0xFFF0FAF8),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: notification.isRead
                  ? Colors.grey.shade200
                  : const Color(0xFFB9DFD9),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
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
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: teal,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      notification.message,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 9),

                    Text(
                      formatDate(notification.date),
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 10,
                      ),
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

  void _showNotificationDetails(
    SecureNotification notification,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          icon: Icon(
  notificationIcon(notification),
  color: notificationColor(notification.category),
  size: 35,
),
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
            style: const TextStyle(
              fontSize: 13,
              height: 1.6,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Close',
                style: TextStyle(color: teal),
              ),
            ),
          ],
        );
      },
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
            'No notifications found',
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'You are all caught up!',
            style: TextStyle(
              color: Colors.black54,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
