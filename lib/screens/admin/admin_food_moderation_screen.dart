import 'package:flutter/material.dart';

import '../../database/database_helper.dart';

class AdminFoodModerationScreen extends StatefulWidget {
  const AdminFoodModerationScreen({super.key});

  @override
  State<AdminFoodModerationScreen> createState() =>
      _AdminFoodModerationScreenState();
}

class _AdminFoodModerationScreenState extends State<AdminFoodModerationScreen> {
  List<Map<String, dynamic>> _submissions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await DatabaseHelper().getFoodSubmissions();
    if (!mounted) return;
    setState(() => _submissions = data);
  }

  String _timeAgo(String? iso) {
    if (iso == null) return 'Không rõ';
    final dt = DateTime.tryParse(iso);
    if (dt == null) {
      final parts = iso.split(RegExp(r'[\s\/:\-T]'));
      if (parts.length >= 6) {
        try {
          final day = int.parse(parts[0]);
          final month = int.parse(parts[1]);
          final year = int.parse(parts[2]);
          final hour = int.parse(parts[3]);
          final minute = int.parse(parts[4]);
          final second = int.parse(parts[5]);
          final parsedDt = DateTime(year, month, day, hour, minute, second);
          final diff = DateTime.now().difference(parsedDt);
          return _formatDiff(diff);
        } catch (_) {
          return 'Không rõ';
        }
      }
      return 'Không rõ';
    }
    final diff = DateTime.now().difference(dt);
    return _formatDiff(diff);
  }

  String _formatDiff(Duration diff) {
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    return '${diff.inDays} ngày trước';
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'APPROVED':
        return const Color(0xFF1DA35D);
      case 'REJECTED':
        return const Color(0xFFE25151);
      default:
        return const Color(0xFFF9A825);
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'APPROVED':
        return 'Đã duyệt';
      case 'REJECTED':
        return 'Từ chối';
      default:
        return 'Chờ duyệt';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Kiểm duyệt món ăn',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _submissions.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.restaurant_menu_outlined,
                      size: 64,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Không có món ăn nào cần kiểm duyệt',
                      style: TextStyle(color: Colors.grey[600], fontSize: 16),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _submissions.length,
                itemBuilder: (_, i) {
                  final item = _submissions[i];
                  final status = item['status']?.toString() ?? 'PENDING';
                  final submittedAt = item['submitted_at']?.toString();
                  final fullName =
                      item['full_name']?.toString() ?? 'Thành viên';

                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.grey[200]!),
                    ),
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  item['food_name'] ?? 'Không tên',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1A1A),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _getStatusColor(
                                    status,
                                  ).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _getStatusText(status),
                                  style: TextStyle(
                                    color: _getStatusColor(status),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.person_outline,
                                size: 14,
                                color: Colors.grey[600],
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Icon(
                                Icons.access_time,
                                size: 14,
                                color: Colors.grey[600],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _timeAgo(submittedAt),
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: _nutrientItem(
                                  'Calo',
                                  item['calories_per_100g'],
                                  'kcal',
                                ),
                              ),
                              Expanded(
                                child: _nutrientItem(
                                  'Protein',
                                  item['protein_g'],
                                  'g',
                                ),
                              ),
                              Expanded(
                                child: _nutrientItem(
                                  'Carbs',
                                  item['carbs_g'],
                                  'g',
                                ),
                              ),
                              Expanded(
                                child: _nutrientItem('Fat', item['fat_g'], 'g'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    await DatabaseHelper()
                                        .moderateFoodSubmission(
                                          item['submission_id'] as int,
                                          'APPROVED',
                                          reviewer: 'admin',
                                        );
                                    await _load();
                                  },
                                  icon: const Icon(
                                    Icons.check_circle_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Duyệt món'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1DA35D),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('Xác nhận từ chối'),
                                        content: const Text(
                                          'Bạn có chắc chắn muốn từ chối và xóa món ăn này không?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: const Text('Hủy'),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            style: TextButton.styleFrom(
                                              foregroundColor: Colors.red,
                                            ),
                                            child: const Text('Từ chối'),
                                          ),
                                        ],
                                      ),
                                    );

                                    if (confirm == true) {
                                      await DatabaseHelper()
                                          .moderateFoodSubmission(
                                            item['submission_id'] as int,
                                            'REJECTED',
                                            reviewer: 'admin',
                                          );
                                      await _load();
                                    }
                                  },
                                  icon: const Icon(Icons.close, size: 18),
                                  label: const Text('Từ chối'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFE25151),
                                    side: const BorderSide(
                                      color: Color(0xFFE25151),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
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

  Widget _nutrientItem(String label, dynamic value, String unit) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 12)),
        const SizedBox(height: 4),
        Text(
          '${value?.toString() ?? '0'} $unit',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Color(0xFF333333),
          ),
        ),
      ],
    );
  }
}
