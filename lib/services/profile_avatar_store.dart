import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cache local do avatar; o servidor (Nextcloud) é a fonte de verdade (`avatarUrl` no usuário).
class ProfileAvatarStore {
  static const _keyPrefix = 'movly_profile_avatar_path_v1_';
  static const _syncedUrlPrefix = 'movly_profile_avatar_synced_url_v1_';
  static const _pendingFlagPrefix = 'movly_profile_avatar_pending_v1_';

  static String normalizeUserId(String userId) => userId.trim();

  String _pathKeyFor(String userId) => '$_keyPrefix${normalizeUserId(userId)}';
  String _syncedUrlKeyFor(String userId) => '$_syncedUrlPrefix${normalizeUserId(userId)}';
  String _pendingKeyFor(String userId) => '$_pendingFlagPrefix${normalizeUserId(userId)}';

  Future<File> _canonicalAvatarFile(String userId) async {
    final dir = await getApplicationDocumentsDirectory();
    final id = normalizeUserId(userId);
    return File('${dir.path}/profile_avatar_$id.jpg');
  }

  Future<File> _pendingAvatarFile(String userId) async {
    final dir = await getApplicationDocumentsDirectory();
    final id = normalizeUserId(userId);
    return File('${dir.path}/profile_avatar_pending_$id.jpg');
  }

  Future<String?> loadPathForUser(String userId) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return null;

    final prefs = await SharedPreferences.getInstance();
    final key = _pathKeyFor(id);
    final stored = prefs.getString(key)?.trim();
    if (stored != null && stored.isNotEmpty && File(stored).existsSync()) {
      return stored;
    }

    final canonical = await _canonicalAvatarFile(id);
    if (canonical.existsSync()) {
      final path = canonical.path;
      await prefs.setString(key, path);
      return path;
    }

    if (stored != null) {
      await prefs.remove(key);
    }
    return null;
  }

  Future<String> saveAvatarFile({
    required String userId,
    required List<int> bytes,
  }) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) {
      throw StateError('Não é possível salvar avatar sem userId.');
    }
    final file = await _canonicalAvatarFile(id);
    await file.writeAsBytes(bytes, flush: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pathKeyFor(id), file.path);
    return file.path;
  }

  Future<void> saveSyncedRemoteUrl(String userId, String url) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_syncedUrlKeyFor(id), url.trim());
  }

  Future<String?> loadSyncedRemoteUrl(String userId) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_syncedUrlKeyFor(id))?.trim();
  }

  Future<void> clearSyncedRemoteUrl(String userId) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_syncedUrlKeyFor(id));
  }

  Future<void> savePendingUpload({
    required String userId,
    required List<int> bytes,
  }) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return;
    final file = await _pendingAvatarFile(id);
    await file.writeAsBytes(bytes, flush: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pendingKeyFor(id), true);
  }

  Future<Uint8List?> loadPendingBytes(String userId) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_pendingKeyFor(id)) != true) return null;
    final file = await _pendingAvatarFile(id);
    if (!file.existsSync()) {
      await prefs.remove(_pendingKeyFor(id));
      return null;
    }
    return file.readAsBytes();
  }

  Future<void> clearPendingUpload(String userId) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingKeyFor(id));
    final file = await _pendingAvatarFile(id);
    if (file.existsSync()) {
      await file.delete();
    }
  }

  Future<void> clearForUser(String userId) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final key = _pathKeyFor(id);
    final path = prefs.getString(key);
    await prefs.remove(key);
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (file.existsSync()) {
        await file.delete();
      }
    }
    final canonical = await _canonicalAvatarFile(id);
    if (canonical.existsSync()) {
      await canonical.delete();
    }
  }

  /// Baixa o avatar do servidor quando a URL remota mudou ou não há cache local.
  Future<String?> downloadFromUrl({
    required String userId,
    required String url,
  }) async {
    final id = normalizeUserId(userId);
    if (id.isEmpty) return null;
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;

    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(trimmed));
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) return null;
      final bytes = await res.fold<List<int>>(<int>[], (prev, chunk) => prev..addAll(chunk));
      if (bytes.isEmpty) return null;
      final path = await saveAvatarFile(userId: id, bytes: bytes);
      await saveSyncedRemoteUrl(userId, trimmed);
      return path;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<void> clearAllStoredAvatars() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_keyPrefix)).toList();
    for (final key in keys) {
      final path = prefs.getString(key);
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (file.existsSync()) {
          await file.delete();
        }
      }
      await prefs.remove(key);
    }
    final extraPrefixes = [_syncedUrlPrefix, _pendingFlagPrefix];
    for (final prefix in extraPrefixes) {
      for (final key in prefs.getKeys().where((k) => k.startsWith(prefix)).toList()) {
        await prefs.remove(key);
      }
    }
  }
}