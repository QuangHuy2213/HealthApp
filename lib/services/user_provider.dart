import 'package:flutter/material.dart';

class UserProvider extends ChangeNotifier {
  static final UserProvider _instance = UserProvider._internal();
  factory UserProvider() => _instance;
  UserProvider._internal();

  Map<String, dynamic>? _currentUser;
  Map<String, dynamic>? get currentUser => _currentUser;

  void setUser(Map<String, dynamic>? user) {
    _currentUser = user;
    notifyListeners();
  }

  void updateAvatar(String avatarUrl) {
    if (_currentUser != null) {
      _currentUser!['avatar_url'] = avatarUrl;
      notifyListeners();
    }
  }

  void updateName(String name) {
    if (_currentUser != null) {
      _currentUser!['full_name'] = name;
      notifyListeners();
    }
  }
}
