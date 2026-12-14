import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  AuthService._();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'jwt_token';
  static const _userKey = 'jwt_user';

  static final ValueNotifier<Map<String, dynamic>?> currentUser = ValueNotifier(null);

  static String? _token;
  static String? get token => _token;
  static bool get isLoggedIn => _token != null;

  static String get userName => currentUser.value?['userName'] ?? '';
  static List<String> get roles =>
    (currentUser.value?['roles'] as List?)?.cast<String>() ?? const [];
  static bool get isAdmin => roles.contains('Admin');

  static Future<void> init() async {
    try{
      final token = await _storage.read(key: _tokenKey);
      final userJson = await _storage.read(key: _userKey);
      if ( token == null || userJson == null) return;

      final user = jsonDecode(userJson) as Map<String, dynamic>;

      final expires = DateTime.tryParse(user['expires']?.toString() ?? '');
      if (expires != null && expires.isBefore(DateTime.now())) {
        await logout();
        return;
      }

      _token = token;
      currentUser.value = user;
    } catch (_) {
      await logout();
    }
  }

  static Future<void> login(Map<String, dynamic> response) async {
    final token = response['token'] as String?;
    if (token == null) throw StateError('Sunucu token döndürmedi.');

    _token = token;
    currentUser.value = response;
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(response));
  }

  // Profil düzenlenince oturumdaki ad/e-posta da değişsin (token aynı kalır)
  static Future<void> updateUser(Map<String, dynamic> changes) async {
    final user = currentUser.value;
    if (user == null) return;
    final updated = {...user, ...changes};
    currentUser.value = updated;
    await _storage.write(key: _userKey, value: jsonEncode(updated));
  }

  static Future<void> logout() async {
    _token = null;
    currentUser.value = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}