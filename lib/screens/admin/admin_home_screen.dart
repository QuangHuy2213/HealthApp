import 'package:flutter/material.dart';
import '../login_screen.dart';
import 'admin_approval_screen.dart';
import 'admin_feedback_screen.dart';
import 'admin_food_database_screen.dart';
import 'admin_food_moderation_screen.dart';
import 'admin_health_content_screen.dart';
import 'admin_medical_alerts_screen.dart';
import 'admin_medication_catalog_screen.dart';
import 'admin_notifications_screen.dart';
import 'admin_stats_screen.dart';
import 'admin_user_management_screen.dart';
import '../../services/auth_session_service.dart';

class AdminHomeScreen extends StatefulWidget {
  final String adminName;
  const AdminHomeScreen({super.key, required this.adminName});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _selected = 0;
  final _searchController = TextEditingController();

  late final List<_AdminNavItem> _items = [
    // Management
    _AdminNavItem(
      group: 'Quản lý',
      title: 'Tổng quan',
      icon: Icons.dashboard_rounded,
      screen: const AdminStatsScreen(),
    ),
    _AdminNavItem(
      group: 'Quản lý',
      title: 'Người dùng',
      icon: Icons.people_alt_rounded,
      screen: const AdminUserManagementScreen(),
    ),
    _AdminNavItem(
      group: 'Quản lý',
      title: 'Cẩm nang',
      icon: Icons.article_rounded,
      screen: const AdminHealthContentScreen(),
    ),
    _AdminNavItem(
      group: 'Quản lý',
      title: 'Thông báo',
      icon: Icons.notifications_active_rounded,
      screen: const AdminNotificationsScreen(),
    ),
    _AdminNavItem(
      group: 'Quản lý',
      title: 'Phản hồi',
      icon: Icons.feedback_rounded,
      screen: const AdminFeedbackScreen(),
    ),

    // Content
    _AdminNavItem(
      group: 'Nội dung',
      title: 'Thực phẩm',
      icon: Icons.restaurant_menu_rounded,
      screen: const AdminFoodDatabaseScreen(),
    ),
    _AdminNavItem(
      group: 'Nội dung',
      title: 'Kiểm duyệt món',
      icon: Icons.fact_check_rounded,
      screen: const AdminFoodModerationScreen(),
    ),
    _AdminNavItem(
      group: 'Nội dung',
      title: 'Duyệt bài đăng',
      icon: Icons.approval_rounded,
      screen: const AdminApprovalScreen(),
    ),

    // Health
    _AdminNavItem(
      group: 'Sức khỏe',
      title: 'Danh mục thuốc',
      icon: Icons.medication_rounded,
      screen: const AdminMedicationCatalogScreen(),
    ),
    _AdminNavItem(
      group: 'Sức khỏe',
      title: 'Cảnh báo y tế',
      icon: Icons.warning_amber_rounded,
      screen: const AdminMedicalAlertsScreen(),
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 980;
        return Scaffold(
          backgroundColor: const Color(0xFFEEF6F1),
          drawer: isWide ? null : _buildDrawer(context),
          body: SafeArea(
            child: Row(
              children: [
                if (isWide) _buildSidebar(context),
                Expanded(
                  child: Column(
                    children: [
                      _buildTopbar(context, isWide: isWide),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Material(
                              color: const Color(0xFFF8FCFA),
                              child: _items[_selected].screen,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopbar(BuildContext context, {required bool isWide}) {
    final adminName = widget.adminName;
    return LayoutBuilder(
      builder: (context, c) {
        final narrow = c.maxWidth < 700;
        final veryNarrow = c.maxWidth < 420;

        Widget brand() {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.health_and_safety_rounded,
                color: Color(0xFF0B7A4B),
              ),
              const SizedBox(width: 8),
              Text(
                veryNarrow ? 'Admin' : 'HealthTracker Admin',
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          );
        }

        Widget searchBox() {
          return SizedBox(
            height: 42,
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: veryNarrow
                    ? 'Tìm kiếm...'
                    : 'Tìm theo tên, email hoặc vai trò...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
              ),
            ),
          );
        }

        Widget systemPill() {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F7EE),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFBFE9D1)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.circle, size: 10, color: Color(0xFF16A34A)),
                SizedBox(width: 6),
                Text(
                  'HỆ THỐNG HOẠT ĐỘNG',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF166534),
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          );
        }

        Widget accountMenu() {
          return PopupMenuButton<String>(
            tooltip: 'Account',
            offset: const Offset(0, 42),
            onSelected: (value) {
              if (value == 'logout') {
                AuthSessionService()
                    .logout(preserveRememberedCredentials: true)
                    .then((_) {
                  if (!context.mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                });
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('Đăng xuất')),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF0B7A4B),
                  child: Text(
                    adminName.isNotEmpty ? adminName[0].toUpperCase() : 'A',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (isWide)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      adminName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                const Icon(Icons.expand_more_rounded),
              ],
            ),
          );
        }

        if (!narrow) {
          // Desktop/tablet wide: single row
          return Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                if (!isWide)
                  IconButton(
                    onPressed: () => Scaffold.of(context).openDrawer(),
                    icon: const Icon(Icons.menu_rounded),
                  ),
                const SizedBox(width: 4),
                brand(),
                const SizedBox(width: 14),
                Expanded(child: searchBox()),
                const SizedBox(width: 12),
                systemPill(),
                const SizedBox(width: 12),
                accountMenu(),
              ],
            ),
          );
        }

        // Mobile: split into two rows to avoid overflow
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  if (!isWide)
                    IconButton(
                      onPressed: () => Scaffold.of(context).openDrawer(),
                      icon: const Icon(Icons.menu_rounded),
                    ),
                  const SizedBox(width: 4),
                  Expanded(child: brand()),
                  const SizedBox(width: 10),
                  accountMenu(),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: searchBox()),
                  if (!veryNarrow) ...[const SizedBox(width: 10), systemPill()],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFFF8FCFA),
      child: SafeArea(
        child: _buildNavList(
          isCompact: false,
          onItemTap: (index) {
            setState(() => _selected = index);
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: Color(0xFFF8FCFA),
        border: Border(right: BorderSide(color: Color(0xFFE6EFEA))),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F7EE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.eco_rounded,
                      color: Color(0xFF0B7A4B),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Quản trị',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: _buildNavList(
                  isCompact: true,
                  onItemTap: (index) => setState(() => _selected = index),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
              child: OutlinedButton.icon(
                onPressed: () {
                  AuthSessionService()
                      .logout(preserveRememberedCredentials: true)
                      .then((_) {
                    if (!context.mounted) return;
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  });
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Đăng xuất'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE6EFEA)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size.fromHeight(44),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavList({
    required bool isCompact,
    required void Function(int index) onItemTap,
  }) {
    final groups = <String, List<MapEntry<int, _AdminNavItem>>>{};
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      (groups[item.group] ??= []).add(MapEntry(i, item));
    }

    final children = <Widget>[];
    for (final entry in groups.entries) {
      children.add(_NavSectionHeader(title: entry.key));
      for (final itemEntry in entry.value) {
        final index = itemEntry.key;
        final item = itemEntry.value;
        final selected = _selected == index;
        children.add(
          _NavTile(
            title: item.title,
            icon: item.icon,
            selected: selected,
            compact: isCompact,
            onTap: () => onItemTap(index),
          ),
        );
      }
      children.add(const SizedBox(height: 10));
    }
    return Column(children: children);
  }
}

class _AdminNavItem {
  final String group;
  final String title;
  final IconData icon;
  final Widget screen;

  _AdminNavItem({
    required this.group,
    required this.title,
    required this.icon,
    required this.screen,
  });
}

class _NavSectionHeader extends StatelessWidget {
  final String title;

  const _NavSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _NavTile({
    required this.title,
    required this.icon,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0B7A4B) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.16)
                      : const Color(0xFFF1F7F4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? Colors.transparent
                        : const Color(0xFFE6EFEA),
                  ),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: selected ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
              if (compact)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: selected ? Colors.white70 : const Color(0xFF94A3B8),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
