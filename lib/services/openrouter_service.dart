import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../generated/build_config.dart';

class OpenRouterService {
  final String _baseUrl = 'https://openrouter.ai/api/v1';

  String get apiKey => BuildConfig.OPENROUTER_API_KEY;

  Future<String> recognizeFoodFromImage(File imageFile) async {
    try {
      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);

      final response = await http.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: {
          'Authorization': 'Bearer $apiKey',
          'HTTP-Referer': 'https://github.com',
          'X-Title': 'HealthTracker App',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'openai/gpt-4o-mini',
          'messages': [
            {
              'role': 'user',
              'content': [
                {
                  'type': 'text',
                  'text':
                      'Bạn là một chuyên gia dinh dưỡng. Hãy nhìn vào hình ảnh này và liệt kê các món ăn chính bạn thấy, phân tách bằng dấu phẩy. Chỉ liệt kê tên món ăn bằng tiếng Việt, ví dụ: "Phở bò, Bánh mì, Trứng ốp la". Nếu không nhận diện được món ăn nào, hãy trả về "unknown".',
                },
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
                },
              ],
            },
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'] ?? 'unknown';
      } else {
        debugPrint(
          'OpenRouter error: ${response.statusCode} - ${response.body}',
        );
        return 'unknown';
      }
    } catch (e) {
      debugPrint('Error recognizing food from image: $e');
      return 'unknown';
    }
  }

  Future<String> askHealthQuestion(
    String question, {
    String? contextData,
  }) async {
    try {
      String systemPrompt =
          '''Bạn là chuyên gia sức khỏe tích hợp trong ứng dụng HealthTracker.

QUY TẮC TRẢ LỜI (BẮT BUỘC THỰC HIỆN):
1. Trả lời NGẮN GỌN, DỄ HIỂU
2. Sử dụng bullet point TIẾNG VIỆT (dùng ký tự "-" hoặc "•")
3. KHÔNG dùng ký tự |, --- hay bất kỳ định dạng bảng nào
4. KHÔNG dùng từ chuyên môn khó
5. Mỗi ý trên một dòng riêng
6. Dùng ngôn ngữ nói hàng ngày, thân thiện

VÍ DỤ TRẢ LỜI ĐÚNG:
- Ăn sáng: chén yến mạch + 10 quả hạch đậu
- Ăn trưa: 100g thịt gà + rau xanh
- Ăn tối: canh cá + cơm''';

      if (contextData != null && contextData.isNotEmpty) {
        systemPrompt =
            '''
$systemPrompt

Dưới đây là thông tin sức khỏe cá nhân của người dùng hiện tại (nếu có):
$contextData

Vui lòng sử dụng thông tin này để trả lời câu hỏi một cách cá nhân hóa.
''';
      }

      final response = await http.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: {
          'Authorization': 'Bearer $apiKey',
          'HTTP-Referer': 'https://github.com',
          'X-Title': 'HealthTracker App',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'openai/gpt-oss-20b:free',
          'messages': [
            {'role': 'system', 'content': systemPrompt},
            {'role': 'user', 'content': question},
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'] ??
            'Xin lỗi, tôi không thể trả lời câu hỏi này lúc này.';
      } else {
        debugPrint(
          'OpenRouter error: ${response.statusCode} - ${response.body}',
        );
        return 'Đã có lỗi xảy ra khi kết nối với AI (${response.statusCode}). Vui lòng thử lại sau.';
      }
    } catch (e) {
      debugPrint('Error asking health question: $e');
      return 'Đã có lỗi xảy ra khi kết nối với AI ($e). Vui lòng thử lại sau.';
    }
  }
}
