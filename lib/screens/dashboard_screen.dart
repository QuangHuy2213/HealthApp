import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import 'medication_schedule_screen.dart';
import 'user_notifications_screen.dart';
import '../services/notification_service.dart';
import '../widgets/urgent_alert_banner.dart';
import 'health_handbook_screen.dart';

import '../services/user_provider.dart';

import '../services/pedometer_service.dart';
import '../services/health_nudge_service.dart';

class DashboardScreen extends StatefulWidget {
  final String userName;
  final int userId;
  final int currentTabIndex;
  const DashboardScreen({
    super.key,
    required this.userName,
    required this.userId,
    this.currentTabIndex = 0,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = true;

  @override
  void didUpdateWidget(DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Nếu tab hiện tại chuyển về Dashboard, hãy tải lại dữ liệu để đồng bộ
    if (widget.currentTabIndex == 0 && oldWidget.currentTabIndex != 0) {
      _loadDashboardData();
    }
  }

  // Các biến lưu trữ dữ liệu thật từ SQLite
  String _currentName = '';
  String _gender = 'Nam';
  int _stepCount = 0;
  int _stepTarget = 10000;
  double _totalCalories = 0;
  double _burnedCalories = 0;
  double _goalCalories = 2000; // Đã đổi thành biến động để lấy từ Database

  List<Map<String, dynamic>> _todayMedications = [];
  List<Map<String, dynamic>> _activeAlerts = [];
  List<HealthNudge> _healthNudges = [];
  StreamSubscription<int>? _stepsSubscription;
  Timer? _notificationTimer;

  // Biến lưu danh sách ID thuốc đã uống (Hứng từ Database)
  final Set<int> _takenMeds = {};

  @override
  void initState() {
    super.initState();
    _currentName = widget.userName;
    _loadDashboardData();

    // Lắng nghe thay đổi số bước chân thời gian thực
    _stepsSubscription = PedometerService().stepsStream.listen((newSteps) {
      if (mounted) {
        setState(() {
          _stepCount = newSteps;
          _burnedCalories = _stepCount * 0.04;
        });
      }
    });

    // Polling kiểm tra thông báo hệ thống mới từ Admin
    _notificationTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _checkSystemNotifications();
    });
  }

  Future<void> _checkSystemNotifications() async {
    if (!mounted) return;
    final activeNotifications = await DatabaseHelper()
        .getActiveSystemNotifications(widget.userId);
    if (activeNotifications.isNotEmpty) {
      for (var n in activeNotifications) {
        if (!mounted) break;
        _showAdminNotification(n);
      }
    }
  }

  void _showAdminNotification(Map<String, dynamic> notif) {
    void dismiss() {
      if (!mounted) return;
      DatabaseHelper().dismissSystemNotification(
        widget.userId,
        notif['notification_id'],
      );
      Navigator.of(context, rootNavigator: true).pop();
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.campaign_rounded, color: Colors.orange, size: 30),
            const SizedBox(width: 10),
            Expanded(child: Text(notif['title'] ?? 'Thông báo hệ thống')),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.grey),
              onPressed: dismiss,
            ),
          ],
        ),
        content: Text(notif['message'] ?? ''),
        actions: [
          TextButton(
            onPressed: dismiss,
            child: const Text(
              'Đã hiểu',
              style: TextStyle(color: Color(0xFF00C47E)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stepsSubscription?.cancel();
    _notificationTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    String today = DateTime.now().toIso8601String().split('T')[0];
    final db = await DatabaseHelper().database;
    final uid = widget.userId;

    final profile = await DatabaseHelper().getUserProfile(uid);
    if (profile != null) {
      UserProvider().setUser(profile);
    }

    final nutritionLogs = await DatabaseHelper().getNutritionLogs(uid, today);
    double calo = 0;
    for (var item in nutritionLogs) {
      calo += (item['calories_per_serving'] * item['serving_quantity']);
    }

    final stepResult = await db.query(
      'DailySteps',
      where: 'user_id = ? AND recorded_date = ?',
      whereArgs: [uid, today],
    );
    int steps = 0;
    if (stepResult.isNotEmpty) {
      steps = (stepResult.first['step_count'] as num?)?.toInt() ?? 0;
      _stepTarget = (stepResult.first['step_target'] as num?)?.toInt() ?? 10000;
    }

    final medsRaw = await DatabaseHelper().getMedications(uid);
    // Bản sao có thể sửa — kết quả sqflite là read-only, không được removeWhere trực tiếp.
    final meds = medsRaw.map((e) => Map<String, dynamic>.from(e)).toList();

    // MỚI: Lấy danh sách những thuốc đã bấm "Đã uống" hôm nay từ SQLite
    final takenList = await DatabaseHelper().getTakenMedicationsForDate(today);

    // Lấy cảnh báo y tế (chỉ những cảnh báo chưa bị dismiss)
    final activeAlertsRaw = await DatabaseHelper().getActiveMedicalAlerts(uid);
    final activeAlerts =
        activeAlertsRaw.map((e) => Map<String, dynamic>.from(e)).toList();

    // Lấy danh sách health nudges đã bị dismiss hôm nay
    final dismissedNudges = await DatabaseHelper().getDismissedHealthNudges(uid, today);
    final dismissedNudgeKeys = dismissedNudges.map((n) => n['nudge_key'] as String).toSet();

    // Lấy gợi ý sức khỏe thông minh, bỏ qua những đã dismiss hôm nay
    final nudges = await HealthNudgeService().getHealthNudges(
      uid,
      dismissedKeys: dismissedNudgeKeys,
    );

    setState(() {
      if (profile != null) {
        _currentName = profile['full_name'] ?? _currentName;
        _gender = profile['gender'] ?? 'Nam';
        _goalCalories =
            (profile['daily_calorie_goal'] as num?)?.toDouble() ?? 2000.0;
      }
      _totalCalories = calo;
      _stepCount = steps;
      _burnedCalories = _stepCount * 0.04;
      _todayMedications = meds;
      _activeAlerts = activeAlerts;
      _healthNudges = nudges;

      // Xóa bộ nhớ tạm và nạp danh sách đã uống từ DB vào
      _takenMeds.clear();
      _takenMeds.addAll(takenList);

      _isLoading = false;
    });
  }

  Future<void> _dismissAlert(int alertId) async {
    // Lưu vào database thay vì SharedPreferences
    await DatabaseHelper().dismissMedicalAlert(widget.userId, alertId);

    if (!mounted) return;
    setState(() {
      _activeAlerts = _activeAlerts
          .where((a) => (a['alert_id'] as num).toInt() != alertId)
          .toList();
    });
  }

  /// Đóng một health nudge: lưu DB theo key + ngày để sau refresh / đổi tab không hiện lại.
  Future<void> _dismissHealthNudge(HealthNudge nudge) async {
    final today = DateTime.now().toIso8601String().split('T')[0];
    await DatabaseHelper().dismissHealthNudge(widget.userId, nudge.key, today);
    if (!mounted) return;
    setState(() {
      _healthNudges.removeWhere((n) => n.key == nudge.key);
    });
  }

  String _formatDosage(dynamic amount) {
    if (amount == null) return '0';
    double val = (amount as num).toDouble();
    if (val == val.toInt()) {
      return val.toInt().toString();
    }
    return val.toString();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading)
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00C47E)),
      );

    return ListenableBuilder(
      listenable: UserProvider(),
      builder: (context, _) {
        final user = UserProvider().currentUser;
        final displayName = user?['full_name'] ?? _currentName;
        final displayGender = user?['gender'] ?? _gender;
        final displayGoalCalories =
            (user?['daily_calorie_goal'] as num?)?.toDouble() ?? _goalCalories;

        double remainingCalo =
            displayGoalCalories - _totalCalories + _burnedCalories;
        if (remainingCalo < 0) remainingCalo = 0;
        final progressDenominator =
            (displayGoalCalories + _burnedCalories).clamp(1, double.infinity)
                as double;

        return RefreshIndicator(
          onRefresh: _loadDashboardData,
          color: const Color(0xFF00C47E),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(displayName, displayGender),
                const SizedBox(height: 10),
                if (_healthNudges.isNotEmpty) _buildHealthNudges(),
                const SizedBox(height: 20),
                UrgentAlertBanner(
                  alerts: _activeAlerts,
                  onClose: () {
                    if (_activeAlerts.isEmpty) return;
                    final rawId = _activeAlerts.first['alert_id'];
                    final alertId = (rawId as num).toInt();
                    _dismissAlert(alertId);
                  },
                ),
                _buildStepCircle(context),
                const SizedBox(height: 30),
                _buildMedicationReminder(context),
                const SizedBox(height: 20),
                _buildNutritionSummary(
                  context,
                  displayGoalCalories,
                  remainingCalo,
                  progressDenominator,
                ),
                const SizedBox(height: 20),
                _buildHandbookCard(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHealthNudges() {
    return Column(
      children: _healthNudges.map((nudge) {
        IconData icon;
        Color color;
        switch (nudge.type) {
          case 'steps':
            icon = Icons.directions_walk_rounded;
            color = Colors.blue;
            break;
          case 'medication':
            icon = Icons.medication_rounded;
            color = Colors.redAccent;
            break;
          case 'weight':
            icon = Icons.monitor_weight_rounded;
            color = Colors.orange;
            break;
          default:
            icon = Icons.info_outline_rounded;
            color = const Color(0xFF00C47E);
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nudge.title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: color.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      nudge.message,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                onPressed: () => _dismissHealthNudge(nudge),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHandbookCard(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const HealthHandbookScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF00C47E), Color(0xFF00A368)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00C47E).withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.menu_book_rounded, color: Colors.white, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Cẩm nang sức khỏe',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Khám phá các bài viết và mẹo y tế hữu ích',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String displayName, String displayGender) {
    return ListenableBuilder(
      listenable: UserProvider(),
      builder: (context, _) {
        final user = UserProvider().currentUser;
        final name = user?['full_name'] ?? displayName;
        final avatar = user?['avatar_url'];
        final gender = user?['gender'] ?? displayGender;

        return Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22.5,
                    backgroundColor: Colors.grey.shade200,
                    child: (avatar == null || avatar.isEmpty)
                        ? Text(
                            gender == 'Nữ' ? '👩‍💼' : '👨‍💻',
                            style: const TextStyle(fontSize: 24),
                          )
                        : ClipOval(
                            child: avatar.startsWith('http')
                                ? Image.network(
                                    avatar,
                                    key: ValueKey(avatar),
                                    width: 45,
                                    height: 45,
                                    fit: BoxFit.cover,
                                  )
                                : Image.file(
                                    File(avatar),
                                    key: ValueKey(avatar),
                                    width: 45,
                                    height: 45,
                                    fit: BoxFit.cover,
                                  ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chào $name,',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Chúc ngày mới tốt lành!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.notifications_none_rounded),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        UserNotificationsScreen(userId: widget.userId),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildStepCircle(BuildContext context) {
    double stepRatio = _stepCount / _stepTarget;
    if (stepRatio > 1.0) stepRatio = 1.0;

    // Tiêu hao: 1 bước = 0.04 Kcal
    double burnedCalo = _stepCount * 0.04;

    return Center(
      child: Column(
        children: [
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.1),
                  spreadRadius: 5,
                  blurRadius: 15,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 170,
                  height: 170,
                  child: CircularProgressIndicator(
                    value: stepRatio,
                    strokeWidth: 12,
                    backgroundColor: Colors.grey.shade200,
                    color: const Color(0xFF00C47E),
                    strokeCap: StrokeCap.round,
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.directions_walk,
                      color: Color(0xFF00C47E),
                      size: 30,
                    ),
                    Text(
                      _stepCount.toString(),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'Bước chân',
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Mục tiêu $_stepTarget',
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '🔥 Đã đốt cháy: ${burnedCalo.toStringAsFixed(1)} Kcal',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.orange,
              fontSize: 16,
            ),
          ),
          // Nút giả lập bước chân (Theo yêu cầu "biến động")
          TextButton.icon(
            onPressed: () async {
              int newSteps =
                  _stepCount + (100 + (DateTime.now().millisecond % 50));
              await DatabaseHelper().updateDailySteps(widget.userId, newSteps);
              setState(() {
                _stepCount = newSteps;
              });
            },
            icon: const Icon(Icons.add_circle_outline, size: 16),
            label: const Text('Giả lập đi bộ (+100 bước)'),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationReminder(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Nhắc nhở thuốc',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            TextButton(
              // MỚI: Bấm vào "Xem tất cả" sẽ nhảy sang tab Lịch uống thuốc
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        MedicationScheduleScreen(userId: widget.userId),
                  ),
                );
                _loadDashboardData();
              },
              child: const Text(
                'Xem tất cả',
                style: TextStyle(color: Color(0xFF00C47E)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_todayMedications.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.medication_outlined,
                    color: Colors.grey.shade300,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Không có lịch uống thuốc',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hôm nay bạn không có lịch nhắc nào.',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ..._todayMedications.take(2).map((med) {
            final int medId = (med['medication_id'] as num).toInt();
            bool isTaken = _takenMeds.contains(medId);

            // MỚI: Dùng Dismissible để vuốt sang trái/phải để xóa
            return Dismissible(
              key: Key('dashboard_med_$medId'), // Dùng key rõ ràng hơn
              direction:
                  DismissDirection.endToStart, // Chỉ cho vuốt từ Phải sang Trái
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.red.shade400,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.delete_outline,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              onDismissed: (direction) async {
                final int? notifId = (med['notification_id'] as num?)?.toInt();

                // 1. Xóa khỏi UI ngay lập tức để tránh lỗi Dismissible
                setState(() {
                  _todayMedications.removeWhere(
                    (item) => (item['medication_id'] as num).toInt() == medId,
                  );
                });

                try {
                  // 2. Hủy thông báo hệ thống
                  if (notifId != null) {
                    await NotificationService().cancel(notifId);
                  }
                  // 3. Xóa vĩnh viễn trong Database
                  await DatabaseHelper().deleteMedication(medId);

                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Đã xóa ${med['med_name']} khỏi lịch.'),
                      backgroundColor: Colors.red,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                } catch (e) {
                  // Nếu lỗi, load lại để hiện lại thuốc
                  _loadDashboardData();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Không thể xóa thuốc. Vui lòng thử lại.'),
                    ),
                  );
                }
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(color: Colors.grey.shade200, blurRadius: 10),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isTaken
                            ? Colors.grey.shade100
                            : const Color(0xFF00C47E).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.medication,
                        color: isTaken ? Colors.grey : const Color(0xFF00C47E),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTaken ? 'Đã hoàn thành' : 'Lịch uống hôm nay',
                            style: TextStyle(
                              color: isTaken ? Colors.grey : Colors.orange,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${med['med_name']} ${_formatDosage(med['dosage_amount'])} ${med['dosage_unit']}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              decoration: isTaken
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              color: isTaken ? Colors.grey : Colors.black,
                            ),
                          ),
                          Text(
                            med['reminder_time'],
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isTaken
                            ? Colors.grey.shade200
                            : const Color(0xFF00C47E),
                        foregroundColor: isTaken
                            ? Colors.grey.shade500
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 0,
                      ),
                      // MỚI: Khi bấm, gọi Database để lưu vĩnh viễn trạng thái
                      onPressed: isTaken
                          ? null
                          : () async {
                              await DatabaseHelper().markMedicationAsTaken(
                                medId,
                              );
                              setState(() {
                                _takenMeds.add(medId);
                              });
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Đã ghi nhận uống ${med['med_name']}!',
                                  ),
                                  backgroundColor: const Color(0xFF00C47E),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                      icon: Icon(
                        isTaken ? Icons.check : Icons.water_drop_outlined,
                        size: 16,
                      ),
                      label: Text(isTaken ? 'Đã xong' : 'Uống ngay'),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildNutritionSummary(
    BuildContext context,
    double displayGoalCalories,
    double remainingCalo,
    double progressDenominator,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Dinh dưỡng hôm nay',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 10)],
          ),
          child: Column(
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Calo tiêu thụ', style: TextStyle(color: Colors.grey)),
                  Text('Còn lại', style: TextStyle(color: Colors.grey)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(color: Colors.black),
                      children: [
                        TextSpan(
                          text: _totalCalories.toInt().toString(),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextSpan(
                          text: ' / ${displayGoalCalories.toInt()} kcal',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${remainingCalo.toInt()} kcal',
                    style: const TextStyle(
                      color: Color(0xFF00C47E),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tiêu hao từ bước chân',
                    style: TextStyle(color: Colors.grey),
                  ),
                  Text(
                    '+${_burnedCalories.toStringAsFixed(1)} kcal',
                    style: const TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (_totalCalories / progressDenominator).clamp(0, 1),
                backgroundColor: Colors.grey.shade200,
                color: const Color(0xFF00C47E),
                minHeight: 8,
                borderRadius: BorderRadius.circular(10),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
