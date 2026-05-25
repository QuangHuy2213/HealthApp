import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../database/database_helper.dart';
import 'login_screen.dart';
import 'edit_profile_screen.dart';
import 'send_feedback_screen.dart';
import '../services/user_provider.dart';
import '../services/auth_session_service.dart';

class ProfileScreen extends StatefulWidget {
  final int userId;
  const ProfileScreen({super.key, required this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoading = true;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await DatabaseHelper().getUserProfile(widget.userId);
    if (!mounted) return;
    if (profile != null) {
      UserProvider().setUser(profile);
    }
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _changeAvatar() async {
    final picked = await showModalBottomSheet<XFile?>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () async {
                final file = await _picker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 75,
                );
                if (context.mounted) Navigator.pop(context, file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              onTap: () async {
                final file = await _picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 75,
                );
                if (context.mounted) Navigator.pop(context, file);
              },
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await DatabaseHelper().updateUserAvatar(widget.userId, picked.path);
    await FileImage(File(picked.path)).evict();
    UserProvider().updateAvatar(picked.path);
    await _loadProfile();
  }

  void _handleLogout() async {
    final preserve = await AuthSessionService().shouldRememberCredentials();
    await AuthSessionService().logout(
      preserveRememberedCredentials: preserve,
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  void _goToEditProfile() async {
    bool? updated = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EditProfileScreen(userId: widget.userId, currentData: UserProvider().currentUser),
      ),
    );
    // Nếu có cập nhật thông tin thành công, load lại giao diện
    if (updated == true) {
      _loadProfile();
    }
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi mật khẩu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: oldCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mật khẩu cũ'),
            ),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
            ),
            TextField(
              controller: confirmCtrl,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Xác nhận mật khẩu mới'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cập nhật'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final oldPassword = oldCtrl.text.trim();
    final newPassword = newCtrl.text.trim();
    final confirm = confirmCtrl.text.trim();
    if (oldPassword.isEmpty || newPassword.isEmpty || confirm.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập đầy đủ thông tin')),
      );
      return;
    }
    if (newPassword != confirm) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mật khẩu mới không khớp xác nhận')),
      );
      return;
    }
    final changed = await DatabaseHelper().changePassword(
      userId: widget.userId,
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed ? 'Đổi mật khẩu thành công' : 'Mật khẩu cũ không chính xác',
        ),
        backgroundColor: changed ? const Color(0xFF00C47E) : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00C47E)),
      );
    }

    return ListenableBuilder(
      listenable: UserProvider(),
      builder: (context, _) {
        final profile = UserProvider().currentUser;
        if (profile == null) return const SizedBox.shrink();

        // Trích xuất dữ liệu từ SQLite
        String name = profile['full_name'] ?? 'Chưa cập nhật tên';
        String email = profile['email'] ?? 'email@example.com';
        String gender = profile['gender'] ?? 'Nam';
        String? avatarPath = profile['avatar_url'] as String?;
        String goal = profile['goal'] ?? 'Giữ dáng'; // Lấy biến Mục tiêu

        double? height = (profile['height_cm'] as num?)?.toDouble();
        double? weight = (profile['current_weight_kg'] as num?)?.toDouble();
    String bmiStr = '--';

    // Tính toán BMI tự động
    if (height != null && height > 0 && weight != null && weight > 0) {
      double heightInMeters = height / 100;
      double bmi = weight / (heightInMeters * heightInMeters);
      bmiStr = bmi.toStringAsFixed(1);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Hồ sơ & Cài đặt',
          style: TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // ==========================================
            // 1. THÔNG TIN CƠ BẢN (Avatar, Tên, Mục tiêu)
            // ==========================================
            Container(
              alignment: Alignment.center,
              margin: const EdgeInsets.only(bottom: 30),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _changeAvatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0E0E0),
                            borderRadius: BorderRadius.circular(45),
                          ),
                          alignment: Alignment.center,
                          child: (avatarPath != null && avatarPath.isNotEmpty)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(45),
                                  child: Image.file(
                                    File(avatarPath),
                                    key: ValueKey(avatarPath),
                                    width: 90,
                                    height: 90,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Text(
                                  gender == 'Nữ' ? '👩‍💼' : '👨‍💻',
                                  style: const TextStyle(fontSize: 40),
                                ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: const Color(0xFF00C47E),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(email, style: const TextStyle(color: Color(0xFF777777))),
                  const SizedBox(height: 10),

                  // Huy hiệu Mục tiêu (Hiển thị biến goal từ Database)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3F2FD),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      'Mục tiêu: $goal',
                      style: const TextStyle(
                        color: Color(0xFF00C47E),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ==========================================
            // 2. BẢNG CHỈ SỐ CƠ THỂ
            // ==========================================
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              margin: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thông tin chỉ số',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 15),

                  _buildRow(
                    Icons.height,
                    'Chiều cao',
                    height != null ? '${height.toInt()} cm' : '--',
                  ),
                  const Divider(
                    color: Color(0xFFF0F0F0),
                    height: 24,
                    thickness: 1,
                  ),
                  _buildRow(
                    Icons.monitor_weight,
                    'Cân nặng',
                    weight != null ? '${weight.toInt()} kg' : '--',
                  ),
                  const Divider(
                    color: Color(0xFFF0F0F0),
                    height: 24,
                    thickness: 1,
                  ),
                  _buildRow(
                    Icons.accessibility_new,
                    'BMI',
                    bmiStr,
                    isPrimary: true,
                  ),
                ],
              ),
            ),

            // ==========================================
            // 3. NÚT CHỨC NĂNG (Gửi phản hồi, v.v)
            // ==========================================
            OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        SendFeedbackScreen(userId: widget.userId),
                  ),
                );
              },
              icon: const Icon(
                Icons.feedback_outlined,
                color: Color(0xFF00C47E),
              ),
              label: const Text(
                'Gửi phản hồi cho ứng dụng',
                style: TextStyle(
                  color: Color(0xFF00C47E),
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 55),
                side: const BorderSide(color: Color(0xFF00C47E)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 15),

            // ==========================================
            // 4. NÚT CẬP NHẬT THÔNG TIN
            // ==========================================
            ElevatedButton.icon(
              onPressed: _goToEditProfile,
              icon: const Icon(Icons.edit, color: Colors.white, size: 20),
              label: const Text(
                'Cập nhật thông tin cá nhân',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C47E),
                minimumSize: const Size(double.infinity, 55),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
              ),
            ),
            const SizedBox(height: 15),
            OutlinedButton.icon(
              onPressed: _changePassword,
              icon: const Icon(Icons.lock_reset, color: Color(0xFF00C47E)),
              label: const Text(
                'Đổi mật khẩu',
                style: TextStyle(
                  color: Color(0xFF00C47E),
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 55),
                side: const BorderSide(color: Color(0xFF00C47E)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 15),

            // ==========================================
            // 4. NÚT ĐĂNG XUẤT
            // ==========================================
            ElevatedButton.icon(
              onPressed: _handleLogout,
              icon: const Icon(Icons.logout, color: Colors.red, size: 20),
              label: const Text(
                'Đăng xuất',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFEBEE),
                minimumSize: const Size(double.infinity, 55),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
        ),
      );
    },
  );}

  // Widget hỗ trợ vẽ từng dòng trong bảng chỉ số
  Widget _buildRow(
    IconData icon,
    String title,
    String value, {
    bool isPrimary = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF00C47E)),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(fontSize: 14)),
          ],
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: isPrimary ? const Color(0xFF00C47E) : Colors.black,
          ),
        ),
      ],
    );
  }
}
