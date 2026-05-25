import 'dart:math';

import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server/gmail.dart';

class EmailService {
  static final EmailService _instance = EmailService._internal();
  factory EmailService() => _instance;
  EmailService._internal();

  static const String _smtpEmail = 'quanghuy22130504@gmail.com';
  static const String _smtpAppPassword = 'zptw oylt fagy qriv';

  Future<void> sendWelcomeEmail({
    required String userName,
    required String toEmail,
  }) async {
    final message = Message()
      ..from = const Address(_smtpEmail, 'VietHealth 360')
      ..recipients.add(toEmail)
      ..subject = 'Chao mung ban den voi VietHealth 360'
      ..text = '''
Xin chao $userName,

Cam on ban da dang ky tai khoan tren VietHealth 360.
Chuc ban co hanh trinh cham soc suc khoe hieu qua cung ung dung.

Tran trong,
VietHealth 360
''';

    await _send(message);
  }

  Future<String> sendForgotPasswordEmail({
    required String toEmail,
  }) async {
    final newPassword = _generateRandomPassword();
    final message = Message()
      ..from = const Address(_smtpEmail, 'VietHealth 360')
      ..recipients.add(toEmail)
      ..subject = 'Mat khau moi cua ban - VietHealth 360'
      ..text = '''
Xin chao,

Ban vua yeu cau cap lai mat khau.
Mat khau moi cua ban la: $newPassword

Vui long dang nhap va doi mat khau sau khi vao app de dam bao an toan.

Tran trong,
VietHealth 360
''';

    await _send(message);
    return newPassword;
  }

  Future<void> _send(Message message) async {
    final smtpServer = gmail(_smtpEmail, _smtpAppPassword);
    await send(message, smtpServer);
  }

  String _generateRandomPassword({int length = 10}) {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }
}
