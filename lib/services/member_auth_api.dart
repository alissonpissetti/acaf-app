import 'dart:convert';
import 'dart:io';

import '../config/api_config.dart';
import '../models/member_session.dart';

class MemberAuthApi {
  MemberAuthApi({String? baseUrl})
      : _baseUrl = (baseUrl ?? ApiConfig.resolveBaseUrl()).replaceAll(RegExp(r'/+$'), '');

  final String _baseUrl;

  Uri _uri(String path) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_baseUrl/api$normalized');
  }

  Future<MemberAuthResult> signup({
    required String name,
    required String email,
    required String password,
    String? cpf,
    String? mobilePhone,
    String? enrollmentCode,
  }) async {
    return _postSession('/member/auth/signup', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      if (cpf != null && cpf.trim().isNotEmpty) 'cpf': cpf.trim(),
      if (mobilePhone != null && mobilePhone.trim().isNotEmpty) 'mobilePhone': mobilePhone.trim(),
      if (enrollmentCode != null && enrollmentCode.trim().isNotEmpty)
        'enrollmentCode': enrollmentCode.trim(),
    });
  }

  Future<MemberPasswordResetResult> requestPasswordReset({
    required String login,
    required String channel,
  }) async {
    return _postAction('/member/auth/password-reset/request', {
      'login': login.trim(),
      'channel': channel,
    });
  }

  Future<MemberPasswordResetResult> confirmPasswordReset({
    required String login,
    required String channel,
    required String code,
    required String newPassword,
  }) async {
    return _postAction('/member/auth/password-reset/confirm', {
      'login': login.trim(),
      'channel': channel,
      'code': code.trim(),
      'newPassword': newPassword,
    });
  }

  Future<MemberAuthResult> login({
    required String login,
    required String password,
    String? enrollmentCode,
  }) async {
    return _postSession('/member/auth/login', {
      'login': login.trim(),
      'password': password,
      if (enrollmentCode != null && enrollmentCode.trim().isNotEmpty)
        'enrollmentCode': enrollmentCode.trim(),
    });
  }

  /// Envia avatar para o servidor (`avatarUrl` no cadastro do usuário, visível no adm).
  Future<String?> uploadAvatar({
    required String accessToken,
    required List<int> bytes,
  }) async {
    final client = HttpClient();
    try {
      final boundary = '----movly${DateTime.now().millisecondsSinceEpoch}';
      final req = await client.postUrl(_uri('/member/auth/me/avatar'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );

      final body = <int>[];
      void writeString(String value) => body.addAll(utf8.encode(value));

      writeString('--$boundary\r\n');
      writeString('Content-Disposition: form-data; name="avatar"; filename="avatar.jpg"\r\n');
      writeString('Content-Type: image/jpeg\r\n\r\n');
      body.addAll(bytes);
      writeString('\r\n--$boundary--\r\n');

      req.add(body);
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok && res.statusCode != HttpStatus.created) {
        return null;
      }
      final map = jsonDecode(text) as Map<String, dynamic>;
      final url = map['avatarUrl'];
      return url is String && url.trim().isNotEmpty ? url.trim() : null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<bool> removeAvatar({required String accessToken}) async {
    final client = HttpClient();
    try {
      final req = await client.deleteUrl(_uri('/member/auth/me/avatar'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) return false;
      await res.drain();
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  Future<bool> syncConnectProfile({required String accessToken}) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(_uri('/member/auth/sync-connect'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok && res.statusCode != HttpStatus.created) {
        return false;
      }
      await res.drain();
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  Future<MemberSession?> me({required String accessToken}) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(_uri('/member/auth/me'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok) return null;
      final map = jsonDecode(body) as Map<String, dynamic>;
      return MemberSession.fromMeJson(map, accessToken: accessToken);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<MemberPasswordResetResult> _postAction(String path, Map<String, dynamic> body) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(_uri(path));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok && res.statusCode != HttpStatus.created) {
        return MemberPasswordResetResult(
          ok: false,
          errorMessage: _messageFromBody(text),
        );
      }
      final map = jsonDecode(text) as Map<String, dynamic>;
      final message = map['message'];
      final deliveredRaw = map['delivered'];
      final delivered =
          deliveredRaw == true || (deliveredRaw == null && map['ok'] == true);
      return MemberPasswordResetResult(
        ok: true,
        message: message is String && message.trim().isNotEmpty ? message.trim() : null,
        delivered: delivered,
        hint: map['hint'] is String ? (map['hint'] as String).trim() : null,
      );
    } catch (_) {
      return const MemberPasswordResetResult(
        ok: false,
        errorMessage: 'Falha de conexão com o servidor.',
      );
    } finally {
      client.close();
    }
  }

  Future<MemberAuthResult> _postSession(String path, Map<String, dynamic> body) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(_uri(path));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok && res.statusCode != HttpStatus.created) {
        return MemberAuthResult(
          ok: false,
          errorMessage: _messageFromBody(text),
        );
      }
      final map = jsonDecode(text) as Map<String, dynamic>;
      final token = map['accessToken'] as String?;
      if (token == null || token.trim().isEmpty) {
        return const MemberAuthResult(ok: false, errorMessage: 'Resposta inválida do servidor.');
      }
      return MemberAuthResult(
        ok: true,
        session: MemberSession.fromAuthJson(map, accessToken: token.trim()),
      );
    } catch (_) {
      return const MemberAuthResult(ok: false, errorMessage: 'Falha de conexão com o servidor.');
    } finally {
      client.close();
    }
  }

  String _messageFromBody(String text) {
    try {
      final parsed = jsonDecode(text) as Map<String, dynamic>;
      final raw = parsed['message'];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      if (raw is List && raw.isNotEmpty) {
        return raw.map((e) => e.toString()).join(' ');
      }
    } catch (_) {}
    return 'Não foi possível concluir o login.';
  }
}

class MemberPasswordResetResult {
  const MemberPasswordResetResult({
    required this.ok,
    this.message,
    this.errorMessage,
    this.delivered,
    this.hint,
  });

  final bool ok;
  final String? message;
  final String? errorMessage;
  final bool? delivered;
  final String? hint;
}

class MemberAuthResult {
  const MemberAuthResult({
    required this.ok,
    this.session,
    this.errorMessage,
  });

  final bool ok;
  final MemberSession? session;
  final String? errorMessage;
}