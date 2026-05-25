import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart'; // Đảm bảo đường dẫn này khớp với project của bạn
import '../services/email_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  bool _obscurePass = true;
  bool _obscureConfirmPass = true;

  // Khởi tạo các controller để lấy dữ liệu từ ô nhập
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // Hàm xử lý Đăng ký và lưu vào SQLite
  void _registerAccount() async {
    String name = _nameController.text.trim();
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();
    String confirmPassword = _confirmPasswordController.text.trim();

    // 1. Kiểm tra rỗng
    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _showMessage('Vui lòng điền đầy đủ thông tin!');
      return;
    }

    // 2. Kiểm tra mật khẩu khớp nhau
    if (password != confirmPassword) {
      _showMessage('Mật khẩu xác nhận không khớp!');
      return;
    }

    try {
      // 3. Tạo Map dữ liệu để insert vào SQLite
      Map<String, dynamic> newUser = {
        'full_name': name,
        'email': email,
        'password_hash': password, // Thực tế nên mã hóa trước khi lưu
        'role': 'user',
      };

      // 4. Gọi hàm insert từ DatabaseHelper
      await DatabaseHelper().insertUser(newUser);
      try {
        await EmailService().sendWelcomeEmail(userName: name, toEmail: email);
      } catch (_) {
        // Không làm fail đăng ký nếu gửi mail chào mừng bị lỗi.
      }

      _showMessage('Đăng ký thành công! Vui lòng đăng nhập.', isSuccess: true);

      // 5. Đợi 1.5 giây để người dùng đọc thông báo rồi tự động quay lại trang Đăng nhập
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) Navigator.pop(context);
      });
    } on DatabaseException catch (e) {
      // sqflite đôi khi không map đủ helper method, nên bắt theo message để chắc chắn.
      final errorText = e.toString().toLowerCase();
      debugPrint('Register DB error: $e');
      if (errorText.contains('unique constraint failed') &&
          errorText.contains('users.email')) {
        _showMessage('Email này đã được sử dụng!');
      } else {
        _showMessage('Đăng ký thất bại, vui lòng thử lại.');
      }
    } catch (e) {
      _showMessage('Đăng ký thất bại, vui lòng thử lại.');
    }
  }

  // Hàm hiển thị thông báo (Snackbar)
  void _showMessage(String message, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess ? const Color(0xFF00C47E) : Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Widget dùng chung để tạo ô nhập liệu cho gọn code
  Widget _buildTextField(
    String label,
    String hint,
    TextEditingController controller, {
    bool isPassword = false,
    bool isObscure = false,
    VoidCallback? toggleObscure,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: isObscure,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(
                      isObscure ? Icons.visibility_off : Icons.visibility,
                      color: Colors.grey,
                    ),
                    onPressed: toggleObscure,
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Đăng ký tài khoản',
          style: TextStyle(
            color: Colors.black,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tham gia VietHealth 360',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Bắt đầu hành trình chăm sóc sức khỏe của bạn\nngay hôm nay.',
              style: TextStyle(color: Colors.grey, height: 1.5),
            ),
            const SizedBox(height: 30),

            _buildTextField(
              'Họ và tên',
              'Nhập họ và tên của bạn',
              _nameController,
            ),
            _buildTextField('Email', 'example@email.com', _emailController),

            _buildTextField(
              'Mật khẩu',
              '••••••••',
              _passwordController,
              isPassword: true,
              isObscure: _obscurePass,
              toggleObscure: () => setState(() => _obscurePass = !_obscurePass),
            ),

            _buildTextField(
              'Xác nhận mật khẩu',
              '••••••••',
              _confirmPasswordController,
              isPassword: true,
              isObscure: _obscureConfirmPass,
              toggleObscure: () =>
                  setState(() => _obscureConfirmPass = !_obscureConfirmPass),
            ),

            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: _registerAccount,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C47E),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Đăng ký ngay',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward, color: Colors.white, size: 20),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Đã có tài khoản? ',
                  style: TextStyle(color: Colors.grey),
                ),
                GestureDetector(
                  onTap: () =>
                      Navigator.pop(context), // Quay lại màn hình đăng nhập
                  child: const Text(
                    'Đăng nhập',
                    style: TextStyle(
                      color: Color(0xFF00C47E),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
