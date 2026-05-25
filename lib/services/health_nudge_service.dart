import '../database/database_helper.dart';

class HealthNudge {
  final String title;
  final String message;
  final String type; // 'steps', 'medication', 'weight'
  final String key; // Unique key for dismissal

  HealthNudge({
    required this.title,
    required this.message,
    required this.type,
    required this.key,
  });
}

class HealthNudgeService {
  static final HealthNudgeService _instance = HealthNudgeService._internal();
  factory HealthNudgeService() => _instance;
  HealthNudgeService._internal();

  Future<List<HealthNudge>> getHealthNudges(
    int userId, {
    Set<String> dismissedKeys = const {},
  }) async {
    List<HealthNudge> nudges = [];
    final db = DatabaseHelper();
    final now = DateTime.now();
    final todayStr = now.toIso8601String().split('T')[0];

    // 1. Kiểm tra bước chân
    final steps = await db.getStepsForDate(userId, todayStr);
    final target = await db.getStepTargetForDate(userId, todayStr);

    // Nếu sau 4 giờ chiều và bước chân chưa đạt 50% mục tiêu
    if (now.hour >= 16 && steps < (target * 0.5)) {
      final nudgeKey = 'steps_$todayStr';
      if (!dismissedKeys.contains(nudgeKey)) {
        nudges.add(HealthNudge(
          title: 'Vận động một chút nào!',
          message:
              'Bạn mới đi được $steps bước, còn khá xa so với mục tiêu $target. Hãy đi bộ một chút nhé!',
          type: 'steps',
          key: nudgeKey,
        ));
      }
    }

    // 2. Kiểm tra thuốc chưa uống
    final pendingMeds = await db.getPendingMedicationsForToday(userId);
    if (pendingMeds.isNotEmpty) {
      // Tìm thuốc đã quá giờ uống
      for (var med in pendingMeds) {
        final timeStr = med['reminder_time'] as String;
        final parts = timeStr.split(':');
        final medTime = DateTime(
          now.year,
          now.month,
          now.day,
          int.parse(parts[0]),
          int.parse(parts[1]),
        );

        if (now.isAfter(medTime)) {
          final nudgeKey = 'medication_${med['medication_id']}_$todayStr';
          if (!dismissedKeys.contains(nudgeKey)) {
            nudges.add(HealthNudge(
              title: 'Quên uống thuốc kìa!',
              message:
                  'Bạn chưa ghi nhận đã uống ${med['med_name']} lúc ${med['reminder_time']}. Đừng quên nhé!',
              type: 'medication',
              key: nudgeKey,
            ));
          }
        }
      }
    }

    // 3. Kiểm tra cân nặng đột biến (trong 3 lần ghi nhận gần nhất)
    final recentWeights = await db.getRecentWeights(userId, 3);
    if (recentWeights.length >= 2) {
      final latest = (recentWeights[0]['weight_kg'] as num).toDouble();
      final previous = (recentWeights[1]['weight_kg'] as num).toDouble();
      final diff = (latest - previous).abs();

      if (diff >= 1.0) {
        // Mỗi lần ghi cân mới có log_id khác → đóng nudge cũ vẫn có thể hiện cảnh báo lần sau.
        final latestLogId = (recentWeights[0]['log_id'] as num).toInt();
        final nudgeKey = 'weight_$latestLogId';
        if (!dismissedKeys.contains(nudgeKey)) {
          nudges.add(HealthNudge(
            title: 'Cân nặng thay đổi nhanh',
            message:
                'Cân nặng của bạn đã thay đổi ${diff.toStringAsFixed(1)}kg so với lần trước. Hãy kiểm tra lại chế độ ăn uống nhé!',
            type: 'weight',
            key: nudgeKey,
          ));
        }
      }
    }

    return nudges;
  }
}
