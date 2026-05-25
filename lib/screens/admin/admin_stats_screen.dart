import 'package:flutter/material.dart';
import '../../database/database_helper.dart';

class AdminStatsScreen extends StatefulWidget {
  const AdminStatsScreen({super.key});

  @override
  State<AdminStatsScreen> createState() => _AdminStatsScreenState();
}

class _AdminStatsScreenState extends State<AdminStatsScreen> {
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>> _recentPosts = [];
  List<Map<String, dynamic>> _recentArticles = [];
  int _foodCount = 0;
  int _medCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final db = DatabaseHelper();
    final stats = await db.getAdminOverviewStats();
    final posts = await db.getCommunityPostsForAdmin(status: 'ALL');
    final articles = await db.getHealthArticles();
    final foodCount = await db.getFoodDictionaryCount();
    final medCount = await db.getMedicationDictionaryCount();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _recentPosts = posts.take(5).toList();
      _recentArticles = articles.take(5).toList();
      _foodCount = foodCount;
      _medCount = medCount;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_stats == null || _loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final male = (_stats!['male_count'] as int?) ?? 0;
    final female = (_stats!['female_count'] as int?) ?? 0;
    final total = male + female;

    final maleRatio = total == 0 ? 0.0 : male / total;
    final femaleRatio = total == 0 ? 0.0 : female / total;

    return Container(
      color: const Color(0xFFF8FCFA),
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          children: [
            Row(
              children: const [
                Icon(Icons.analytics_rounded, color: Color(0xFF0B7A4B)),
                SizedBox(width: 10),
                Text(
                  'Dashboard thống kê',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildGridStats(),
            const SizedBox(height: 16),
            _buildGenderChart(maleRatio, femaleRatio),
            const SizedBox(height: 16),
            _buildSection(
              title: 'Bài viết cộng đồng (gần đây)',
              icon: Icons.forum_rounded,
              child: _buildRecentList(
                items: _recentPosts,
                titleOf: (m) => (m['author_name'] ?? 'Thành viên').toString(),
                subtitleOf: (m) => (m['content'] ?? '').toString(),
                trailingOf: (m) =>
                    _statusPill((m['status'] ?? 'PENDING').toString()),
              ),
            ),
            const SizedBox(height: 12),
            _buildSection(
              title: 'Cẩm nang sức khỏe (gần đây)',
              icon: Icons.article_rounded,
              child: _buildRecentList(
                items: _recentArticles,
                titleOf: (m) => (m['title'] ?? '').toString(),
                subtitleOf: (m) => (m['summary'] ?? '').toString(),
              ),
            ),
            const SizedBox(height: 12),
            _buildSection(
              title: 'Danh mục',
              icon: Icons.inventory_2_rounded,
              child: LayoutBuilder(
                builder: (context, c) {
                  final narrow = c.maxWidth < 560;
                  final cards = <Widget>[
                    Expanded(
                      child: _buildCountCard(
                        title: 'Thức ăn',
                        value: _foodCount.toString(),
                        subtitle: 'Mục trong từ điển',
                        icon: Icons.restaurant_menu_rounded,
                        accent: const Color(0xFF16A34A),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildCountCard(
                        title: 'Thuốc',
                        value: _medCount.toString(),
                        subtitle: 'Mục trong danh mục',
                        icon: Icons.medication_rounded,
                        accent: const Color(0xFF0EA5E9),
                      ),
                    ),
                  ];

                  if (!narrow) {
                    return Row(children: cards);
                  }
                  return Column(
                    children: [
                      _buildCountCard(
                        title: 'Thức ăn',
                        value: _foodCount.toString(),
                        subtitle: 'Mục trong từ điển',
                        icon: Icons.restaurant_menu_rounded,
                        accent: const Color(0xFF16A34A),
                      ),
                      const SizedBox(height: 12),
                      _buildCountCard(
                        title: 'Thuốc',
                        value: _medCount.toString(),
                        subtitle: 'Mục trong danh mục',
                        icon: Icons.medication_rounded,
                        accent: const Color(0xFF0EA5E9),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= GRID STATS =================
  Widget _buildGridStats() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 4 : 2;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.4, // Tăng tỷ lệ để tránh tràn
          children: [
            _buildCard(
              "Người dùng hoạt động",
              (_stats!['active_users']).toString(),
              Icons.people,
              Colors.blue,
            ),
            _buildCard(
              "Đăng ký tháng",
              (_stats!['new_users_month']).toString(),
              Icons.person_add,
              Colors.green,
            ),
            _buildCard(
              "Tổng người dùng",
              (_stats!['total_users']).toString(),
              Icons.groups,
              Colors.orange,
            ),
            _buildCard(
              "Tuổi trung bình",
              (_stats!['avg_age'] as double).toStringAsFixed(1),
              Icons.cake,
              Colors.purple,
            ),
          ],
        );
      },
    );
  }

  Widget _buildCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EFEA)),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.15), blurRadius: 15),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EFEA)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF0B7A4B)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _buildRecentList({
    required List<Map<String, dynamic>> items,
    required String Function(Map<String, dynamic>) titleOf,
    required String Function(Map<String, dynamic>) subtitleOf,
    Widget? Function(Map<String, dynamic>)? trailingOf,
  }) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'Chưa có dữ liệu.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      );
    }
    return Column(
      children: [
        for (final it in items) ...[
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              titleOf(it),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              subtitleOf(it),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: trailingOf?.call(it),
          ),
          const Divider(height: 1),
        ],
      ],
    );
  }

  Widget _buildCountCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FCFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6EFEA)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(String status) {
    final s = status.toUpperCase();
    Color bg;
    Color fg;
    String label;
    switch (s) {
      case 'APPROVED':
        bg = const Color(0xFFE7F7EE);
        fg = const Color(0xFF166534);
        label = 'ĐÃ DUYỆT';
        break;
      case 'REJECTED':
        bg = const Color(0xFFFFE8E8);
        fg = const Color(0xFFB91C1C);
        label = 'TỪ CHỐI';
        break;
      default:
        bg = const Color(0xFFFFF7E6);
        fg = const Color(0xFFB45309);
        label = 'CHỜ DUYỆT';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }

  // ================= GENDER CHART =================
  Widget _buildGenderChart(double male, double female) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EFEA)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Tỷ lệ Nam / Nữ",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          // PROGRESS BAR
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                Expanded(
                  flex: (male * 100).round().clamp(0, 100),
                  child: Container(height: 10, color: Colors.blue),
                ),
                Expanded(
                  flex: (female * 100).round().clamp(0, 100),
                  child: Container(height: 10, color: Colors.pink),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Nam ${(male * 100).toStringAsFixed(1)}%"),
              Text("Nữ ${(female * 100).toStringAsFixed(1)}%"),
            ],
          ),
        ],
      ),
    );
  }
}
