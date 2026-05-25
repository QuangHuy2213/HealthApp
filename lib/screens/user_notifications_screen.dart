import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import 'notification_detail_screen.dart';

class UserNotificationsScreen extends StatefulWidget {
  final int userId;

  const UserNotificationsScreen({super.key, required this.userId});

  @override
  State<UserNotificationsScreen> createState() =>
      _UserNotificationsScreenState();
}

class _UserNotificationsScreenState extends State<UserNotificationsScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await DatabaseHelper().getAllNotificationsForUser(
      widget.userId,
    );
    if (!mounted) return;
    setState(() {
      _items = data;
      _loading = false;
    });
  }

  Future<void> _markAllRead() async {
    await DatabaseHelper().markAllUserNotificationsRead(widget.userId);
    await _load();
  }

  Future<void> _openItem(Map<String, dynamic> n) async {
    if (n['type'] == 'personal') {
      final id = (n['id'] as num?)?.toInt();
      if (id != null) {
        await DatabaseHelper().markUserNotificationRead(id);
      }
    }

    // Mở màn hình chi tiết thông báo
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotificationDetailScreen(
          title: n['title']?.toString() ?? 'Thông báo',
          message: n['message']?.toString() ?? '',
          type: n['type']?.toString() ?? 'system',
          createdDate: n['created_at']?.toString() ?? '',
        ),
      ),
    );

    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4FBF7),
      appBar: AppBar(
        title: const Text('Thông báo'),
        backgroundColor: const Color(0xFF0B7A4B),
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _items.isEmpty ? null : _markAllRead,
            child: const Text(
              'Đã đọc hết',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 90),
                        Center(
                          child: Text(
                            'Chưa có thông báo',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
                      itemCount: _items.length,
                      separatorBuilder: (_, i) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final n = _items[i];
                        final isRead = (n['is_read'] as num?)?.toInt() == 1;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _openItem(n),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isRead
                                    ? const Color(0xFFE6EFEA)
                                    : const Color(0xFFBFE9D1),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 16,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isRead
                                        ? const Color(0xFFF1F7F4)
                                        : const Color(0xFFE7F7EE),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    isRead
                                        ? Icons.notifications_none_rounded
                                        : Icons.notifications_active_rounded,
                                    color: const Color(0xFF0B7A4B),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (n['title'] ?? '').toString(),
                                        style: TextStyle(
                                          fontWeight: isRead
                                              ? FontWeight.w600
                                              : FontWeight.w800,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        (n['message'] ?? '').toString(),
                                        style: const TextStyle(
                                          color: Color(0xFF334155),
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: isRead
                                      ? const Color(0xFF94A3B8)
                                      : const Color(0xFF0B7A4B),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
