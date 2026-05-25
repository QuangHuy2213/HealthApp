import 'package:shared_preferences/shared_preferences.dart';

class AuthSessionService {
  static const String _rememberKey = 'remember_login';
  static const String _rememberCredentialsKey = 'remember_credentials';
  static const String _userIdKey = 'remember_user_id';
  static const String _userNameKey = 'remember_user_name';
  static const String _userRoleKey = 'remember_user_role';
  static const String _userEmailKey = 'remember_user_email';
  static const String _savedEmailKey = 'saved_login_email';
  static const String _savedPasswordKey = 'saved_login_password';

  Future<void> saveSession({
    required bool rememberMe,
    required int userId,
    required String userName,
    required String role,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (!rememberMe) {
      await clearSession();
      return;
    }

    await prefs.setInt(_userIdKey, userId);
    await prefs.setString(_userNameKey, userName);
    await prefs.setString(_userRoleKey, role);
    await prefs.setString(_userEmailKey, email);
    // Mark remember flag only after all fields are saved successfully.
    await prefs.setBool(_rememberKey, true);
  }

  Future<void> saveLoginCredentials({
    required bool rememberCredentials,
    required String email,
    required String password,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (!rememberCredentials) {
      await clearLoginCredentials();
      return;
    }

    await prefs.setString(_savedEmailKey, email);
    await prefs.setString(_savedPasswordKey, password);
    await prefs.setBool(_rememberCredentialsKey, true);
  }

  Future<Map<String, String>?> getSavedLoginCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberCredentials =
        prefs.getBool(_rememberCredentialsKey) ?? false;
    if (!rememberCredentials) return null;
    final email = prefs.getString(_savedEmailKey) ?? '';
    final password = prefs.getString(_savedPasswordKey) ?? '';
    return {'email': email, 'password': password};
  }

  Future<bool> shouldRememberCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberCredentialsKey) ?? false;
  }

  Future<void> clearLoginCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_rememberCredentialsKey);
    await prefs.remove(_savedEmailKey);
    await prefs.remove(_savedPasswordKey);
  }

  Future<Map<String, dynamic>?> getRememberedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(_rememberKey) ?? false;
    if (!remember) return null;

    final rawUserId = prefs.get(_userIdKey);
    final userId = rawUserId is int
        ? rawUserId
        : (rawUserId is num ? rawUserId.toInt() : null);
    final userName = prefs.getString(_userNameKey);
    final role = prefs.getString(_userRoleKey);
    final email = prefs.getString(_userEmailKey);
    if (userId == null || userName == null || role == null) {
      // Clear corrupted/incomplete remembered session.
      await clearSession();
      return null;
    }

    return {
      'user_id': userId,
      'user_name': userName,
      'role': role,
      'email': email ?? '',
    };
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_rememberKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userNameKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_userEmailKey);
  }

  Future<void> logout({required bool preserveRememberedCredentials}) async {
    await clearSession();
    if (!preserveRememberedCredentials) {
      await clearLoginCredentials();
    }
  }
}
