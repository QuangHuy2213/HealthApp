import 'package:flutter/material.dart';
import 'screens/login_screen.dart'; // Sửa dòng này: Import màn hình đăng nhập
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notificationService = NotificationService();
  await notificationService.init();
  runApp(const HealthTrackerApp());
}

class HealthTrackerApp extends StatefulWidget {
  const HealthTrackerApp({super.key});

  @override
  State<HealthTrackerApp> createState() => _HealthTrackerAppState();
}

class _HealthTrackerAppState extends State<HealthTrackerApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    NotificationService().setNavigatorKey(_navigatorKey);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Health Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF00C47E), // Màu xanh lá chủ đạo
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00C47E),
          primary: const Color(0xFF00C47E),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F9FA),
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      // SỬA LỖI Ở ĐÂY: Cho ứng dụng chạy vào trang Đăng nhập đầu tiên
      home: const LoginScreen(),
    );
  }
}