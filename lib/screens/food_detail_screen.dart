import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../database/database_helper.dart';
import '../widgets/food_image_tile.dart';

class FoodDetailScreen extends StatefulWidget {
  final Map<String, dynamic> food;
  final String
  mealType; // Nhận loại bữa ăn (Sáng, Trưa, Tối...) để thêm vào nhật ký
  final VoidCallback onAdded;
  final int userId;
  final String consumedDate;

  FoodDetailScreen({
    super.key,
    required this.food,
    required this.mealType,
    required this.onAdded,
    required this.userId,
    String? consumedDate,
  }) : consumedDate =
           consumedDate ?? DateTime.now().toIso8601String().split('T')[0];

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  final TextEditingController _weightController = TextEditingController(
    text: "100",
  );
  double _grams = 100.0;

  @override
  void initState() {
    super.initState();
    _weightController.addListener(() {
      setState(() {
        _grams = double.tryParse(_weightController.text) ?? 0;
      });
    });
  }

  void _addToDiary() async {
    if (_grams <= 0) return;

    double serving = _grams / 100.0;
    final db = await DatabaseHelper().database;

    // Kiểm tra xem món ăn này từ FoodDictionary hay FoodSubmissions
    // Dựa trên sự hiện diện của status (APPROVED, PENDING...) trong widget.food

    // Trong searchFoods:
    // - Dict: food_id as food_id
    // - Sub: submission_id as food_id
    // Ta cần phân biệt chúng. Tôi sẽ sửa searchFoods để trả về is_submission

    bool isSub = widget.food['is_submission'] == 1;

    await db.insert('NutritionLogs', {
      'user_id': widget.userId,
      'food_id': isSub ? null : widget.food['food_id'],
      'submission_id': isSub ? widget.food['food_id'] : null,
      'meal_type': widget.mealType,
      'consumed_date': widget.consumedDate,
      'serving_quantity': serving,
    });

    if (mounted) {
      Navigator.pop(context); // Đóng trang Detail
      widget.onAdded(); // Báo cho trang Nhật ký load lại data
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã thêm ${widget.food['food_name']} vào nhật ký!'),
          backgroundColor: const Color(0xFF00C47E),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Tỷ lệ trên 100g
    double baseCal =
        (widget.food['calories_per_serving'] as num?)?.toDouble() ?? 0;
    double baseCarbs = (widget.food['carbs_g'] as num?)?.toDouble() ?? 0;
    double baseProtein = (widget.food['protein_g'] as num?)?.toDouble() ?? 0;
    double baseFat = (widget.food['fat_g'] as num?)?.toDouble() ?? 0;

    // Giá trị thực tế theo số Gram nhập vào
    double multiplier = _grams / 100.0;
    double currentCal = baseCal * multiplier;
    double currentCarbs = baseCarbs * multiplier;
    double currentProtein = baseProtein * multiplier;
    double currentFat = baseFat * multiplier;

    // Tổng Macros để tính % biểu đồ
    double totalMacros = currentCarbs + currentProtein + currentFat;
    double carbsPct = totalMacros > 0 ? (currentCarbs / totalMacros) * 100 : 0;
    double proteinPct = totalMacros > 0
        ? (currentProtein / totalMacros) * 100
        : 0;
    double fatPct = totalMacros > 0 ? (currentFat / totalMacros) * 100 : 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          widget.food['food_name'],
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Ảnh minh họa món ăn
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withValues(alpha: 0.2),
                    blurRadius: 15,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: FoodImageTile(
                imageUrl: widget.food['image_url']?.toString(),
                size: 120,
                borderRadius: BorderRadius.circular(60),
              ),
            ),
            const SizedBox(height: 20),

            // Ô nhập Gram
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Khối lượng:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 100,
                  child: TextField(
                    controller: _weightController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00C47E),
                    ),
                    decoration: InputDecoration(
                      suffixText: 'g',
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),

            // THÀNH PHẦN DINH DƯỠNG (Biểu đồ tròn)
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
                  Text(
                    '${currentCal.toInt()} Kcal',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                  const Text(
                    'Năng lượng',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 30),

                  SizedBox(
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 60,
                            sections: [
                              PieChartSectionData(
                                color: Colors.blue,
                                value: currentCarbs,
                                title: '${carbsPct.toInt()}%',
                                radius: 25,
                                titleStyle: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              PieChartSectionData(
                                color: Colors.red,
                                value: currentProtein,
                                title: '${proteinPct.toInt()}%',
                                radius: 25,
                                titleStyle: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              PieChartSectionData(
                                color: Colors.orange,
                                value: currentFat,
                                title: '${fatPct.toInt()}%',
                                radius: 25,
                                titleStyle: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Macros',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Chú thích Biểu đồ
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildMacroLegend('Carbs', currentCarbs, Colors.blue),
                      _buildMacroLegend('Protein', currentProtein, Colors.red),
                      _buildMacroLegend('Fat', currentFat, Colors.orange),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // BẢNG THÀNH PHẦN CHI TIẾT (Giống web vnit.site)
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thành phần chi tiết',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Divider(height: 30),
                  _buildNutritionRow(
                    'Năng lượng (Calories)',
                    '${currentCal.toStringAsFixed(1)} Kcal',
                    isBold: true,
                  ),
                  _buildNutritionRow(
                    'Tổng Carbohydrate',
                    '${currentCarbs.toStringAsFixed(1)} g',
                    isBold: true,
                  ),
                  _buildNutritionRow(
                    'Tổng Protein',
                    '${currentProtein.toStringAsFixed(1)} g',
                    isBold: true,
                  ),
                  _buildNutritionRow(
                    'Tổng Chất béo (Fat)',
                    '${currentFat.toStringAsFixed(1)} g',
                    isBold: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 100), // Khoảng trống cho nút Bottom
          ],
        ),
      ),
      // Nút Thêm vào nhật ký (Cố định dưới đáy)
      bottomSheet: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: _addToDiary,
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text(
            'Thêm vào Nhật ký',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00C47E),
            minimumSize: const Size(double.infinity, 55),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMacroLegend(String name, double value, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(name, style: const TextStyle(color: Colors.grey)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${value.toStringAsFixed(1)}g',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ],
    );
  }

  Widget _buildNutritionRow(String title, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: isBold ? Colors.black : Colors.grey.shade700,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
