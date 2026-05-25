import 'package:flutter/material.dart';
import '../../database/database_helper.dart';

class AdminFeedbackScreen extends StatefulWidget {
  const AdminFeedbackScreen({super.key});

  @override
  State<AdminFeedbackScreen> createState() => _AdminFeedbackScreenState();
}

class _AdminFeedbackScreenState extends State<AdminFeedbackScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _statusFilter = 'OPEN';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final data = await DatabaseHelper().getFeedbacks();

    if (!mounted) return;

    setState(() {
      _items = data;
      _loading = false;
    });
  }

  // ================= STATUS COLOR =================
  Color _getStatusColor(String status) {
    switch (status) {
      case 'OPEN':
        return Colors.orange;
      case 'IN_PROGRESS':
        return Colors.blue;
      case 'RESOLVED':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'OPEN':
        return 'Mở';
      case 'IN_PROGRESS':
        return 'Đang xử lý';
      case 'RESOLVED':
        return 'Hoàn thành';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _items.where((it) {
      final st = (it['status'] ?? 'OPEN').toString();
      return st == _statusFilter;
    }).toList();

    return Container(
      color: const Color(0xFFF8FCFA),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Row(
              children: const [
                Icon(Icons.feedback_rounded, color: Color(0xFF0B7A4B)),
                SizedBox(width: 10),
                Text(
                  "Quản lý phản hồi",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 10,
                children: [
                  _buildStatusChip('OPEN', 'New'),
                  _buildStatusChip('IN_PROGRESS', 'Processing'),
                  _buildStatusChip('RESOLVED', 'Resolved'),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: visible.isEmpty
                        ? _buildEmpty()
                        : ListView.builder(
                            padding:
                                const EdgeInsets.fromLTRB(14, 4, 14, 18),
                            itemCount: visible.length,
                            itemBuilder: (_, i) => _buildCard(visible[i]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String value, String label) {
    final selected = _statusFilter == value;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _statusFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0B7A4B) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFE6EFEA)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
      ),
    );
  }

  // ================= CARD =================
  Widget _buildCard(Map<String, dynamic> item) {
    final status = item['status'] ?? 'OPEN';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EFEA)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ===== TITLE + MENU =====
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  (item['subject'] != null && item['subject'].toString().isNotEmpty)
                      ? item['subject']
                      : (item['type'] ?? '(Không tiêu đề)'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),

              PopupMenuButton<String>(
                onSelected: (value) async {
                  await DatabaseHelper().updateFeedbackStatus(
                    item['feedback_id'] as int,
                    value,
                  );
                  _load();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'OPEN', child: Text('Mở')),
                  PopupMenuItem(
                      value: 'IN_PROGRESS', child: Text('Đang xử lý')),
                  PopupMenuItem(
                      value: 'RESOLVED', child: Text('Hoàn thành')),
                ],
              ),
            ],
          ),

          const SizedBox(height: 8),

          // ===== MESSAGE =====
          Text(
            item['message'] ?? '',
            style: const TextStyle(color: Colors.black87),
          ),

          const SizedBox(height: 12),

          // ===== STATUS BADGE =====
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _getStatusColor(status).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _getStatusText(status),
              style: TextStyle(
                color: _getStatusColor(status),
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= EMPTY =================
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.inbox, size: 60, color: Colors.grey),
          SizedBox(height: 10),
          Text("Chưa có phản hồi", style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}