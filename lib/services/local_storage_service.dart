import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auth_user_model.dart';

class LocalStorageService {
  static const String _userKey = 'authenticated_user';

  // Save user profile locally
  Future<void> saveUser(AuthUserModel user) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _userKey,
      jsonEncode(user.toJson()),
    );
  }

  Future<AuthUserModel?> getUser() async {
    final prefs = await SharedPreferences.getInstance();

    final data = prefs.getString(_userKey);

    if (data == null) return null;

    return AuthUserModel.fromJson(jsonDecode(data));
  }

  Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_userKey);
  }
}