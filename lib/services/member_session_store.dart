import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token JWT do associado (app Movly) — persistido com secure storage.
class MemberSessionStore {
  MemberSessionStore({FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  static const _tokenKey = 'movly_member_access_token_v1';

  final FlutterSecureStorage _secure;
  String? _memoryToken;

  Future<String?> loadAccessToken() async {
    if (_memoryToken != null && _memoryToken!.isNotEmpty) {
      return _memoryToken;
    }
    final token = await _secure.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) {
      _memoryToken = token;
    }
    return token;
  }

  Future<void> saveAccessToken(String token) async {
    final trimmed = token.trim();
    _memoryToken = trimmed;
    await _secure.write(key: _tokenKey, value: trimmed);
  }

  Future<void> clear() async {
    _memoryToken = null;
    await _secure.delete(key: _tokenKey);
  }

  bool get hasMemoryToken => _memoryToken != null && _memoryToken!.isNotEmpty;
}

/// Referência global leve para o ConnectApi injetar Authorization sem acoplamento circular.
class MemberAccessTokenHolder {
  static String? token;
}