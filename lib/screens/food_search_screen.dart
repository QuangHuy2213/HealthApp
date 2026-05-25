import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../widgets/food_image_tile.dart';

class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({super.key});

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _loadAllFoods(); // Vừa mở trang lên là load danh sách mặc định
  }

  void _loadAllFoods() async {
    final results = await DatabaseHelper().searchFoods('');
    setState(() {
      _searchResults = results;
    });
  }

  void _onSearchChanged(String query) async {
    final results = await DatabaseHelper().searchFoods(query);
    setState(() {
      _searchResults = results;
    });
  }

  void _addFoodToDiary(int foodId, String foodName) {
    DatabaseHelper().insertNutritionLog(1, foodId, 'lunch').then((value) {
      if (!mounted) return; // THÊM DÒNG NÀY ĐỂ XÓA CẢNH BÁO XANH
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã thêm $foodName vào nhật ký!'),
          backgroundColor: const Color(0xFF00C47E),
          duration: const Duration(seconds: 1),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Tìm kiếm món ăn', style: TextStyle(color: Colors.black, fontSize: 16)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Thanh tìm kiếm
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'VD: Bánh mì...',
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Danh sách kết quả từ SQLite
          Expanded(
            child: _searchResults.isEmpty
                ? const Center(child: Text('Không tìm thấy món ăn nào', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _searchResults.length,
              itemBuilder: (context, index) {
                var food = _searchResults[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.grey.shade100, blurRadius: 5)],
                  ),
                  child: Row(
                    children: [
                      FoodImageTile(imageUrl: food['image_url']?.toString(), size: 50),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(food['food_name'], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Text('${food['calories_per_serving']} Kcal', style: const TextStyle(color: Color(0xFF00C47E), fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      // Nút thêm (+)
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFF00C47E)),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.add, color: Color(0xFF00C47E), size: 20),
                        ),
                        onPressed: () => _addFoodToDiary(food['food_id'], food['food_name']),
                      )
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}