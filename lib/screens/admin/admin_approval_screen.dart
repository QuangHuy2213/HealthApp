import 'package:flutter/material.dart';
import '../../database/database_helper.dart';
import '../../widgets/community_post_card.dart';

class AdminApprovalScreen extends StatefulWidget {
  const AdminApprovalScreen({super.key});

  @override
  State<AdminApprovalScreen> createState() => _AdminApprovalScreenState();
}

class _AdminApprovalScreenState extends State<AdminApprovalScreen> {
  final List<String> _categoryFilters = const [
    'Tất cả',
    'Dinh dưỡng',
    'Tập luyện',
  ];

  final List<Map<String, String>> _statusFilters = const [
    {'label': 'Tất cả', 'value': 'ALL'},
    {'label': 'Chờ duyệt', 'value': 'PENDING'},
    {'label': 'Đã duyệt', 'value': 'APPROVED'},
    {'label': 'Đã từ chối', 'value': 'REJECTED'},
  ];

  String _selectedFilter = 'Tất cả';
  String _selectedStatus = 'PENDING';

  List<Map<String, dynamic>> _posts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    setState(() => _loading = true);

    final data = await DatabaseHelper().getCommunityPostsForAdmin(
      category: _selectedFilter,
      status: _selectedStatus,
    );

    if (!mounted) return;

    setState(() {
      _posts = data;
      _loading = false;
    });
  }

  Future<void> _approve(int postId) async {
    await DatabaseHelper().moderateCommunityPost(postId, 'APPROVED');
    _loadPosts();
  }

  Future<void> _reject(int postId) async {
    await DatabaseHelper().moderateCommunityPost(postId, 'REJECTED');
    _loadPosts();
  }

  Future<void> _delete(int postId) async {
    await DatabaseHelper().adminDeleteCommunityPost(postId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã xóa bài đăng')),
    );
    await _loadPosts();
  }

  Future<void> _clearFiltered() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa dữ liệu'),
        content: Text(
          'Bạn muốn xóa tất cả bài theo bộ lọc hiện tại?\n'
          'Trạng thái: $_selectedStatus\n'
          'Chủ đề: $_selectedFilter',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Xóa'),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
    if (ok != true) return;
    await DatabaseHelper().adminClearCommunityPosts(
      status: _selectedStatus,
      category: _selectedFilter,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã xóa dữ liệu theo bộ lọc')),
    );
    await _loadPosts();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF8FCFA),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded, color: Color(0xFF0B7A4B)),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    "Phê duyệt bài đăng",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _clearFiltered,
                  icon: const Icon(Icons.delete_sweep_rounded, color: Colors.red),
                  label: const Text('Xóa dữ liệu',
                      style: TextStyle(color: Colors.red)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFF5C0C0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadPosts,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                      children: [
                        _buildStatsCard(),
                        const SizedBox(height: 16),
                        _buildFilterSection(
                          title: "Trạng thái",
                          children: _statusFilters.map((status) {
                            final selected = status['value'] == _selectedStatus;
                            return _buildChip(
                              label: status['label']!,
                              selected: selected,
                              onTap: () {
                                setState(() => _selectedStatus = status['value']!);
                                _loadPosts();
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        _buildFilterSection(
                          title: "Chủ đề",
                          children: _categoryFilters.map((value) {
                            final selected = value == _selectedFilter;
                            return _buildChip(
                              label: value,
                              selected: selected,
                              onTap: () {
                                setState(() => _selectedFilter = value);
                                _loadPosts();
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        if (_posts.isEmpty) _buildEmpty(),
                        ..._posts.map((post) {
                          final status = (post['status'] ?? 'PENDING').toString();
                          final isPending = status == 'PENDING';
                          final postId = (post['post_id'] as num).toInt();
                          final canModerateHere = _selectedStatus == 'PENDING';

                          return CommunityPostCard(
                            post: post,
                            adminMode: true,
                            // Chỉ hiện Duyệt/Từ chối khi đang lọc "Chờ duyệt"
                            // (các tab khác như "Tất cả/Đã duyệt/Đã từ chối" chỉ hiện Xóa)
                            onApprove: (canModerateHere && isPending) ? () => _approve(postId) : null,
                            onReject: (canModerateHere && isPending) ? () => _reject(postId) : null,
                            onDelete: () => _delete(postId),
                          );
                        }),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ================= STATS =================
  Widget _buildStatsCard() {
    return Container(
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStat("Tổng", _posts.length.toString()),
          _buildStat("Chờ duyệt",
              _posts.where((e) => e['status'] == 'PENDING').length.toString()),
        ],
      ),
    );
  }

  Widget _buildStat(String title, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(title, style: const TextStyle(color: Colors.grey)),
      ],
    );
  }

  // ================= CHIP =================
  Widget _buildChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0B7A4B) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // ================= FILTER SECTION =================
  Widget _buildFilterSection({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: children),
      ],
    );
  }

  // ================= EMPTY =================
  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: const [
          Icon(Icons.inbox, size: 60, color: Colors.grey),
          SizedBox(height: 10),
          Text("Không có bài đăng",
              style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}