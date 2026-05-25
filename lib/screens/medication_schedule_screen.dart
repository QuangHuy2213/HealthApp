import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import 'add_medication_screen.dart';
import '../services/notification_service.dart';

class MedicationScheduleScreen extends StatefulWidget {
  final int userId;
  final int currentTabIndex;
  const MedicationScheduleScreen({
    super.key,
    required this.userId,
    this.currentTabIndex = 1,
  });

  @override
  State<MedicationScheduleScreen> createState() =>
      _MedicationScheduleScreenState();
}

class _MedicationScheduleScreenState extends State<MedicationScheduleScreen> {
  DateTime _selectedDate =
      DateTime.now(); // Ngày được chọn (mặc định là hôm nay)
  List<DateTime> _weekDates = [];
  List<Map<String, dynamic>> _medications = [];
  final Set<int> _takenMeds = {};
  bool _isLoading = true;

  @override
  void didUpdateWidget(MedicationScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Nếu tab hiện tại chuyển về Lịch thuốc, hãy tải lại dữ liệu để đồng bộ
    if (widget.currentTabIndex == 1 && oldWidget.currentTabIndex != 1) {
      _loadMedicationsAndTaken();
    }
  }

  @override
  void initState() {
    super.initState();
    _generateWeekDates();
    _loadMedicationsAndTaken();
  }

  // Tự động tạo danh sách 7 ngày (3 ngày trước -> Hôm nay -> 3 ngày sau)
  void _generateWeekDates() {
    DateTime today = DateTime.now();
    _weekDates = List.generate(
      7,
      (index) => today.subtract(Duration(days: 3 - index)),
    );
  }

  String _formatIsoDate(DateTime d) => d.toIso8601String().split('T')[0];

  String _formatDosage(dynamic amount) {
    if (amount == null) return '0';
    double val = (amount as num).toDouble();
    if (val == val.toInt()) {
      return val.toInt().toString();
    }
    return val.toString();
  }

  // Tải danh sách thuốc + trạng thái đã uống theo ngày đang chọn
  Future<void> _loadMedicationsAndTaken() async {
    setState(() => _isLoading = true);
    final meds = await DatabaseHelper().getMedications(widget.userId);
    final takenList = await DatabaseHelper().getTakenMedicationsForDate(
      _formatIsoDate(_selectedDate),
    );
    if (!mounted) return;
    setState(() {
      _medications = meds;
      _takenMeds
        ..clear()
        ..addAll(takenList);
      _isLoading = false;
    });
  }

  Future<void> _loadTakenForSelectedDate() async {
    final takenList = await DatabaseHelper().getTakenMedicationsForDate(
      _formatIsoDate(_selectedDate),
    );
    if (!mounted) return;
    setState(() {
      _takenMeds
        ..clear()
        ..addAll(takenList);
    });
  }

  // Chuyển đổi số thứ tự ngày trong tuần sang Tiếng Việt
  String _getWeekdayName(int weekday) {
    switch (weekday) {
      case 1:
        return 'T2';
      case 2:
        return 'T3';
      case 3:
        return 'T4';
      case 4:
        return 'T5';
      case 5:
        return 'T6';
      case 6:
        return 'T7';
      case 7:
        return 'CN';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Lịch uống thuốc',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00C47E)),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  _buildMonthSelector(),
                  const SizedBox(height: 20),
                  _buildDateStrip(),
                  const SizedBox(height: 30),
                  Text(
                    'Hôm nay, ${_selectedDate.day} Tháng ${_selectedDate.month}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: _buildMedicationList()),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF00C47E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        onPressed: () async {
          // ĐÃ SỬA DÒNG NÀY: Mở màn hình Thêm thuốc và truyền userId
          bool? isAdded = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddMedicationScreen(userId: widget.userId),
            ),
          );
          // Nếu trang kia trả về true (đã lưu thành công), thì load lại danh sách SQLite
          if (isAdded == true) {
            _loadMedicationsAndTaken();
          }
        },
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }

  Widget _buildMonthSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Tháng ${_selectedDate.month} ${_selectedDate.year}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, color: Colors.grey),
              onPressed: () {},
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, color: Colors.grey),
              onPressed: () {},
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDateStrip() {
    return SizedBox(
      height: 80,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _weekDates.length,
        itemBuilder: (context, index) {
          DateTime date = _weekDates[index];
          // Kiểm tra xem ngày đang render có trùng với ngày đang được chọn không
          bool isSelected =
              date.day == _selectedDate.day &&
              date.month == _selectedDate.month;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedDate = date;
              });
              _loadTakenForSelectedDate();
            },
            child: Container(
              width: 50,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF00C47E) : Colors.white,
                borderRadius: BorderRadius.circular(25),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF00C47E).withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : [BoxShadow(color: Colors.grey.shade200, blurRadius: 5)],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    date.day.toString(),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _getWeekdayName(date.weekday),
                    style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? Colors.white : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMedicationList() {
    if (_medications.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.medication_liquid_rounded,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Không có lịch uống thuốc',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Bạn chưa thêm bất kỳ lịch nhắc nhở nào.\nHãy nhấn vào nút + bên dưới để bắt đầu.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              // Nút hướng dẫn nhỏ (tùy chọn)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF00C47E).withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: Color(0xFF00C47E),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Vuốt sang trái để xóa lịch thuốc',
                      style: TextStyle(color: Color(0xFF00C47E), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: _medications.length,
      itemBuilder: (context, index) {
        var med = _medications[index];
        final int medId = (med['medication_id'] as num).toInt();
        bool isTaken = _takenMeds.contains(medId);

        return Dismissible(
          key: Key(medId.toString()),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            margin: const EdgeInsets.only(bottom: 16),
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
          onDismissed: (_) async {
            final int? notifId = (med['notification_id'] as num?)?.toInt();
            try {
              if (notifId != null) {
                await NotificationService().cancel(notifId);
              }
              await DatabaseHelper().deleteMedication(medId);
              await _loadMedicationsAndTaken();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã xóa lịch thuốc và làm mới danh sách.'),
                  backgroundColor: Color(0xFF00C47E),
                ),
              );
            } catch (_) {
              await _loadMedicationsAndTaken();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Xóa thuốc thất bại, vui lòng thử lại.'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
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
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00C47E).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.medication, color: Color(0xFF00C47E)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${med['med_name']} ${_formatDosage(med['dosage_amount'])} ${med['dosage_unit']}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 14,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            med['reminder_time'],
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isTaken ? 'Đã uống' : 'Ghi nhận đã uống',
                  onPressed: isTaken
                      ? null
                      : () async {
                          await DatabaseHelper().markMedicationAsTaken(medId);
                          if (!context.mounted) return;
                          setState(() => _takenMeds.add(medId));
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
                  icon: isTaken
                      ? const Icon(Icons.check_circle, color: Color(0xFF00C47E))
                      : const Icon(
                          Icons.check_circle_outline,
                          color: Colors.grey,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
