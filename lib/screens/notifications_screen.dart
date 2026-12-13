
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';

  List<dynamic> notifications = [];
  int unreadCount = 0;
  bool isLoading = true;
  bool isMarkingAll = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchNotifications();
  }

  Future<String> getToken() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Please log in again.');
    }

    final token = await user.getIdToken(true);

    if (token == null) {
      throw Exception('Could not authenticate your account.');
    }

    return token;
  }

  Future<void> fetchNotifications() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    try {
      final token = await getToken();

      final response = await http.get(
        Uri.parse('$baseUrl/notifications'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw Exception(
          data is Map
              ? data['detail']?.toString() ?? 'Could not load notifications.'
              : 'Could not load notifications.',
        );
      }

      if (!mounted) return;

      setState(() {
        notifications = data['notifications'] ?? [];
        unreadCount = data['unread_count'] ?? 0;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      final token = await getToken();

      final response = await http.patch(
        Uri.parse('$baseUrl/notifications/$notificationId/read'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        final data = jsonDecode(response.body);
        throw Exception(
          data is Map
              ? data['detail']?.toString() ?? 'Could not update notification.'
              : 'Could not update notification.',
        );
      }

      await fetchNotifications();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  Future<void> markAllAsRead() async {
    if (unreadCount == 0 || isMarkingAll) return;

    setState(() {
      isMarkingAll = true;
    });

    try {
      final token = await getToken();

      final response = await http.patch(
        Uri.parse('$baseUrl/notifications/read-all'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        final data = jsonDecode(response.body);
        throw Exception(
          data is Map
              ? data['detail']?.toString() ?? 'Could not update notifications.'
              : 'Could not update notifications.',
        );
      }

      await fetchNotifications();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isMarkingAll = false;
        });
      }
    }
  }

  IconData getNotificationIcon(String type) {
    switch (type) {
      case 'booking_confirmed':
        return Icons.check_circle_outline_rounded;
      case 'new_booking':
        return Icons.person_add_alt_1_rounded;
      case 'booking_cancelled':
        return Icons.event_busy_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Color getNotificationColor(String type) {
    switch (type) {
      case 'booking_confirmed':
        return Colors.green;
      case 'new_booking':
        return WeRideColors.primary;
      case 'booking_cancelled':
        return Colors.red;
      default:
        return WeRideColors.textSecondary;
    }
  }

  String formatDate(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return '';

    final localDate = date.toLocal();
    final now = DateTime.now();
    final difference = now.difference(localDate);

    if (difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }
    if (difference.inHours < 24) {
      return '${difference.inHours} hr ago';
    }
    if (difference.inDays == 1) return 'Yesterday';

    return '${localDate.day}/${localDate.month}/${localDate.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WeRideColors.background,
      appBar: AppBar(
        backgroundColor: WeRideColors.background,
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: WeRideColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconTheme: const IconThemeData(
          color: WeRideColors.textPrimary,
        ),
        actions: [
          if (notifications.isNotEmpty)
            TextButton(
              onPressed: unreadCount == 0 || isMarkingAll
                  ? null
                  : markAllAsRead,
              child: isMarkingAll
                  ? const SizedBox(
                      height: 17,
                      width: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Mark all read'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: fetchNotifications,
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: WeRideColors.primary,
                ),
              )
            : errorMessage != null
                ? ListView(
                    children: [
                      const SizedBox(height: 130),
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 48,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 15),
                      Center(
                        child: ElevatedButton(
                          onPressed: fetchNotifications,
                          child: const Text('Try again'),
                        ),
                      ),
                    ],
                  )
                : notifications.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 145),
                          Icon(
                            Icons.notifications_none_rounded,
                            size: 58,
                            color: WeRideColors.primaryLight,
                          ),
                          SizedBox(height: 15),
                          Center(
                            child: Text(
                              'No notifications yet',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: WeRideColors.textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(height: 7),
                          Center(
                            child: Text(
                              'Your ride updates will appear here.',
                              style: TextStyle(
                                color: WeRideColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              left: 4,
                              bottom: 14,
                            ),
                            child: Text(
                              unreadCount == 0
                                  ? 'You are all caught up.'
                                  : '$unreadCount unread notification${unreadCount == 1 ? '' : 's'}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: WeRideColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          ...notifications.map((item) {
                            final notification =
                                Map<String, dynamic>.from(item as Map);

                            final type =
                                notification['type']?.toString() ?? '';
                            final title =
                                notification['title']?.toString() ?? 'Update';
                            final message =
                                notification['message']?.toString() ?? '';
                            final id =
                                notification['id']?.toString() ?? '';
                            final isRead =
                                notification['is_read'] == true;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: isRead
                                    ? Colors.white
                                    : WeRideColors.lavender.withValues(
                                        alpha: 0.65,
                                      ),
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: isRead
                                      ? WeRideColors.border
                                      : WeRideColors.primaryLight,
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(17),
                                onTap: isRead || id.isEmpty
                                    ? null
                                    : () => markAsRead(id),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        height: 43,
                                        width: 43,
                                        decoration: BoxDecoration(
                                          color: getNotificationColor(type)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(13),
                                        ),
                                        child: Icon(
                                          getNotificationIcon(type),
                                          color: getNotificationColor(type),
                                          size: 23,
                                        ),
                                      ),
                                      const SizedBox(width: 13),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    title,
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: WeRideColors
                                                          .textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                if (!isRead)
                                                  Container(
                                                    height: 8,
                                                    width: 8,
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: WeRideColors
                                                          .primary,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              message,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                height: 1.45,
                                                color: WeRideColors
                                                    .textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 9),
                                            Text(
                                              formatDate(
                                                notification['created_at'],
                                              ),
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: WeRideColors
                                                    .textSecondary,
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
                          }),
                        ],
                      ),
      ),
    );
  }
}
