import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/email_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    if (_isSending) return;
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty) {
      _showMessage('Vui lòng nhập email đăng ký.');
      return;
    }

    setState(() => _isSending = true);
    try {
      final user = await DatabaseHelper().getUserByEmail(email);
      if (user == null) {
        _showMessage('Email không tồn tại trong hệ thống.');
        return;
      }

      final newPassword = await EmailService().sendForgotPasswordEmail(
        toEmail: email,
      );
      await DatabaseHelper().adminResetPassword(
        (user['user_id'] as num).toInt(),
        newPassword,
      );
      _showMessage(
        'Đã gửi mật khẩu mới về Gmail của bạn.',
        isSuccess: true,
      );
    } catch (_) {
      _showMessage('Gửi email thất bại. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showMessage(String message, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isSuccess ? const Color(0xFF00C47E) : Colors.red,
      ),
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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 20.0), // Thêm padding trên dưới
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 30),
            // Icon hình ổ khóa
            Center(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF00C47E).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_reset, size: 56, color: Color(0xFF00C47E)),
              ),
            ),
            const SizedBox(height: 36),
            const Text(
              'Quên mật khẩu',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text(
              'Vui lòng nhập email của bạn để nhận mã khôi phục mật khẩu. Chúng tôi sẽ gửi hướng dẫn bảo mật đến hộp thư của bạn.',
              style: TextStyle(color: Colors.grey, height: 1.6),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),

            const Text('Email liên kết', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                hintText: 'example@gmail.com',
                hintStyle: TextStyle(color: Colors.grey.shade400),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF00C47E)),
                ),
              ),
            ),
            const SizedBox(height: 32),

            ElevatedButton(
              onPressed: _isSending ? null : _resetPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C47E),
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: _isSending
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text('Gửi mật khẩu mới', style: TextStyle(fontSize: 17, color: Colors.white, fontWeight: FontWeight.bold)),
            ),

            const SizedBox(height: 32),
            Wrap( // Dùng Wrap thay vì Row để tự xuống dòng nếu cần
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                const Text('Bạn đã nhớ mật khẩu? ', style: TextStyle(color: Colors.grey, fontSize: 15)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Text(
                    'Quay lại đăng nhập', 
                    style: TextStyle(color: Color(0xFF00C47E), fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Center(
              child: Text('📞 Cần hỗ trợ? Liên hệ trung tâm trợ giúp', style: TextStyle(color: Colors.grey, fontSize: 13)),
            ),
            const SizedBox(height: 40), // Thêm nhiều padding ở cuối để watermark không che
          ],
        ),
      ),
    );
  }
}