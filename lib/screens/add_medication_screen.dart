import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/notification_service.dart';

class AddMedicationScreen extends StatefulWidget {
  final int userId;
  const AddMedicationScreen({super.key, required this.userId});

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _searchController = TextEditingController();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();

  String _selectedUnit = 'Viên'; // Sẽ tự set theo thuốc đã chọn
  Map<String, dynamic>? _selectedDrug;
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  bool _isSaving = false;

  TimeOfDay _selectedTime = TimeOfDay.now(); // Giờ mặc định là hiện tại

  // Hàm mở hộp thoại chọn Giờ của điện thoại
  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        // Tùy chỉnh màu sắc hộp thoại chọn giờ cho hợp với tone xanh của app
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF00C47E), // Header background color
              onPrimary: Colors.white, // Header text color
              onSurface: Colors.black, // Body text color
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  void _saveMedication() async {
    if (_isSaving) return;
    String name = _nameController.text.trim();
    double? dosage = double.tryParse(_dosageController.text);

    // Kiểm tra tính hợp lệ
    if (name.isEmpty || dosage == null || dosage <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập Tên thuốc và Liều lượng hợp lệ!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      String timeString = _timeToStorageString(_selectedTime);
      final int? medDictId = _selectedDrug == null
          ? null
          : (_selectedDrug!['med_dict_id'] as num?)?.toInt();

      // Lưu vào SQLite (Sử dụng userId từ widget)
      final medId = await DatabaseHelper().insertMedication(
        widget.userId,
        name,
        dosage,
        _selectedUnit,
        timeString,
        medDictId: medDictId,
      );

      // Lấy schedule_id mới nhất của medication này để dùng làm notificationId ổn định
      final meds = await DatabaseHelper().getMedications(widget.userId);
      final inserted = meds
          .where((m) => (m['medication_id'] as num).toInt() == medId)
          .toList();
      final int? scheduleId = inserted.isEmpty
          ? null
          : (inserted.first['schedule_id'] as num?)?.toInt();

      if (scheduleId != null) {
        await NotificationService().requestPermissions();
        await NotificationService().scheduleDailyMedicationReminder(
          notificationId: scheduleId,
          medName: name,
          dosageAmount: dosage,
          dosageUnit: _selectedUnit,
          hour: _selectedTime.hour,
          minute: _selectedTime.minute,
        );
        await DatabaseHelper().updateScheduleNotificationId(
          scheduleId: scheduleId,
          notificationId: scheduleId,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lưu thất bại: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (mounted) {
      setState(() => _isSaving = false);
    }

    if (!mounted) return;
    final goHome = await _showSavedDialog();
    if (!mounted) return;

    if (goHome) {
      // Đóng AddMedication + màn Lịch uống thuốc để quay về màn hình chính (MainScreen).
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    Navigator.pop(context, true); // Ở lại màn lịch thuốc
  }

  Future<bool> _showSavedDialog() async {
    final shouldGoHome = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Đã lưu lịch uống thuốc'),
          content: const Text('Bạn có muốn quay trở lại màn hình chính không?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Không'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C47E),
              ),
              child: const Text('Có', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    return shouldGoHome ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FCFA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Lên lịch uống thuốc',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(24),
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
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F7EE),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.medication_rounded,
                      size: 40,
                      color: Color(0xFF00C47E),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Đảm bảo sức khỏe mỗi ngày',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const Text(
                    'Vui lòng nhập thông tin thuốc chính xác',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // 1. Tìm thuốc từ Database
            _buildSearchField(),
            const SizedBox(height: 12),
            if (_searchController.text.trim().isNotEmpty) _buildSearchResults(),
            if (_selectedDrug != null) ...[
              const SizedBox(height: 12),
              _buildSelectedDrugInfoCard(),
            ],
            const SizedBox(height: 24),

            // 2. Thuốc đã chọn / hoặc nhập tay
            _buildSectionLabel('Thông tin cơ bản'),
            const SizedBox(height: 12),
            _buildInputField(
              'Tên thuốc',
              Icons.medical_services_outlined,
              _nameController,
              TextInputType.text,
              'VD: Panadol Extra',
            ),

            // 3. Row chứa Liều lượng và Đơn vị (đơn vị tự set theo thuốc)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _buildInputField(
                    'Liều lượng',
                    Icons.numbers_rounded,
                    _dosageController,
                    TextInputType.number,
                    'VD: 1, 2...',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(flex: 1, child: _buildUnitLockedField()),
              ],
            ),
            const SizedBox(height: 24),

            // 4. Khung chọn Giờ nhắc nhở
            _buildSectionLabel('Thời gian nhắc nhở'),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _selectTime(context),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7F7EE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.access_time_filled_rounded,
                        color: Color(0xFF00C47E),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Giờ uống thuốc',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                        Text(
                          _selectedTime.format(context),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 48),

            // Nút Lưu
            SizedBox(
              width: double.infinity,
              height: 58,
              child: FilledButton(
                onPressed: _isSaving ? null : _saveMedication,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF00C47E),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Lưu lịch uống thuốc',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: Color(0xFF64748B),
          letterSpacing: 1,
        ),
      ),
    );
  }

  String _timeToStorageString(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _inferUnitForDrug(Map<String, dynamic> drug) {
    final name = (drug['med_name'] ?? '').toString().toLowerCase();
    final composition = (drug['composition'] ?? '').toString().toLowerCase();
    final dosageText = (drug['dosage'] ?? '').toString().toLowerCase();
    final hay = '$name $composition $dosageText';
    if (hay.contains('ml')) return 'ml';
    if (hay.contains('iu')) return 'IU';
    if (hay.contains('mg')) return 'mg';
    if (hay.contains(' g')) return 'g';
    if (hay.contains('siro') ||
        hay.contains('sirô') ||
        hay.contains('dịch') ||
        hay.contains('dung dịch'))
      return 'ml';
    if (hay.contains('ống') || hay.contains('ampoule') || hay.contains('ampul'))
      return 'Ống';
    if (hay.contains('gói') || hay.contains('sachet')) return 'Gói';
    if (hay.contains('viên') ||
        hay.contains('tablet') ||
        hay.contains('capsule') ||
        hay.contains('viên nang'))
      return 'Viên';
    return 'Viên';
  }

  double? _extractFirstDoseValue(String text) {
    final match = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(text);
    if (match == null) return null;
    return double.tryParse(match.group(1)!.replaceAll(',', '.'));
  }

  Future<void> _runSearch(String keyword) async {
    setState(() {
      _isSearching = true;
    });
    final results = await DatabaseHelper().searchMedicationDictionary(keyword);
    if (!mounted) return;
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  Widget _buildSearchField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('Tìm thuốc'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => _runSearch(v),
            decoration: InputDecoration(
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: Color(0xFF00C47E),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              hintText: 'Tìm kiếm thuốc từ từ điển...',
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
              suffixIcon: _isSearching
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : (_searchController.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(
                              Icons.clear_rounded,
                              color: Colors.grey,
                            ),
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _searchResults = [];
                              });
                            },
                          )),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchResults() {
    if (_isSearching) {
      return const SizedBox(height: 80);
    }
    if (_searchResults.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          'Không tìm thấy thuốc này trong từ điển.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
      );
    }

    final display = _searchResults.take(8).toList();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
          ),
        ],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: display.length,
        separatorBuilder: (_, i) => Divider(
          height: 1,
          color: Colors.grey.shade100,
          indent: 16,
          endIndent: 16,
        ),
        itemBuilder: (context, index) {
          final drug = display[index];
          final title = (drug['med_name'] ?? '').toString();
          final subtitle = (drug['composition'] ?? '').toString();
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: subtitle.isEmpty
                ? null
                : Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
            onTap: () {
              final dosageText = (drug['dosage'] ?? '').toString();
              final parsedDose = _extractFirstDoseValue(dosageText);
              final unit = _inferUnitForDrug(drug);
              setState(() {
                _selectedDrug = drug;
                _nameController.text = title;
                _selectedUnit = unit;
                if (parsedDose != null && parsedDose > 0) {
                  _dosageController.text = parsedDose % 1 == 0
                      ? parsedDose.toInt().toString()
                      : parsedDose.toString();
                }
                _searchController.clear();
                _searchResults = [];
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildSelectedDrugInfoCard() {
    final drug = _selectedDrug!;
    final usage = (drug['uses'] ?? '').toString().trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCFCE7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: Color(0xFF16A34A),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Thông tin: $usage',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF166534),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Khung nhập liệu (Text/Number)
  Widget _buildInputField(
    String label,
    IconData icon,
    TextEditingController controller,
    TextInputType type,
    String hint,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: TextField(
            controller: controller,
            keyboardType: type,
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: const Color(0xFF00C47E), size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildUnitLockedField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _selectedUnit,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              Icon(Icons.lock_rounded, size: 14, color: Colors.grey.shade400),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
