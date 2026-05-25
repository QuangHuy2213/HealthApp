import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/user_provider.dart';

class EditProfileScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic>? currentData;
  const EditProfileScreen({super.key, required this.userId, this.currentData});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _phoneController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _ageController = TextEditingController();

  String _gender = 'Nam';
  String _goal = 'Giữ dáng';
  String _activityLevel = 'Vận động nhẹ (1-3 ngày/tuần)';
  double _calculatedCalories = 2000;

  final List<String> _genderList = ['Nam', 'Nữ'];
  final List<String> _goalList = [
    'Giảm cân',
    'Giữ dáng',
    'Tăng cân',
    'Tăng cơ',
  ];
  final List<String> _activityList = [
    'Ít vận động (Việc văn phòng)',
    'Vận động nhẹ (1-3 ngày/tuần)',
    'Vận động vừa (3-5 ngày/tuần)',
    'Vận động nhiều (6-7 ngày/tuần)',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.currentData != null) {
      _phoneController.text = widget.currentData!['phone'] ?? '';
      _heightController.text =
          widget.currentData!['height_cm']?.toString() ?? '';
      _weightController.text =
          widget.currentData!['current_weight_kg']?.toString() ?? '';

      // Tính ngược tuổi từ năm sinh
      String birthDate = widget.currentData!['birth_date'] ?? '';
      if (birthDate.length >= 4) {
        int year =
            int.tryParse(birthDate.substring(birthDate.length - 4)) ??
            DateTime.now().year;
        _ageController.text = (DateTime.now().year - year).toString();
      }

      _gender = widget.currentData!['gender'] ?? 'Nam';
      _goal = widget.currentData!['goal'] ?? 'Giữ dáng';
      _activityLevel =
          widget.currentData!['activity_level'] ??
          'Vận động nhẹ (1-3 ngày/tuần)';
      _calculatedCalories = widget.currentData!['daily_calorie_goal'] ?? 2000.0;
    }

    _ageController.addListener(_calculateCalories);
    _heightController.addListener(_calculateCalories);
    _weightController.addListener(_calculateCalories);
  }

  void _calculateCalories() {
    double age = double.tryParse(_ageController.text) ?? 0;
    double height = double.tryParse(_heightController.text) ?? 0;
    double weight = double.tryParse(_weightController.text) ?? 0;
    if (age == 0 || height == 0 || weight == 0) return;

    double bmr = (10 * weight) + (6.25 * height) - (5 * age);
    bmr += (_gender == 'Nam') ? 5 : -161;

    double activityMultiplier = 1.2;
    if (_activityLevel == _activityList[1]) activityMultiplier = 1.375;
    if (_activityLevel == _activityList[2]) activityMultiplier = 1.55;
    if (_activityLevel == _activityList[3]) activityMultiplier = 1.725;
    double tdee = bmr * activityMultiplier;

    if (_goal == 'Giảm cân') tdee -= 500;
    if (_goal == 'Tăng cân' || _goal == 'Tăng cơ') tdee += 500;

    setState(() {
      _calculatedCalories = tdee;
    });
  }

  void _save() async {
    if (_calculatedCalories == 0) return;

    await DatabaseHelper().updateFullProfile(
      widget.userId,
      widget.currentData!['full_name'],
      _phoneController.text.trim(),
      double.parse(_heightController.text),
      double.parse(_weightController.text),
      '01/01/${DateTime.now().year - int.parse(_ageController.text)}',
      _gender,
      _goal,
      _activityLevel,
      _calculatedCalories,
    );

    // Cập nhật UserProvider để đồng bộ UI
    final updatedProfile = await DatabaseHelper().getUserProfile(widget.userId);
    if (updatedProfile != null) {
      UserProvider().setUser(updatedProfile);
    }

    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Cập nhật thông tin',
          style: TextStyle(color: Colors.black),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFE3F2FD),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.manage_accounts,
                size: 60,
                color: Color(0xFF00C47E),
              ),
            ),
            const SizedBox(height: 30),
            _buildInputField(
              'Số điện thoại',
              Icons.phone,
              _phoneController,
              TextInputType.phone,
            ),
            _buildDropdownField('Giới tính', Icons.wc, _gender, _genderList, (
              val,
            ) {
              setState(() {
                _gender = val!;
                _calculateCalories();
              });
            }),
            Row(
              children: [
                Expanded(
                  child: _buildInputField(
                    'Tuổi',
                    Icons.cake,
                    _ageController,
                    TextInputType.number,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildInputField(
                    'Chiều cao',
                    Icons.height,
                    _heightController,
                    TextInputType.number,
                  ),
                ),
              ],
            ),
            _buildInputField(
              'Cân nặng (kg)',
              Icons.monitor_weight,
              _weightController,
              TextInputType.number,
            ),
            _buildDropdownField('Mục tiêu', Icons.flag, _goal, _goalList, (
              val,
            ) {
              setState(() {
                _goal = val!;
                _calculateCalories();
              });
            }),
            _buildDropdownField(
              'Mức vận động',
              Icons.run_circle,
              _activityLevel,
              _activityList,
              (val) {
                setState(() {
                  _activityLevel = val!;
                  _calculateCalories();
                });
              },
            ),

            Container(
              margin: const EdgeInsets.symmetric(vertical: 20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department, color: Colors.orange),
                  const SizedBox(width: 10),
                  Text(
                    'Calo mục tiêu mới: ${_calculatedCalories.toInt()} Kcal',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
            ),

            ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C47E),
                minimumSize: const Size(double.infinity, 55),
              ),
              child: const Text(
                'Lưu thông tin',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField(
    String label,
    IconData icon,
    TextEditingController controller,
    TextInputType type,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: controller,
            keyboardType: type,
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: const Color(0xFF00C47E)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildDropdownField(
    String label,
    IconData icon,
    String value,
    List<String> items,
    Function(String?) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              items: items
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
