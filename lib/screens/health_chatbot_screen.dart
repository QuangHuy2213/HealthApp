import 'package:flutter/material.dart';
import '../services/openrouter_service.dart';
import '../database/database_helper.dart';

class HealthChatbotScreen extends StatefulWidget {
  final int? userId;
  const HealthChatbotScreen({super.key, this.userId});

  @override
  State<HealthChatbotScreen> createState() => _HealthChatbotScreenState();
}

class _HealthChatbotScreenState extends State<HealthChatbotScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, String>> _messages = [
    {
      'role': 'bot',
      'text':
          'Xin chào! Tôi là trợ lý sức khỏe thông minh của bạn. Tôi có thể truy cập thông tin sức khỏe của bạn để tư vấn tốt hơn. Bạn có câu hỏi nào về sức khỏe không?',
    },
  ];
  final OpenRouterService _openRouterService = OpenRouterService();
  final ScrollController _scrollController = ScrollController();
  bool _isTyping = false;
  Map<String, dynamic>? _userProfile;
  int? _todaySteps;
  int? _stepTarget;
  List<Map<String, dynamic>>? _recentWeights;
  List<Map<String, dynamic>>? _medications;
  List<Map<String, dynamic>>? _todayNutrition;
  String? _todayDate;

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _todayDate = DateTime.now().toIso8601String().split('T')[0];
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    if (widget.userId == null) return;

    try {
      final profile = await DatabaseHelper().getUserProfile(widget.userId!);
      final steps = await DatabaseHelper().getStepsForDate(
        widget.userId!,
        _todayDate!,
      );
      final target = await DatabaseHelper().getStepTargetForDate(
        widget.userId!,
        _todayDate!,
      );
      final weights = await DatabaseHelper().getRecentWeights(
        widget.userId!,
        3,
      );
      final meds = await DatabaseHelper().getMedications(widget.userId!);
      final nutrition = await DatabaseHelper().getNutritionLogs(
        widget.userId!,
        _todayDate!,
      );

      setState(() {
        _userProfile = profile;
        _todaySteps = steps;
        _stepTarget = target;
        _recentWeights = weights;
        _medications = meds;
        _todayNutrition = nutrition;
      });
    } catch (e) {
      debugPrint('Error loading user data for chatbot: $e');
    }
  }

  String _buildUserContext() {
    if (widget.userId == null || _userProfile == null) return '';

    final buffer = StringBuffer();
    buffer.writeln('--- THÔNG TIN NGƯỜI DÙNG ---');

    final name = _userProfile!['full_name'] ?? 'Người dùng';
    buffer.writeln('Họ tên: $name');

    if (_userProfile!['gender'] != null) {
      buffer.writeln('Giới tính: ${_userProfile!['gender']}');
    }
    if (_userProfile!['height_cm'] != null) {
      buffer.writeln('Chiều cao: ${_userProfile!['height_cm']} cm');
    }
    if (_userProfile!['current_weight_kg'] != null) {
      buffer.writeln(
        'Cân nặng hiện tại: ${_userProfile!['current_weight_kg']} kg',
      );
    }
    if (_userProfile!['goal'] != null) {
      buffer.writeln('Mục tiêu sức khỏe: ${_userProfile!['goal']}');
    }

    if (_todaySteps != null && _stepTarget != null) {
      buffer.writeln('\n--- THỐNG KÊ HÔM NAY ---');
      buffer.writeln('Số bước chân hôm nay: $_todaySteps / $_stepTarget bước');
    }

    if (_todayNutrition != null && _todayNutrition!.isNotEmpty) {
      buffer.writeln('\n--- NHẬT KÝ ĂN UỐNG HÔM NAY ---');
      for (var food in _todayNutrition!) {
        final name = food['food_name'] ?? 'Món ăn';
        final qty = (food['serving_quantity'] as num?)?.toDouble() ?? 1.0;
        final grams = (qty * 100).round();
        final mealType = food['meal_type'] ?? 'khác';
        buffer.writeln('- $mealType: $name (${grams}g)');
      }
    }

    if (_recentWeights != null && _recentWeights!.isNotEmpty) {
      buffer.writeln('\n--- LỊCH SỬ CÂN NẶNG (3 lần gần nhất) ---');
      for (var w in _recentWeights!) {
        buffer.writeln('- ${w['recorded_date']}: ${w['weight_kg']} kg');
      }
    }

    if (_medications != null && _medications!.isNotEmpty) {
      buffer.writeln('\n--- THUỐC ĐANG UỐNG ---');
      for (var med in _medications!) {
        buffer.writeln(
          '- ${med['med_name']}: ${med['dosage_amount']} ${med['dosage_unit']} lúc ${med['reminder_time']}',
        );
      }
    }

    return buffer.toString();
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add({'role': 'user', 'text': text});
      _messageController.clear();
      _isTyping = true;
    });
    _scrollToBottom();

    try {
      // Tải lại dữ liệu người dùng trước khi hỏi
      await _loadUserData();

      // RAG: Tìm kiếm bài viết liên quan
      final articles = await DatabaseHelper().searchArticles(text);
      String healthArticlesContext = '';
      if (articles.isNotEmpty) {
        healthArticlesContext = articles
            .map(
              (a) =>
                  "Tiêu đề: ${a['title']}\nNội dung: ${a['summary'] ?? a['content']}",
            )
            .join('\n\n');
      }

      // Kết hợp tất cả ngữ cảnh
      final userContext = _buildUserContext();
      final fullContext = [
        if (userContext.isNotEmpty) userContext,
        if (healthArticlesContext.isNotEmpty)
          '\n--- CẨM NANG SỨC KHỎE ---\n$healthArticlesContext',
      ].join('\n\n');

      final response = await _openRouterService.askHealthQuestion(
        text,
        contextData: fullContext,
      );

      setState(() {
        _messages.add({'role': 'bot', 'text': response});
        _isTyping = false;
      });
      _scrollToBottom();
    } catch (e) {
      setState(() {
        _messages.add({
          'role': 'bot',
          'text': 'Rất tiếc, đã có lỗi xảy ra. Vui lòng thử lại sau.',
        });
        _isTyping = false;
      });
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hỏi đáp Sức khỏe AI'),
        backgroundColor: const Color(0xFF00C47E),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isBot = msg['role'] == 'bot';
                return Align(
                  alignment: isBot
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isBot
                          ? Colors.grey.shade200
                          : const Color(0xFF00C47E),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(isBot ? 0 : 16),
                        bottomRight: Radius.circular(isBot ? 16 : 0),
                      ),
                    ),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    child: Text(
                      msg['text']!,
                      style: TextStyle(
                        color: isBot ? Colors.black87 : Colors.white,
                        fontSize: 15,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_isTyping)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'AI đang suy nghĩ...',
                style: TextStyle(
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.shade300,
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: 'Nhập câu hỏi của bạn...',
                      border: InputBorder.none,
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Color(0xFF00C47E)),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
