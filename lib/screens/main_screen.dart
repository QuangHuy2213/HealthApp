import 'package:flutter/material.dart';
import 'dashboard_screen.dart';
import 'medication_schedule_screen.dart'; // Thêm lại
import 'health_statistics_screen.dart';
import 'nutrition_diary_screen.dart';
import 'profile_screen.dart';
import 'community_feed_screen.dart';
import 'health_chatbot_screen.dart'; // Import HealthChatbotScreen
import '../services/pedometer_service.dart';

class MainScreen extends StatefulWidget {
  final String userName;
  final int userId;
  const MainScreen({
    super.key,
    this.userName = 'Người dùng',
    required this.userId,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  double _fabX = 20;
  double _fabY = 20;

  @override
  void initState() {
    super.initState();
    PedometerService().init(widget.userId);
    // Khởi tạo vị trí FAB mặc định ở góc phải-dưới
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _fabX = MediaQuery.of(context).size.width - 80;
        _fabY = MediaQuery.of(context).size.height - 200;
      });
    });
  }

  @override
  void dispose() {
    PedometerService().stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> widgetOptions = [
      DashboardScreen(
        userName: widget.userName,
        userId: widget.userId,
        currentTabIndex: _selectedIndex,
      ),
      MedicationScheduleScreen(
        userId: widget.userId,
        currentTabIndex: _selectedIndex,
      ), // Đã khôi phục lại ở vị trí thứ 2
      HealthStatisticsScreen(userId: widget.userId, currentTabIndex: _selectedIndex),
      NutritionDiaryScreen(userId: widget.userId),
      CommunityFeedScreen(userId: widget.userId, userName: widget.userName),
      ProfileScreen(userId: widget.userId),
    ];

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(child: widgetOptions[_selectedIndex]),
          Positioned(
            left: _fabX,
            top: _fabY,
            child: Draggable(
              feedback: FloatingActionButton(
                onPressed: () {},
                backgroundColor: const Color(0xFF00C47E).withValues(alpha: 0.8),
                child: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.white,
                ),
              ),
              childWhenDragging: Container(),
              onDragEnd: (details) {
                setState(() {
                  _fabX = details.offset.dx;
                  _fabY = details.offset.dy;
                  // Giới hạn FAB trong màn hình
                  final screenWidth = MediaQuery.of(context).size.width;
                  final screenHeight = MediaQuery.of(context).size.height;
                  if (_fabX < 0) _fabX = 0;
                  if (_fabX > screenWidth - 60) _fabX = screenWidth - 60;
                  if (_fabY < 0) _fabY = 0;
                  if (_fabY > screenHeight - 200) _fabY = screenHeight - 200;
                });
              },
              child: FloatingActionButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => HealthChatbotScreen(userId: widget.userId),
                    ),
                  );
                },
                backgroundColor: const Color(0xFF00C47E),
                child: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.medication_outlined),
            label: 'Thuốc',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart),
            label: 'Sức khỏe',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_outlined),
            label: 'Ăn uống',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.groups_outlined),
            label: 'Cộng đồng',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Cá nhân',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF00C47E),
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed, // Quan trọng khi có 5 tab
        onTap: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}
