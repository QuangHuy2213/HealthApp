import 'package:flutter/material.dart';
import 'main_screen.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import 'initial_setup_screen.dart'; // Đã thêm dòng import này
import 'admin/admin_home_screen.dart';
import '../database/database_helper.dart';
import '../services/auth_session_service.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/services.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );
  static const String _googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '',
  );

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isBootstrappingSession = true;
  bool _isGoogleSigningIn = false;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const ['email', 'profile'],
    clientId: _googleClientId.isEmpty ? null : _googleClientId,
    serverClientId: _googleServerClientId.isEmpty
        ? null
        : _googleServerClientId,
  );

  @override
  void initState() {
    super.initState();
    _tryAutoLogin();
  }

  Future<void> _tryAutoLogin() async {
    final rememberCredentials =
        await AuthSessionService().getSavedLoginCredentials();
    final shouldRemember = await AuthSessionService().shouldRememberCredentials();
    if (mounted && shouldRemember && rememberCredentials != null) {
      _emailController.text = rememberCredentials['email'] ?? '';
      _passwordController.text = rememberCredentials['password'] ?? '';
      _rememberMe = true;
    } else if (mounted) {
      _rememberMe = false;
    }

    final remembered = await AuthSessionService().getRememberedSession();
    if (!mounted) return;

    if (remembered == null) {
      setState(() => _isBootstrappingSession = false);
      return;
    }

    final role = (remembered['role'] as String).toLowerCase();
    final isAdmin = role == 'admin';
    final userName = remembered['user_name'] as String;
    final userId = remembered['user_id'] as int;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => isAdmin
            ? AdminHomeScreen(adminName: userName)
            : MainScreen(userName: userName, userId: userId),
      ),
    );
  }

  // Hàm xử lý Đăng nhập với SQLite
  void _login() async {
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();

    // 1. Kiểm tra xem người dùng có để trống ô nhập không
    if (email.isEmpty || password.isEmpty) {
      _showMessage('Vui lòng nhập đầy đủ Email và Mật khẩu!');
      return;
    }

    // 2. Tìm kiếm email này trong database SQLite
    if (email.toLowerCase() == 'admin') {
      email = 'admin';
    }
    Map<String, dynamic>? user = await DatabaseHelper().getUserByEmail(email);

    // 3. Kiểm tra kết quả
    if (user != null) {
      if (user['password_hash'] == password) {
        final isBanned = (user['is_banned'] as num?)?.toInt() == 1;
        if (isBanned) {
          _showMessage(
            'Tài khoản của bạn đang bị khóa. Vui lòng liên hệ quản trị viên.',
          );
          return;
        }

        // LẤY TÊN VÀ ID TỪ DATABASE SQLITE
        String loggedInName = user['full_name'];
        int userId = user['user_id'];
        final role = (user['role']?.toString().toLowerCase() ?? 'user');
        final isAdmin = role == 'admin';

        await AuthSessionService().saveSession(
          rememberMe: _rememberMe,
          userId: userId,
          userName: loggedInName,
          role: role,
          email: email,
        );
        await AuthSessionService().saveLoginCredentials(
          rememberCredentials: _rememberMe,
          email: email,
          password: password,
        );

        // 4. KIỂM TRA HỒ SƠ SỨC KHỎE XEM ĐĐ SETUP CHƯA
        final profile = await DatabaseHelper().getUserProfile(userId);

        if (mounted) {
          if (isAdmin) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => AdminHomeScreen(adminName: loggedInName),
              ),
            );
            return;
          }

          // TH1: Nếu chưa có profile hoặc chưa nhập chiều cao -> Bắt điền thông tin
          if (profile == null || profile['height_cm'] == null) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                // ĐÃ FIX LỖI: Truyền đầy đủ email và fullName vào màn hình Setup
                builder: (context) =>
                    InitialSetupScreen(email: email, fullName: loggedInName),
              ),
            );
          }
          // TH2: Nếu đã nhập đầy đủ rồi -> Vào thẳng App
          else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    MainScreen(userName: loggedInName, userId: userId),
              ),
            );
          }
        }
      } else {
        _showMessage('Sai mật khẩu! Vui lòng thử lại.');
      }
    } else {
      _showMessage('Tài khoản không tồn tại! Vui lòng đăng ký.');
    }
  }

  Future<void> _loginWithGoogle() async {
    if (_isGoogleSigningIn) return;
    setState(() => _isGoogleSigningIn = true);

    try {
      GoogleSignInAccount? account = _googleSignIn.currentUser;
      account ??= await _googleSignIn.signInSilently(suppressErrors: true);
      account ??= await _googleSignIn.signIn();
      if (account == null) return;

      final email = account.email.trim().toLowerCase();
      final displayName = account.displayName?.trim().isNotEmpty == true
          ? account.displayName!.trim()
          : email.split('@').first;

      var user = await DatabaseHelper().getUserByEmail(email);
      if (user == null) {
        await DatabaseHelper().insertUser({
          'full_name': displayName,
          'email': email,
          'password_hash': 'google_auth',
          'role': 'user',
        });
        user = await DatabaseHelper().getUserByEmail(email);
      }

      if (user == null || !mounted) {
        _showMessage('Đăng nhập Google thất bại.');
        return;
      }

      final userId = (user['user_id'] as num).toInt();
      final role = (user['role']?.toString().toLowerCase() ?? 'user');
      final isAdmin = role == 'admin';

      await AuthSessionService().saveSession(
        rememberMe: _rememberMe,
        userId: userId,
        userName: user['full_name']?.toString() ?? displayName,
        role: role,
        email: email,
      );
      await AuthSessionService().saveLoginCredentials(
        rememberCredentials: _rememberMe,
        email: email,
        password: '',
      );

      final profile = await DatabaseHelper().getUserProfile(userId);
      if (!mounted) return;
      if (isAdmin) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                AdminHomeScreen(adminName: user!['full_name'] as String),
          ),
        );
        return;
      }

      if (profile == null || profile['height_cm'] == null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => InitialSetupScreen(
              email: email,
              fullName: user!['full_name']?.toString() ?? displayName,
            ),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MainScreen(
              userName: user!['full_name']?.toString() ?? displayName,
              userId: userId,
            ),
          ),
        );
      }
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      final details = (e.message ?? '').toLowerCase();
      if (code.contains('canceled') ||
          code.contains('cancelled') ||
          code.contains('sign_in_canceled')) {
        _showMessage('Bạn đã hủy đăng nhập Google.');
      } else if (code.contains('network_error') ||
          details.contains('network')) {
        _showMessage('Lỗi mạng khi đăng nhập Google. Vui lòng thử lại.');
      } else if (code.contains('sign_in_failed') ||
          details.contains('sha') ||
          details.contains('developer_error') ||
          details.contains('10')) {
        _showMessage(
          'Google Sign-In chưa cấu hình đúng (package name / SHA-1 / OAuth client).',
        );
      } else {
        _showMessage('Đăng nhập Google thất bại: ${e.message ?? e.code}');
      }
    } catch (_) {
      _showMessage(
        'Không thể đăng nhập Google. Vui lòng kiểm tra cấu hình Google Sign-In.',
      );
    } finally {
      if (mounted) {
        setState(() => _isGoogleSigningIn = false);
      }
    }
  }

  // Hàm hiển thị thông báo lỗi (Màu đỏ)
  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isBootstrappingSession) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00C47E)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA), // Màu nền xám nhạt
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Icon Header (Nút Back giả)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(Icons.arrow_back_ios, size: 20),
                ),
                const SizedBox(height: 20),

                // Tên App
                const Text(
                  'VietHealth 360',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 40),

                // Tiêu đề Lời chào
                const Text(
                  'Chào mừng trở lại!',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Chăm sóc sức khỏe toàn diện mỗi\nngày cùng ứng dụng của chúng tôi.',
                  style: TextStyle(color: Colors.grey, height: 1.5),
                ),
                const SizedBox(height: 30),

                // Form nhập Email
                const Text(
                  'Email',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: 'email@example.com',
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: Colors.grey,
                    ),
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
                  ),
                ),
                const SizedBox(height: 16),

                // Form nhập Mật khẩu
                const Text(
                  'Mật khẩu',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    hintText: '••••••••',
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      color: Colors.grey,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: Colors.grey,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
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
                  ),
                ),

                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(
                      value: _rememberMe,
                      activeColor: const Color(0xFF00C47E),
                      onChanged: (value) {
                        setState(() {
                          _rememberMe = value ?? true;
                        });
                      },
                    ),
                    const Text(
                      'Ghi nhớ đăng nhập',
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                  ],
                ),

                // Nút Quên mật khẩu
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ForgotPasswordScreen(),
                        ),
                      );
                    },
                    child: const Text(
                      'Quên mật khẩu?',
                      style: TextStyle(
                        color: Color(0xFF00C47E),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                // Nút Đăng nhập chính
                ElevatedButton(
                  onPressed: _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00C47E),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Đăng Nhập',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Dải phân cách "HOẶC"
                Row(
                  children: [
                    Expanded(child: Divider(color: Colors.grey.shade300)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'HOẶC',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                    Expanded(child: Divider(color: Colors.grey.shade300)),
                  ],
                ),
                const SizedBox(height: 24),

                // Nút Đăng nhập bằng Google
                OutlinedButton.icon(
                  onPressed: _isGoogleSigningIn ? null : _loginWithGoogle,
                  icon: const Icon(
                    Icons.g_mobiledata,
                    size: 30,
                    color: Colors.red,
                  ),
                  label: Text(
                    _isGoogleSigningIn
                        ? 'Đang đăng nhập...'
                        : 'Đăng nhập với Google',
                    style: const TextStyle(color: Colors.black),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Chuyển sang trang Đăng ký
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Chưa có tài khoản? ',
                      style: TextStyle(color: Colors.grey),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const RegisterScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        'Đăng ký',
                        style: TextStyle(
                          color: Color(0xFF00C47E),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
