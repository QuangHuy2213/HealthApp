import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../database/database_helper.dart';
import '../widgets/food_image_tile.dart';
import 'food_detail_screen.dart'; // Đã import màn hình chi tiết
import '../services/pedometer_service.dart';
import '../services/openrouter_service.dart'; // Import OpenRouterService
import 'dart:async';

class NutritionDiaryScreen extends StatefulWidget {
  final int userId;
  const NutritionDiaryScreen({super.key, required this.userId});

  @override
  State<NutritionDiaryScreen> createState() => _NutritionDiaryScreenState();
}

class _NutritionDiaryScreenState extends State<NutritionDiaryScreen> {
  bool _isLoading = true;
  double _goalCalories = 2000;
  double _totalIn = 0;
  double _totalOut = 0; // Đốt từ bước chân

  double _totalCarbs = 0;
  double _totalProtein = 0;
  double _totalFat = 0;

  List<Map<String, dynamic>> _logs = [];
  DateTime _selectedDate = DateTime.now();
  StreamSubscription<int>? _stepsSubscription;

  String get _selectedDateStr => _selectedDate.toIso8601String().split('T')[0];

  @override
  void initState() {
    super.initState();
    _loadData();
    _stepsSubscription = PedometerService().stepsStream.listen((steps) {
      if (!mounted) return;
      final isToday =
          _selectedDateStr == DateTime.now().toIso8601String().split('T')[0];
      if (!isToday) return;
      setState(() {
        _totalOut = steps * 0.04;
      });
    });
  }

  @override
  void dispose() {
    _stepsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
      await _loadData();
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final uid = widget.userId;
    final dateStr = _selectedDateStr;
    final profile = await DatabaseHelper().getUserProfile(uid);
    final logs = await DatabaseHelper().getNutritionLogs(uid, dateStr);
    final stepsResult = await DatabaseHelper().database.then(
      (db) => db.query(
        'DailySteps',
        where: 'user_id = ? AND recorded_date = ?',
        whereArgs: [uid, dateStr],
      ),
    );

    double caloriesIn = 0, carbs = 0, protein = 0, fat = 0;

    // Tính toán theo khối lượng (serving_quantity: 1.0 = 100g, 2.0 = 200g)
    for (var item in logs) {
      final qty = (item['serving_quantity'] as num?)?.toDouble() ?? 1.0;
      final cal = (item['calories_per_serving'] as num?)?.toDouble() ?? 0;
      final c = (item['carbs_g'] as num?)?.toDouble() ?? 0;
      final p = (item['protein_g'] as num?)?.toDouble() ?? 0;
      final f = (item['fat_g'] as num?)?.toDouble() ?? 0;
      caloriesIn += cal * qty;
      carbs += c * qty;
      protein += p * qty;
      fat += f * qty;
    }

    // Tiêu hao: Trung bình 1 bước = 0.04 Kcal
    double caloriesOut = 0;
    if (stepsResult.isNotEmpty) {
      int steps = (stepsResult.first['step_count'] as num?)?.toInt() ?? 0;
      caloriesOut = steps * 0.04;
    }

    setState(() {
      if (profile != null)
        _goalCalories =
            (profile['daily_calorie_goal'] as num?)?.toDouble() ?? 2000;
      _totalIn = caloriesIn;
      _totalOut = caloriesOut;
      _totalCarbs = carbs;
      _totalProtein = protein;
      _totalFat = fat;
      _logs = logs;
      _isLoading = false;
    });
  }

  void _deleteLog(int logId, String name) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa món ăn?'),
        content: Text('Bạn có chắc muốn xóa "$name" khỏi nhật ký?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper().deleteNutritionLog(logId);
      _loadData();
    }
  }

  // Mở BottomSheet thêm thức ăn
  void _openAddFoodModal(String mealType) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddFoodModal(
        userId: widget.userId,
        consumedDate: _selectedDateStr,
        mealType: mealType,
        onAdded: () {
          Navigator.pop(context);
          _loadData();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading)
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00C47E)),
      );

    // Tính Cân bằng năng lượng: (Mục tiêu - Nạp vào + Đốt cháy)
    double balance = _goalCalories - _totalIn + _totalOut;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Nhật ký Ăn uống',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.calendar_today_outlined,
              color: Colors.black87,
            ),
            onPressed: _pickDate,
            tooltip: 'Chọn ngày',
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFF00C47E),
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              InkWell(
                onTap: _pickDate,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.event, size: 18, color: Colors.grey),
                      const SizedBox(width: 8),
                      Text(
                        DateFormat('dd/MM/yyyy').format(_selectedDate),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF00C47E),
                        ),
                      ),
                      const Icon(
                        Icons.expand_more,
                        color: Colors.grey,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              // Bảng Cân bằng Năng lượng
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: Colors.grey.shade200, blurRadius: 10),
                  ],
                ),
                child: Column(
                  children: [
                    const Text(
                      'CÂN BẰNG NĂNG LƯỢNG',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          children: [
                            Text(
                              '${_totalIn.toInt()}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text(
                              'Nạp vào',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                        const Text(
                          '-',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              '${_totalOut.toInt()}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange,
                              ),
                            ),
                            const Text(
                              'Tiêu hao',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                        const Text(
                          '=',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              '${balance.toInt()}',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: balance >= 0
                                    ? const Color(0xFF00C47E)
                                    : Colors.red,
                              ),
                            ),
                            Text(
                              balance >= 0 ? 'Còn lại' : 'Vượt mức',
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 40),
                    // Macros
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMacro('Carbs', _totalCarbs, Colors.blue),
                        _buildMacro('Protein', _totalProtein, Colors.red),
                        _buildMacro('Fat', _totalFat, Colors.orange),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Các bữa ăn
              _buildMealSection('Bữa Sáng', 'breakfast', Icons.wb_twilight),
              _buildMealSection('Bữa Trưa', 'lunch', Icons.wb_sunny),
              _buildMealSection('Bữa Tối', 'dinner', Icons.nights_stay),
              _buildMealSection('Ăn Vặt', 'snack', Icons.cookie),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMacro(String name, double amount, Color color) {
    return Column(
      children: [
        Text(
          '${amount.toInt()}g',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(name, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildMealSection(String title, String mealType, IconData icon) {
    var mealLogs = _logs.where((log) {
      final t = (log['meal_type']?.toString() ?? '').toLowerCase().trim();
      return t == mealType.toLowerCase();
    }).toList();
    double mealCal = mealLogs.fold<double>(0, (sum, item) {
      final cal = (item['calories_per_serving'] as num?)?.toDouble() ?? 0;
      final qty = (item['serving_quantity'] as num?)?.toDouble() ?? 1.0;
      return sum + cal * qty;
    });

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: Colors.orange),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Text(
                '${mealCal.toInt()} kcal',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (mealLogs.isEmpty)
            const Text(
              'Chưa có món ăn nào.',
              style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
            )
          else
            ...mealLogs.map((log) {
              final name = log['food_name']?.toString() ?? 'Món đã lưu';
              final qty = (log['serving_quantity'] as num?)?.toDouble() ?? 1.0;
              final cal =
                  (log['calories_per_serving'] as num?)?.toDouble() ?? 0;
              final grams = (qty * 100).round();
              final thumbUrl = log['image_url']?.toString();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    FoodImageTile(imageUrl: thumbUrl, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$name (${grams}g)',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    Text(
                      '${(cal * qty).toInt()} kcal',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                        size: 20,
                      ),
                      onPressed: () => _deleteLog(log['log_id'], name),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => _openAddFoodModal(mealType),
            icon: const Icon(Icons.add_circle, color: Color(0xFF00C47E)),
            label: const Text(
              'Thêm món ăn',
              style: TextStyle(color: Color(0xFF00C47E)),
            ),
          ),
        ],
      ),
    );
  }
}

// ==============================================================
// WIDGET TÌM KIẾM & CHUYỂN SANG MÀN HÌNH CHI TIẾT
// ==============================================================
class _AddFoodModal extends StatefulWidget {
  final int userId;
  final String consumedDate;
  final String mealType;
  final VoidCallback onAdded;

  const _AddFoodModal({
    required this.userId,
    required this.consumedDate,
    required this.mealType,
    required this.onAdded,
  });

  @override
  State<_AddFoodModal> createState() => _AddFoodModalState();
}

class _AddFoodModalState extends State<_AddFoodModal> {
  List<Map<String, dynamic>> _searchResults = [];
  final _searchController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final OpenRouterService _openRouterService = OpenRouterService();
  bool _isRecognizing = false;

  void _search(String query) async {
    final results = await DatabaseHelper().searchFoods(
      query,
      userId: widget.userId,
    );
    setState(() => _searchResults = results);
  }

  Future<void> _pickImageAndRecognize() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;

    setState(() {
      _isRecognizing = true;
      _searchResults = []; // Clear previous search results
    });

    try {
      final recognizedText = await _openRouterService.recognizeFoodFromImage(
        File(image.path),
      );
      if (recognizedText != 'unknown' && recognizedText.isNotEmpty) {
        // Split the recognized text by commas and search for each item
        final foodItems = recognizedText
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        List<Map<String, dynamic>> combinedResults = [];
        for (var item in foodItems) {
          final results = await DatabaseHelper().searchFoods(
            item,
            userId: widget.userId,
          );
          combinedResults.addAll(results);
        }
        // Remove duplicates based on food_id and is_submission
        final seen = <String>{};
        final uniqueResults = combinedResults.where((food) {
          final key = "${food['food_id']}_${food['is_submission']}";
          if (seen.contains(key)) {
            return false;
          } else {
            seen.add(key);
            return true;
          }
        }).toList();

        setState(() {
          _searchResults = uniqueResults;
          _searchController.text = foodItems.join(
            ', ',
          ); // Set recognized items to search bar
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không nhận diện được món ăn nào từ ảnh.'),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error during image recognition: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xảy ra lỗi khi nhận diện món ăn.')),
      );
    } finally {
      setState(() {
        _isRecognizing = false;
      });
    }
  }

  void _showCreateCustomFood() {
    final nameCtrl = TextEditingController();
    final calCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final cCtrl = TextEditingController();
    final fCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tạo món mới (trên 100g)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Tên món ăn'),
              ),
              TextField(
                controller: calCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Calo (Kcal)'),
              ),
              TextField(
                controller: pCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Protein (g)'),
              ),
              TextField(
                controller: cCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Carbs (g)'),
              ),
              TextField(
                controller: fCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Fat (g)'),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00C47E),
            ),
            onPressed: () async {
              await DatabaseHelper().insertCustomFoodSubmission(
                widget.userId,
                nameCtrl.text,
                double.parse(calCtrl.text),
                double.parse(pCtrl.text),
                double.parse(cCtrl.text),
                double.parse(fCtrl.text),
              );
              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Đã gửi món ăn mới. Bạn vẫn thấy món này, admin sẽ kiểm duyệt.',
                  ),
                  backgroundColor: Color(0xFF00C47E),
                ),
              );
              _search(_searchController.text);
            },
            child: const Text('Tạo', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: _search,
            decoration: InputDecoration(
              hintText: 'Tìm món ăn...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _showCreateCustomFood,
            icon: const Icon(Icons.restaurant_menu),
            label: const Text('Không tìm thấy? Tạo món mới'),
          ),
          TextButton.icon(
            onPressed: _pickImageAndRecognize,
            icon: const Icon(Icons.camera_alt),
            label: _isRecognizing
                ? const Text('Đang nhận diện...')
                : const Text('Nhận diện món ăn từ ảnh'),
          ),
          if (_isRecognizing)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16.0),
              child: CircularProgressIndicator(),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  var food = _searchResults[index];

                  return ListTile(
                    leading: FoodImageTile(
                      imageUrl: food['image_url']?.toString(),
                      size: 50,
                    ),
                    title: Text(
                      food['food_name'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${food['calories_per_serving']} kcal / 100g',
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: Colors.grey,
                    ),
                    onTap: () {
                      // Khi bấm vào một món ăn, chuyển sang trang FoodDetailScreen
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => FoodDetailScreen(
                            food: food,
                            mealType: widget.mealType,
                            onAdded: widget.onAdded,
                            userId: widget.userId,
                            consumedDate: widget.consumedDate,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
