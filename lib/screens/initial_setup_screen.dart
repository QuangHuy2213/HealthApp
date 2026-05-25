import 'package:flutter/material.dart';
import 'main_screen.dart';
import '../database/database_helper.dart';

class InitialSetupScreen extends StatefulWidget {
  final String email;
  final String fullName; // Thêm biến nhận Tên từ trang đăng ký

  const InitialSetupScreen({super.key, required this.email, required this.fullName});

  @override
  State<InitialSetupScreen> createState() => _InitialSetupScreenState();
}

class _InitialSetupScreenState extends State<InitialSetupScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  String _gender = 'Nam';
  String _goal = 'Giữ dáng';
  String _activityLevel = 'Vận động nhẹ (1-3 ngày/tuần)';
  double _calculatedCalories = 0;

  final List<String> _genderList = ['Nam', 'Nữ'];
  final List<String> _goalList = ['Giảm cân', 'Giữ dáng', 'Tăng cân', 'Tăng cơ'];
  final List<String> _activityList = [
    'Ít vận động (Việc văn phòng)',
    'Vận động nhẹ (1-3 ngày/tuần)',
    'Vận động vừa (3-5 ngày/tuần)',
    'Vận động nhiều (6-7 ngày/tuần)'
  ];

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.fullName; // Tự điền tên
    _ageController.addListener(_calculateCalories);
    _heightController.addListener(_calculateCalories);
    _weightController.addListener(_calculateCalories);
  }

  void _calculateCalories() {
    double age = double.tryParse(_ageController.text) ?? 0;
    double height = double.tryParse(_heightController.text) ?? 0;
    double weight = double.tryParse(_weightController.text) ?? 0;

    if (age == 0 || height == 0 || weight == 0) {
      setState(() => _calculatedCalories = 0);
      return;
    }

    double bmr = (10 * weight) + (6.25 * height) - (5 * age);
    bmr += (_gender == 'Nam') ? 5 : -161;

    double activityMultiplier = 1.2;
    if (_activityLevel == _activityList[1]) activityMultiplier = 1.375;
    if (_activityLevel == _activityList[2]) activityMultiplier = 1.55;
    if (_activityLevel == _activityList[3]) activityMultiplier = 1.725;

    double tdee = bmr * activityMultiplier;

    if (_goal == 'Giảm cân') tdee -= 500;
    if (_goal == 'Tăng cân' || _goal == 'Tăng cơ') tdee += 500;

    setState(() { _calculatedCalories = tdee; });
  }

  void _finishSetup() async {
    if (_calculatedCalories == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng điền đủ thông tin hợp lệ!'), backgroundColor: Colors.red));
      return;
    }

    // 1. Tìm user trong database bằng Email
    final user = await DatabaseHelper().getUserByEmail(widget.email);
    if (user != null) {
      int userId = user['user_id'];

      // 2. Lưu toàn bộ hồ sơ và mức Calo vào SQLite
      await DatabaseHelper().updateFullProfile(
          userId, widget.fullName, _phoneController.text.trim(),
          double.parse(_heightController.text), double.parse(_weightController.text),
          '01/01/${DateTime.now().year - int.parse(_ageController.text)}', // Tạm tính năm sinh từ tuổi
          _gender, _goal, _activityLevel, _calculatedCalories
      );

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => MainScreen(userName: widget.fullName, userId: userId)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(title: const Text('Thiết lập Hồ sơ', style: TextStyle(color: Colors.black)), centerTitle: true, backgroundColor: Colors.transparent, elevation: 0),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chào mừng bạn! 👋', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00C47E))),
            const SizedBox(height: 30),

            _buildInputField('Họ và Tên', Icons.person_outline, _nameController, TextInputType.name, false), // Khóa Tên

            // Email bị khóa
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Email', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(controller: TextEditingController(text: widget.email), enabled: false, decoration: InputDecoration(prefixIcon: const Icon(Icons.email_outlined), filled: true, fillColor: Colors.grey.shade200, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
                const SizedBox(height: 20),
              ],
            ),

            _buildInputField('Số điện thoại', Icons.phone_outlined, _phoneController, TextInputType.phone, true),
            _buildDropdownField('Giới tính', Icons.wc, _gender, _genderList, (val) { setState(() { _gender = val!; _calculateCalories();}); }),

            Row(
              children: [
                Expanded(child: _buildInputField('Tuổi', Icons.cake_outlined, _ageController, TextInputType.number, true)),
                const SizedBox(width: 16),
                Expanded(child: _buildInputField('Chiều cao (cm)', Icons.height, _heightController, TextInputType.number, true)),
              ],
            ),
            _buildInputField('Cân nặng (kg)', Icons.monitor_weight_outlined, _weightController, TextInputType.number, true),

            _buildDropdownField('Mục tiêu', Icons.flag_outlined, _goal, _goalList, (val) { setState(() { _goal = val!; _calculateCalories();}); }),
            _buildDropdownField('Mức độ vận động', Icons.directions_run, _activityLevel, _activityList, (val) { setState(() { _activityLevel = val!; _calculateCalories();}); }),

            if (_calculatedCalories > 0)
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 30),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF00C47E), Color(0xFF00A368)]), borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department, color: Colors.white, size: 40),
                    const SizedBox(width: 15),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Năng lượng mục tiêu', style: TextStyle(color: Colors.white70)), Text('${_calculatedCalories.toInt()} Kcal / ngày', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))]))
                  ],
                ),
              ),

            ElevatedButton(
              onPressed: _finishSetup,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00C47E), minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('Hoàn tất & Bắt đầu', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField(String label, IconData icon, TextEditingController controller, TextInputType type, bool enabled) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8), Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)), child: TextField(controller: controller, keyboardType: type, enabled: enabled, decoration: InputDecoration(prefixIcon: Icon(icon, color: const Color(0xFF00C47E)), border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), fillColor: enabled ? Colors.white : Colors.grey.shade100, filled: true))), const SizedBox(height: 20)]);
  }

  Widget _buildDropdownField(String label, IconData icon, String currentValue, List<String> items, Function(String?) onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)), child: DropdownButtonHideUnderline(child: DropdownButton<String>(value: currentValue, isExpanded: true, items: items.map((String value) => DropdownMenuItem<String>(value: value, child: Row(children: [Icon(icon, color: const Color(0xFF00C47E), size: 20), const SizedBox(width: 12), Expanded(child: Text(value, style: const TextStyle(fontSize: 14)))]))).toList(), onChanged: onChanged))), const SizedBox(height: 20)]);
  }
}