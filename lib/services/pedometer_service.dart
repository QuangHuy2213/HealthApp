import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../database/database_helper.dart';

class PedometerService {
  static final PedometerService _instance = PedometerService._internal();
  factory PedometerService() => _instance;
  PedometerService._internal();

  StreamSubscription<StepCount>? _stepCountSubscription;
  int? _userId;
  bool _isListening = false;

  // Stream để broadcast số bước chân thay đổi cho UI
  final StreamController<int> _stepsController =
      StreamController<int>.broadcast();
  Stream<int> get stepsStream => _stepsController.stream;

  Future<void> init(int userId) async {
    _userId = userId;
    if (_isListening) return;

    // Yêu cầu quyền truy cập Activity Recognition
    var status = await Permission.activityRecognition.request();
    if (status.isGranted) {
      if (kDebugMode)
        print('Pedometer: Quyền Activity Recognition đã được cấp.');
      _startListening();
    } else if (status.isPermanentlyDenied) {
      if (kDebugMode)
        print(
          'Pedometer: Quyền bị từ chối vĩnh viễn. Vui lòng cấp quyền trong cài đặt.',
        );
      openAppSettings();
    } else {
      if (kDebugMode)
        print('Pedometer: Quyền Activity Recognition bị từ chối.');
    }
  }

  void _startListening() {
    _stepCountSubscription?.cancel();
    _stepCountSubscription = Pedometer.stepCountStream.listen(
      _onStepCount,
      onError: _onStepCountError,
    );
    _isListening = true;
  }

  void _onStepCount(StepCount event) async {
    final uid = _userId;
    if (uid == null) return;
    int currentSteps = event.steps;

    // Đồng bộ số bước sensor vào DB (DB sẽ tự xử lý chênh lệch/reset sensor).
    String today = DateTime.now().toIso8601String().split('T')[0];
    await DatabaseHelper().updateDailySteps(
      uid,
      currentSteps,
    );

    // Lấy số bước chân thực tế (đã tính chênh lệch) từ DB để gửi cho UI
    int actualSteps = await DatabaseHelper().getStepsForDate(uid, today);

    // Phát tín hiệu số bước mới cho UI
    _stepsController.add(actualSteps);

    // Tính toán calo tiêu thụ (Request: tính được calo đã tiêu hao)
    // 1 bước ~ 0.04 Kcal
    // Tuy nhiên, calo này thường được tính từ số bước trong ngày.
    // Ta đã có logic hiển thị ở DashboardScreen.
  }

  void _onStepCountError(error) {
    print('Pedometer Error: $error');
  }

  void stop() {
    _stepCountSubscription?.cancel();
    _stepCountSubscription = null;
    _isListening = false;
  }
}
