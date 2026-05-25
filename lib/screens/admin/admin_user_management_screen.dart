import 'package:flutter/material.dart';
import '../../database/database_helper.dart';

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({super.key});

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String _roleFilter = 'Tất cả';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final users = await DatabaseHelper().getAllUsers();
    if (!mounted) return;
    setState(() {
      _users = users;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredUsers = _users.where((user) {
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        final name = (user['full_name']?.toString().toLowerCase() ?? '');
        final email = (user['email']?.toString().toLowerCase() ?? '');
        if (!name.contains(q) && !email.contains(q)) return false;
      }
      if (_roleFilter == 'Tất cả') return true;
      final role = (user['role']?.toString().toLowerCase() ?? 'user');
      return role == _roleFilter;
    }).toList();

    return Container(
      color: const Color(0xFFF8FCFA),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: LayoutBuilder(
              builder: (context, c) {
                final narrow = c.maxWidth < 560;
                final search = SizedBox(
                  height: 42,
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: narrow
                          ? 'Tìm kiếm...'
                          : 'Tìm theo tên hoặc email...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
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

                if (!narrow) {
                  return Row(
                    children: [
                      const Icon(
                        Icons.people_alt_rounded,
                        color: Color(0xFF0B7A4B),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          "User Management",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      SizedBox(width: 320, child: search),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.people_alt_rounded,
                          color: Color(0xFF0B7A4B),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "User Management",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    search,
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: LayoutBuilder(
              builder: (context, c) {
                final narrow = c.maxWidth < 560;
                final button = FilledButton.icon(
                  onPressed: () => _showUserForm(),
                  icon: const Icon(Icons.person_add_alt_rounded),
                  label: Text(narrow ? 'Thêm' : 'Thêm người dùng'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0B7A4B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );

                if (!narrow) {
                  return Row(
                    children: [
                      Expanded(child: _buildFilter()),
                      const SizedBox(width: 12),
                      button,
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildFilter(),
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: button),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                      children: [
                        ...filteredUsers.map(_buildUserCard),
                        if (filteredUsers.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 48),
                            child: Center(
                              child: Text(
                                'Không có người dùng phù hợp.',
                                style: TextStyle(color: Color(0xFF64748B)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ================= FILTER =================
  Widget _buildFilter() {
    return Wrap(
      spacing: 8,
      children: [
        for (final item in const ['Tất cả', 'user', 'admin'])
          GestureDetector(
            onTap: () => setState(() => _roleFilter = item),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: _roleFilter == item
                    ? const Color(0xFF0B7A4B)
                    : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Text(
                item == 'Tất cả'
                    ? item
                    : item == 'admin'
                    ? 'Admin'
                    : 'User',
                style: TextStyle(
                  color: _roleFilter == item ? Colors.white : Colors.black87,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ================= USER CARD =================
  Widget _buildUserCard(Map<String, dynamic> user) {
    final isBanned = (user['is_banned'] as num?)?.toInt() == 1;
    final role = (user['role']?.toString().toLowerCase() ?? 'user');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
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
      child: Row(
        children: [
          // ===== AVATAR =====
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFF0B7A4B),
            child: Text(
              (user['full_name'] ?? 'U')[0].toUpperCase(),
              style: const TextStyle(color: Colors.white),
            ),
          ),

          const SizedBox(width: 12),

          // ===== INFO =====
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user['full_name'] ?? 'Unknown',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user['email'] ?? '',
                  style: const TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 6),

                Row(
                  children: [
                    _buildBadge(
                      role == 'admin' ? 'Admin' : 'User',
                      role == 'admin' ? Colors.blue : Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    _buildBadge(
                      isBanned ? 'Đã khóa' : 'Hoạt động',
                      isBanned ? Colors.red : Colors.green,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ===== MENU =====
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'edit') {
                _showUserForm(user: user);
              } else if (value == 'role') {
                _showRoleDialog(user);
              } else if (value == 'ban') {
                await DatabaseHelper().updateUserBanStatus(
                  user['user_id'] as int,
                  !isBanned,
                );
              } else if (value == 'delete') {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Xác nhận xóa'),
                    content: Text(
                      'Bạn có chắc muốn xóa người dùng ${user['full_name']}?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Hủy'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Xóa'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await DatabaseHelper().adminDeleteUser(
                    user['user_id'] as int,
                  );
                }
              }
              await _load();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Chỉnh sửa'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'role',
                child: Row(
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Chia quyền'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'ban',
                child: Row(
                  children: [
                    Icon(
                      isBanned
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(isBanned ? 'Mở khóa' : 'Khóa account'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, size: 18, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Xóa người dùng', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showRoleDialog(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chia quyền người dùng'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('User'),
              leading: Radio<String>(
                value: 'user',
                groupValue: user['role'],
                onChanged: (v) async {
                  await DatabaseHelper().updateUserRole(
                    user['user_id'] as int,
                    v!,
                  );
                  if (mounted) Navigator.pop(ctx);
                  _load();
                },
              ),
            ),
            ListTile(
              title: const Text('Admin'),
              leading: Radio<String>(
                value: 'admin',
                groupValue: user['role'],
                onChanged: (v) async {
                  await DatabaseHelper().updateUserRole(
                    user['user_id'] as int,
                    v!,
                  );
                  if (mounted) Navigator.pop(ctx);
                  _load();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showUserForm({Map<String, dynamic>? user}) {
    final nameController = TextEditingController(
      text: user?['full_name'] ?? '',
    );
    final emailController = TextEditingController(text: user?['email'] ?? '');
    final phoneController = TextEditingController(text: user?['phone'] ?? '');
    final passController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
          top: 20,
          left: 20,
          right: 20,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user == null ? 'Thêm người dùng mới' : 'Chỉnh sửa thông tin',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Họ và tên',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
              ),
              if (user == null) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: passController,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (nameController.text.isEmpty ||
                        emailController.text.isEmpty)
                      return;

                    if (user == null) {
                      // Add new
                      await DatabaseHelper().insertUser({
                        'full_name': nameController.text.trim(),
                        'email': emailController.text.trim(),
                        'password_hash': passController.text
                            .trim(), // Trong thực tế cần băm
                        'phone': phoneController.text.trim(),
                        'role': 'user',
                        'created_at': DateTime.now().toIso8601String(),
                      });
                    } else {
                      // Update
                      await DatabaseHelper().adminUpdateUserInfo(
                        userId: user['user_id'] as int,
                        fullName: nameController.text.trim(),
                        email: emailController.text.trim(),
                        phone: phoneController.text.trim(),
                      );
                    }
                    if (mounted) Navigator.pop(ctx, true);
                    _load();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B7A4B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(user == null ? 'Tạo tài khoản' : 'Cập nhật'),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ================= BADGE =================
  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
