import 'dart:convert';
import 'dart:io';

import '../config/api_config.dart';
import 'member_session_store.dart';
import '../models/daily_pass_offer.dart';
import '../models/member_check_in_history.dart';
import '../models/modality_schedule.dart';

/// Cliente HTTP da connect-api para o app associado.
class ConnectApi {
  ConnectApi({String? baseUrl}) : _baseUrl = (baseUrl ?? ApiConfig.resolveBaseUrl()).replaceAll(RegExp(r'/+$'), '');

  final String _baseUrl;

  /// Mensagens da API em linguagem para o associado (evita jargão interno).
  static String userFacingMessage(String? raw) {
    if (raw == null) return 'Não foi possível completar a operação.';
    final message = raw.trim();
    if (message.isEmpty) return 'Não foi possível completar a operação.';

    const legacyNoActivePlan =
        'Não há assinatura Connect ativa para este titular.';
    const currentNoActivePlan =
        'Não encontramos um plano app ativo para este cadastro. Assine um plano ou confira se o benefício da empresa já foi liberado.';
    const legacyCheckInPlan =
        'Plano app não encontrado ou inativo. Ative sua assinatura no app.';

    if (message == legacyNoActivePlan || message == currentNoActivePlan) {
      return 'Não encontramos um plano ativo nesta conta. '
          'Assine um plano em Minha conta ou combine com o RH se o benefício da empresa ainda não foi liberado.';
    }
    if (message == legacyCheckInPlan) {
      return 'Não identificamos sua assinatura Movly neste check-in. '
          'Abra Minha conta, confira se o plano está ativo e tente de novo.';
    }

    return message;
  }

  void _applyBearer(HttpClientRequest req) {
    final token = MemberAccessTokenHolder.token?.trim();
    if (token != null && token.isNotEmpty) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
  }

  Uri? _uri(String apiPath) {
    if (apiPath.startsWith('/api/')) {
      return Uri.parse('$_baseUrl$apiPath');
    }
    final normalized = apiPath.startsWith('/') ? apiPath : '/$apiPath';
    return Uri.parse('$_baseUrl/api$normalized');
  }

  Future<Map<String, dynamic>?> _getJson(String apiPath) async {
    final uri = _uri(apiPath);
    if (uri == null) return null;
    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      _applyBearer(req);
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) return null;
      final body = await res.transform(utf8.decoder).join();
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<ConnectMemberProfile?> fetchConnectMemberMe() async {
    final map = await _getJson('/connect/member/me');
    if (map == null) return null;
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) return null;
    return ConnectMemberProfile.fromJson(profile);
  }

  Future<List<ConnectBillingStatementRow>> fetchConnectBillingStatementMe() async {
    final map = await _getJson('/connect/billing-statement/me');
    if (map == null) return const [];
    final rows = map['entries'] as List<dynamic>? ?? const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(ConnectBillingStatementRow.fromJson)
        .toList();
  }

  Future<List<MemberCheckInHistoryItem>> fetchConnectMemberCheckInsMe({int limit = 30}) async {
    final map = await _getJson('/connect/member/me/check-ins?limit=$limit');
    if (map == null) return const [];
    final rows = map['items'] as List<dynamic>? ?? const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(MemberCheckInHistoryItem.fromJson)
        .toList();
  }

  Future<Map<String, dynamic>?> fetchDomain() => _getJson('/domain');

  Future<EnrollmentValidationResult> validateEnrollmentCode(
    String code, {
    required String cpf,
  }) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      return const EnrollmentValidationResult(
        ok: false,
        errorMessage: 'Informe o código de adesão.',
      );
    }
    final cpfDigits = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfDigits.length != 11) {
      return const EnrollmentValidationResult(
        ok: false,
        errorMessage: 'Informe o CPF cadastrado pelo RH da sua empresa.',
      );
    }
    final uri = _uri(
      '/connect/enrollment/validate'
      '?code=${Uri.encodeQueryComponent(trimmed)}'
      '&cpf=${Uri.encodeQueryComponent(cpfDigits)}',
    );
    if (uri == null) {
      return const EnrollmentValidationResult(
        ok: false,
        errorMessage: 'API indisponível.',
      );
    }
    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok) {
        try {
          final parsed = jsonDecode(body) as Map<String, dynamic>;
          final raw = parsed['message'];
          final message = raw is String
              ? raw
              : (raw is Map ? raw['message'] as String? : null) ??
                  'Código inválido ou expirado.';
          return EnrollmentValidationResult(ok: false, errorMessage: message);
        } catch (_) {
          return const EnrollmentValidationResult(
            ok: false,
            errorMessage: 'Código inválido ou expirado.',
          );
        }
      }
      final map = jsonDecode(body) as Map<String, dynamic>;
      return EnrollmentValidationResult(
        ok: true,
        companyName: map['companyName'] as String?,
        code: map['code'] as String?,
        hint: map['hint'] as String?,
        collaboratorName: map['collaboratorName'] as String?,
        collaboratorEmail: map['collaboratorEmail'] as String?,
      );
    } catch (_) {
      return const EnrollmentValidationResult(
        ok: false,
        errorMessage: 'Falha de conexão com o servidor.',
      );
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>?> fetchConnectPlanQuotes(String enrollmentCode) async {
    final code = enrollmentCode.trim();
    if (code.isEmpty) return null;
    return _getJson('/connect/plan-quotes?code=${Uri.encodeQueryComponent(code)}');
  }

  Future<Map<String, dynamic>?> fetchCatalog({String? city, String? q}) async {
    final params = <String>[];
    if (city != null && city.trim().isNotEmpty) {
      params.add('city=${Uri.encodeQueryComponent(city.trim())}');
    }
    if (q != null && q.trim().isNotEmpty) {
      params.add('q=${Uri.encodeQueryComponent(q.trim())}');
    }
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    return _getJson('/catalog$query');
  }

  Future<List<String>> fetchCatalogCities() async {
    final map = await _getJson('/catalog/cities');
    if (map == null) return const [];
    return (map['cities'] as List<dynamic>?)?.cast<String>() ?? const [];
  }

  /// Detalhe da unidade no catálogo (inclui endereço completo quando a listagem estiver desatualizada).
  Future<Map<String, dynamic>?> fetchCatalogUnit(String unitId) async {
    return _getJson('/catalog/units/${Uri.encodeComponent(unitId)}');
  }

  Future<GymPortalUnitPublic?> fetchUnitPublic(String unitId) async {
    final map = await _getJson('/units/$unitId/public');
    if (map == null) return null;
    final unit = map['unit'] as Map<String, dynamic>;
    return GymPortalUnitPublic.fromJson(
      networkId: map['networkId'] as String,
      networkName: map['networkName'] as String,
      scheduledModalities:
          (map['scheduledModalities'] as List<dynamic>?)?.cast<String>() ?? const [],
      unit: unit,
    );
  }

  Future<ModalityAvailabilityFetchResult> fetchModalityAvailability({
    required String unitId,
    required String from,
    required String to,
    String? modality,
  }) async {
    final baseUri = _uri('/units/$unitId/modality-availability');
    if (baseUri == null) {
      return const ModalityAvailabilityFetchResult(
        ok: false,
        errorMessage: 'API indisponível.',
      );
    }

    final params = <String, String>{'from': from, 'to': to};
    final modalityTrimmed = modality?.trim();
    if (modalityTrimmed != null && modalityTrimmed.isNotEmpty) {
      params['modality'] = modalityTrimmed;
    }
    final uri = baseUri.replace(queryParameters: params);

    final client = HttpClient();
    try {
      final req = await client.getUrl(uri);
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok) {
        try {
          final parsed = jsonDecode(body) as Map<String, dynamic>;
          final raw = parsed['message'];
          final message = raw is String
              ? raw
              : (raw is Map ? raw['message'] as String? : null) ??
                  'Não foi possível carregar os horários.';
          return ModalityAvailabilityFetchResult(ok: false, errorMessage: message);
        } catch (_) {
          return const ModalityAvailabilityFetchResult(
            ok: false,
            errorMessage: 'Não foi possível carregar os horários.',
          );
        }
      }

      final map = jsonDecode(body) as Map<String, dynamic>;
      final slots = (map['slots'] as List<dynamic>? ?? const [])
          .map((item) => ModalityAvailabilitySlot.fromJson(item as Map<String, dynamic>))
          .where((slot) => slot.occurrenceKey.isNotEmpty && slot.occurrenceDate.isNotEmpty)
          .toList();
      return ModalityAvailabilityFetchResult(ok: true, slots: slots);
    } catch (_) {
      return const ModalityAvailabilityFetchResult(
        ok: false,
        errorMessage: 'Falha de conexão com o servidor.',
      );
    } finally {
      client.close();
    }
  }

  Future<ReservationCreateResult> createReservation({
    required String unitId,
    required String occurrenceDate,
    String? slotTemplateId,
    String? overrideId,
    required String holderName,
  }) async {
    final uri = _uri('/modality-reservations');
    if (uri == null) {
      return const ReservationCreateResult(
        ok: false,
        errorMessage: 'API indisponível.',
      );
    }
    final client = HttpClient();
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(
        jsonEncode({
          'unitId': unitId,
          'occurrenceDate': occurrenceDate,
          if (slotTemplateId != null) 'slotTemplateId': slotTemplateId,
          if (overrideId != null) 'overrideId': overrideId,
          'holderName': holderName,
        }),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok && res.statusCode != HttpStatus.created) {
        try {
          final parsed = jsonDecode(body) as Map<String, dynamic>;
          final raw = parsed['message'];
          final message = raw is String
              ? raw
              : (raw is Map ? raw['message'] as String? : null) ??
                  'Não foi possível reservar este horário.';
          return ReservationCreateResult(ok: false, errorMessage: message);
        } catch (_) {
          return const ReservationCreateResult(
            ok: false,
            errorMessage: 'Não foi possível reservar este horário.',
          );
        }
      }
      return ReservationCreateResult(
        ok: true,
        reservation: ModalityReservation.fromJson(jsonDecode(body) as Map<String, dynamic>),
      );
    } catch (_) {
      return const ReservationCreateResult(
        ok: false,
        errorMessage: 'Falha de conexão com o servidor.',
      );
    } finally {
      client.close();
    }
  }

  Future<bool> cancelReservation(String reservationId) async {
    final uri = _uri('/modality-reservations/$reservationId');
    if (uri == null) return false;
    final client = HttpClient();
    try {
      final req = await client.deleteUrl(uri);
      final res = await req.close();
      return res.statusCode == HttpStatus.ok;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  Future<List<ModalityReservation>> fetchMyReservations(String holderName) async {
    final map = await _getJson(
      '/modality-reservations?holderName=${Uri.encodeQueryComponent(holderName)}',
    );
    if (map == null) return const [];
    final rows = map['reservations'] as List<dynamic>? ?? const [];
    return rows
        .map((item) => ModalityReservation.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<DailyPassOffersResponse?> fetchDailyPassOffers({
    required String unitId,
    required String date,
  }) async {
    final map = await _getJson('/units/$unitId/daily-pass-offers?date=$date');
    if (map == null) return null;
    return DailyPassOffersResponse.fromJson(map);
  }

  Future<GeoCheckInApiResult> requestGeoCheckIn({
    required String unitId,
    required String code,
    required String holderName,
    required double latitude,
    required double longitude,
  }) async {
    final uri = _uri('/check-ins/request');
    if (uri == null) {
      return const GeoCheckInApiResult(ok: false, message: 'API indisponível.');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      _applyBearer(req);
      req.write(
        jsonEncode({
          'unitId': unitId,
          'code': code,
          'holderName': holderName,
          'latitude': latitude,
          'longitude': longitude,
        }),
      );
      final res = await req.close().timeout(const Duration(seconds: 45));
      final body = await res.transform(utf8.decoder).join();
      try {
        final parsed = jsonDecode(body) as Map<String, dynamic>;
        if (parsed['ok'] == true) {
          final msg = parsed['message'];
          return GeoCheckInApiResult(
            ok: true,
            message: msg is String ? msg : 'Check-in liberado automaticamente.',
          );
        }
        if (res.statusCode != HttpStatus.ok) {
          final raw = parsed['message'];
          final message = raw is String
              ? raw
              : (raw is Map ? raw['message'] as String? : null) ??
                  'Não foi possível fazer check-in.';
          return GeoCheckInApiResult(ok: false, message: message);
        }
      } catch (_) {
        if (res.statusCode != HttpStatus.ok) {
          return const GeoCheckInApiResult(ok: false, message: 'Não foi possível fazer check-in.');
        }
      }
      return const GeoCheckInApiResult(ok: true, message: 'Check-in liberado automaticamente.');
    } catch (_) {
      return const GeoCheckInApiResult(ok: false, message: 'Falha de conexão com o servidor.');
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>?> _postJson(String apiPath, Map<String, dynamic> body) async {
    final uri = _uri(apiPath);
    if (uri == null) return null;
    final client = HttpClient();
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      _applyBearer(req);
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok && res.statusCode != HttpStatus.created) {
        try {
          final parsed = jsonDecode(text) as Map<String, dynamic>;
          return {'ok': false, 'message': _messageFromBody(parsed)};
        } catch (_) {
          return {'ok': false, 'message': 'Não foi possível completar a operação.'};
        }
      }
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>?> _deleteJson(String apiPath) async {
    final uri = _uri(apiPath);
    if (uri == null) return null;
    final client = HttpClient();
    try {
      final req = await client.deleteUrl(uri);
      _applyBearer(req);
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok) {
        try {
          final parsed = jsonDecode(text) as Map<String, dynamic>;
          return {'ok': false, 'message': _messageFromBody(parsed)};
        } catch (_) {
          return {'ok': false, 'message': 'Não foi possível completar a operação.'};
        }
      }
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>?> _patchJson(String apiPath, Map<String, dynamic> body) async {
    final uri = _uri(apiPath);
    if (uri == null) return null;
    final client = HttpClient();
    try {
      final req = await client.patchUrl(uri);
      req.headers.contentType = ContentType.json;
      _applyBearer(req);
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok) {
        try {
          final parsed = jsonDecode(text) as Map<String, dynamic>;
          return {'ok': false, 'message': _messageFromBody(parsed)};
        } catch (_) {
          return {'ok': false, 'message': 'Não foi possível completar a operação.'};
        }
      }
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>?> _putJson(String apiPath, Map<String, dynamic> body) async {
    final uri = _uri(apiPath);
    if (uri == null) return null;
    final client = HttpClient();
    try {
      final req = await client.putUrl(uri);
      req.headers.contentType = ContentType.json;
      _applyBearer(req);
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != HttpStatus.ok) {
        try {
          final parsed = jsonDecode(text) as Map<String, dynamic>;
          return {'ok': false, 'message': _messageFromBody(parsed)};
        } catch (_) {
          return {'ok': false, 'message': 'Não foi possível completar a operação.'};
        }
      }
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  String _messageFromBody(Map<String, dynamic> parsed) {
    final raw = parsed['message'];
    if (raw is String && raw.trim().isNotEmpty) return userFacingMessage(raw);
    if (raw is List && raw.isNotEmpty) {
      return userFacingMessage(
        raw
          .map((e) {
            if (e is String && e.trim().isNotEmpty) return e.trim();
            if (e is Map && e['message'] is String) return (e['message'] as String).trim();
            return e.toString();
          })
          .where((s) => s.isNotEmpty)
          .join(' '),
      );
    }
    if (raw is Map && raw['message'] is String) {
      return userFacingMessage(raw['message'] as String);
    }
    final nested = parsed['error'];
    if (nested is String && nested.trim().isNotEmpty) {
      return userFacingMessage(nested);
    }
    return 'Não foi possível completar a operação.';
  }

  Future<List<ActiveDailyPassCode>> fetchActiveDailyPasses(String holderName) async {
    final trimmed = holderName.trim();
    if (trimmed.isEmpty) return const [];
    final map = await _getJson(
      '/connect/daily-passes?holderName=${Uri.encodeQueryComponent(trimmed)}',
    );
    if (map == null) return const [];
    final rows = map['passes'] as List<dynamic>? ?? const [];
    return rows
        .map((item) => ActiveDailyPassCode.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<ConnectBillingStatementRow>> fetchConnectBillingStatement(String holderName) async {
    final trimmed = holderName.trim();
    if (trimmed.isEmpty) return const [];
    final map = await _getJson(
      '/connect/billing-statement?holderName=${Uri.encodeQueryComponent(trimmed)}',
    );
    if (map == null) return const [];
    final rows = map['entries'] as List<dynamic>? ?? const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(ConnectBillingStatementRow.fromJson)
        .toList();
  }

  Future<ConnectMemberProfile?> fetchConnectMember(String holderName) async {
    final trimmed = holderName.trim();
    if (trimmed.isEmpty) return null;
    final map = await _getJson(
      '/connect/member?holderName=${Uri.encodeQueryComponent(trimmed)}',
    );
    if (map == null) return null;
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) return null;
    return ConnectMemberProfile.fromJson(profile);
  }

  Future<ConnectMemberApiResult> addConnectPaymentMethod({
    required String holderName,
    required String cardHolderName,
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required bool useForSubscription,
    String? brand,
    String? holderCpf,
    String? holderEmail,
    String? holderPhone,
  }) async {
    final map = await _postJson('/connect/payment-methods', {
      'holderName': holderName.trim(),
      'useForSubscription': useForSubscription,
      if (holderCpf != null && holderCpf.trim().isNotEmpty) 'holderCpf': holderCpf.trim(),
      if (holderEmail != null && holderEmail.trim().isNotEmpty) 'holderEmail': holderEmail.trim(),
      if (holderPhone != null && holderPhone.trim().isNotEmpty) 'holderPhone': holderPhone.trim(),
      'card': {
        'holderName': cardHolderName.trim(),
        'number': cardNumber,
        'expiryMonth': expiryMonth,
        'expiryYear': expiryYear,
        'cvv': cvv,
        if (brand != null && brand.trim().isNotEmpty) 'brand': brand.trim(),
      },
    });
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    return ConnectMemberApiResult(ok: true, profile: ConnectMemberProfile.fromJson(profile));
  }

  Future<ConnectMemberApiResult> setDefaultConnectPaymentMethod({
    required String holderName,
    required String paymentMethodId,
    bool applyToSubscription = false,
    String? holderCpf,
    String? holderEmail,
    String? holderPhone,
    String? cardNumber,
    String? cardCvv,
    String? cardHolderName,
    String? expiryMonth,
    String? expiryYear,
    String? brand,
  }) async {
    final map = await _patchJson('/connect/payment-methods/default', {
      'holderName': holderName.trim(),
      'paymentMethodId': paymentMethodId,
      if (applyToSubscription) 'applyToSubscription': true,
      if (holderCpf != null && holderCpf.trim().isNotEmpty) 'holderCpf': holderCpf.trim(),
      if (holderEmail != null && holderEmail.trim().isNotEmpty) 'holderEmail': holderEmail.trim(),
      if (holderPhone != null && holderPhone.trim().isNotEmpty) 'holderPhone': holderPhone.trim(),
      if (cardNumber != null && cardCvv != null)
        'card': {
          if (cardHolderName != null) 'holderName': cardHolderName.trim(),
          'number': cardNumber,
          if (expiryMonth != null) 'expiryMonth': expiryMonth,
          if (expiryYear != null) 'expiryYear': expiryYear,
          'cvv': cardCvv,
          if (brand != null) 'brand': brand,
        },
    });
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    return ConnectMemberApiResult(ok: true, profile: ConnectMemberProfile.fromJson(profile));
  }

  Future<ConnectMemberApiResult> removeConnectPaymentMethod({
    required String holderName,
    required String paymentMethodId,
  }) async {
    final map = await _deleteJson(
      '/connect/payment-methods/${Uri.encodeComponent(paymentMethodId)}'
      '?holderName=${Uri.encodeQueryComponent(holderName.trim())}',
    );
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    return ConnectMemberApiResult(ok: true, profile: ConnectMemberProfile.fromJson(profile));
  }

  Future<ConnectMemberApiResult> checkoutConnectSubscription({
    required String holderName,
    required String connectPlanId,
    String? paymentMethodId,
    String? cardHolderName,
    String? cardNumber,
    String? expiryMonth,
    String? expiryYear,
    String? cvv,
    String? companyName,
    String? holderCpf,
    String? holderEmail,
    String? holderPhone,
  }) async {
    final map = await _postJson('/connect/subscription/checkout', {
      'holderName': holderName.trim(),
      'connectPlanId': connectPlanId,
      if (paymentMethodId != null && paymentMethodId.trim().isNotEmpty)
        'paymentMethodId': paymentMethodId.trim(),
      if (companyName != null && companyName.trim().isNotEmpty) 'companyName': companyName.trim(),
      if (holderCpf != null && holderCpf.trim().isNotEmpty) 'holderCpf': holderCpf.trim(),
      if (holderEmail != null && holderEmail.trim().isNotEmpty) 'holderEmail': holderEmail.trim(),
      if (holderPhone != null && holderPhone.trim().isNotEmpty) 'holderPhone': holderPhone.trim(),
      if (cardNumber != null && cardNumber.trim().isNotEmpty)
        'card': {
          'holderName': (cardHolderName ?? '').trim(),
          'number': cardNumber,
          'expiryMonth': expiryMonth ?? '',
          'expiryYear': expiryYear ?? '',
          'cvv': cvv ?? '',
        },
    });
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    final gateway = map['gateway'];
    String? cardLastFour;
    String? subscriptionId;
    String? firstPaymentStatus;
    String? firstPaymentId;
    if (gateway is Map<String, dynamic>) {
      cardLastFour = gateway['cardLastFour'] as String?;
      subscriptionId = gateway['subscriptionId'] as String?;
      firstPaymentStatus = gateway['firstPaymentStatus'] as String?;
      firstPaymentId = gateway['firstPaymentId'] as String?;
    }
    final parsedProfile = ConnectMemberProfile.fromJson(profile);
    return ConnectMemberApiResult(
      ok: true,
      profile: parsedProfile,
      cardLastFour: cardLastFour ?? parsedProfile.cardLastFour,
      asaasSubscriptionId: subscriptionId ?? parsedProfile.asaasSubscriptionId,
      firstPaymentStatus: firstPaymentStatus,
      firstPaymentId: firstPaymentId,
    );
  }

  Future<ConnectPlanChangeApiResult> changeConnectSubscriptionPlan({
    required String holderName,
    required String connectPlanId,
  }) async {
    final map = await _patchJson('/connect/subscription/change-plan', {
      'holderName': holderName.trim(),
      'connectPlanId': connectPlanId,
    });
    if (map == null) {
      return const ConnectPlanChangeApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectPlanChangeApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profileRaw = map['profile'];
    ConnectMemberProfile? profile;
    if (profileRaw is Map<String, dynamic>) {
      profile = ConnectMemberProfile.fromJson(profileRaw);
    }
    final changeRaw = map['change'];
    String? kind;
    double? upgradeChargeNow;
    double? downgradeReceivable;
    if (changeRaw is Map<String, dynamic>) {
      kind = changeRaw['kind'] as String?;
      upgradeChargeNow = (changeRaw['upgradeChargeNow'] as num?)?.toDouble();
      downgradeReceivable = (changeRaw['downgradeReceivable'] as num?)?.toDouble();
    }
    String? paymentOutcome;
    String? upgradePaymentId;
    String? upgradePaymentStatus;
    final paymentRaw = map['payment'];
    if (paymentRaw is Map<String, dynamic>) {
      paymentOutcome = paymentRaw['outcome'] as String?;
      upgradePaymentId = paymentRaw['id'] as String?;
      upgradePaymentStatus = paymentRaw['gatewayStatus'] as String?;
    }
    final gatewayRaw = map['gateway'];
    if (gatewayRaw is Map<String, dynamic>) {
      upgradePaymentId ??= gatewayRaw['upgradePaymentId'] as String?;
      upgradePaymentStatus ??= gatewayRaw['upgradePaymentStatus'] as String?;
    }
    return ConnectPlanChangeApiResult(
      ok: true,
      profile: profile,
      kind: kind,
      upgradeChargeNow: upgradeChargeNow,
      downgradeReceivable: downgradeReceivable,
      paymentOutcome: paymentOutcome,
      upgradePaymentId: upgradePaymentId,
      upgradePaymentStatus: upgradePaymentStatus,
    );
  }

  Future<ConnectMemberApiResult> registerConnectSubscription({
    required String holderName,
    required String connectPlanId,
    String? companyName,
  }) async {
    final map = await _putJson('/connect/subscription', {
      'holderName': holderName.trim(),
      'connectPlanId': connectPlanId,
      if (companyName != null && companyName.trim().isNotEmpty) 'companyName': companyName.trim(),
      'active': true,
    });
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    return ConnectMemberApiResult(
      ok: true,
      profile: ConnectMemberProfile.fromJson(profile),
    );
  }

  Future<ConnectMemberApiResult> subscribeUnitGym({
    required String holderName,
    required String unitId,
    required String planId,
    required String connectPlanId,
    required String planName,
    required double pricePerMonth,
  }) async {
    final map = await _postJson('/connect/unit-subscription', {
      'holderName': holderName.trim(),
      'unitId': unitId,
      'planId': planId,
      'connectPlanId': connectPlanId,
      'planName': planName,
      'pricePerMonth': pricePerMonth,
    });
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    return ConnectMemberApiResult(
      ok: true,
      profile: ConnectMemberProfile.fromJson(profile),
    );
  }

  Future<ConnectMemberApiResult> setConnectPrimaryGym({
    required String holderName,
    required String unitId,
  }) async {
    final map = await _putJson('/connect/primary-gym', {
      'holderName': holderName.trim(),
      'unitId': unitId,
    });
    if (map == null) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'API indisponível.');
    }
    if (map['ok'] != true) {
      return ConnectMemberApiResult(ok: false, errorMessage: _messageFromBody(map));
    }
    final profile = map['profile'];
    if (profile is! Map<String, dynamic>) {
      return const ConnectMemberApiResult(ok: false, errorMessage: 'Resposta inválida da API.');
    }
    return ConnectMemberApiResult(
      ok: true,
      profile: ConnectMemberProfile.fromJson(profile),
    );
  }

  Future<bool> issueDailyPassCode({
    required String code,
    required String unitId,
    required String holderName,
    required DateTime validUntil,
    String? offerId,
    String? occurrenceDate,
    String? companyName,
  }) async {
    final uri = _uri('/check-ins/issue');
    if (uri == null) return false;
    final client = HttpClient();
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(
        jsonEncode({
          'code': code,
          'unitId': unitId,
          'holderName': holderName,
          'validUntil': validUntil.toIso8601String(),
          'type': 'daily_pass',
          if (offerId != null) 'offerId': offerId,
          if (occurrenceDate != null) 'occurrenceDate': occurrenceDate,
          if (companyName != null && companyName.trim().isNotEmpty)
            'companyName': companyName.trim(),
        }),
      );
      final res = await req.close();
      return res.statusCode == HttpStatus.ok;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }
}

class GeoCheckInApiResult {
  const GeoCheckInApiResult({required this.ok, required this.message});

  final bool ok;
  final String message;
}

class ModalityAvailabilityFetchResult {
  const ModalityAvailabilityFetchResult({
    required this.ok,
    this.slots = const [],
    this.errorMessage,
  });

  final bool ok;
  final List<ModalityAvailabilitySlot> slots;
  final String? errorMessage;
}

class ReservationCreateResult {
  const ReservationCreateResult({
    required this.ok,
    this.reservation,
    this.errorMessage,
  });

  final bool ok;
  final ModalityReservation? reservation;
  final String? errorMessage;
}

class EnrollmentValidationResult {
  const EnrollmentValidationResult({
    required this.ok,
    this.companyName,
    this.code,
    this.hint,
    this.collaboratorName,
    this.collaboratorEmail,
    this.errorMessage,
  });

  final bool ok;
  final String? companyName;
  final String? code;
  final String? hint;
  final String? collaboratorName;
  final String? collaboratorEmail;
  final String? errorMessage;
}

class ConnectBillingStatementRow {
  const ConnectBillingStatementRow({
    required this.id,
    required this.occurredAt,
    required this.description,
    required this.amount,
    required this.status,
    this.cardLastFour,
  });

  final String id;
  final String occurredAt;
  final String description;
  final double amount;
  final String status;
  final String? cardLastFour;

  factory ConnectBillingStatementRow.fromJson(Map<String, dynamic> json) {
    return ConnectBillingStatementRow(
      id: json['id'] as String? ?? '',
      occurredAt: json['occurredAt'] as String? ?? '',
      description: json['description'] as String? ?? 'Mensalidade',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      status: (json['status'] as String? ?? 'pending').toLowerCase(),
      cardLastFour: json['cardLastFour'] as String?,
    );
  }

  static String normalizedStatus(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return 'paid';
      case 'failed':
        return 'failed';
      default:
        return 'pending';
    }
  }
}

class ConnectMemberProfile {
  const ConnectMemberProfile({
    required this.holderName,
    required this.connectPlanId,
    required this.active,
    required this.since,
    this.primaryUnitId,
    this.primaryUnitName,
    this.primaryChosenAt,
    this.primaryFirstCheckInAt,
    this.primaryCheckInsSinceFirst = 0,
    this.canChangePrimary = true,
    this.remainingCheckInsBeforeChange = 0,
    this.minCheckInsToChange = 12,
    this.asaasSubscriptionId,
    this.cardLastFour,
    this.savedPaymentMethods = const [],
    this.unitSubscription,
    this.confirmedCheckInToday = false,
    this.pendingCheckInToday = false,
  });

  final String holderName;
  final String connectPlanId;
  final bool active;
  final String since;
  final String? primaryUnitId;
  final String? primaryUnitName;
  final String? primaryChosenAt;
  final String? primaryFirstCheckInAt;
  final int primaryCheckInsSinceFirst;
  final bool canChangePrimary;
  final int remainingCheckInsBeforeChange;
  final int minCheckInsToChange;
  final String? asaasSubscriptionId;
  final String? cardLastFour;
  final List<ConnectSavedPaymentMethodProfile> savedPaymentMethods;
  final ConnectUnitGymSubscription? unitSubscription;
  final bool confirmedCheckInToday;
  final bool pendingCheckInToday;

  factory ConnectMemberProfile.fromJson(Map<String, dynamic> json) {
    ConnectUnitGymSubscription? unitSub;
    final raw = json['unitSubscription'];
    if (raw is Map<String, dynamic>) {
      unitSub = ConnectUnitGymSubscription.fromJson(raw);
    }
    final methodsRaw = json['savedPaymentMethods'];
    final methods = <ConnectSavedPaymentMethodProfile>[];
    if (methodsRaw is List) {
      for (final item in methodsRaw) {
        if (item is Map<String, dynamic>) {
          methods.add(ConnectSavedPaymentMethodProfile.fromJson(item));
        }
      }
    }
    return ConnectMemberProfile(
      holderName: json['holderName'] as String? ?? '',
      connectPlanId: json['connectPlanId'] as String? ?? 'connect-start',
      active: json['active'] as bool? ?? false,
      since: json['since'] as String? ?? '',
      primaryUnitId: json['primaryUnitId'] as String?,
      primaryUnitName: json['primaryUnitName'] as String?,
      primaryChosenAt: json['primaryChosenAt'] as String?,
      primaryFirstCheckInAt: json['primaryFirstCheckInAt'] as String?,
      primaryCheckInsSinceFirst: (json['primaryCheckInsSinceFirst'] as num?)?.toInt() ?? 0,
      canChangePrimary: json['canChangePrimary'] as bool? ?? true,
      remainingCheckInsBeforeChange: (json['remainingCheckInsBeforeChange'] as num?)?.toInt() ?? 0,
      minCheckInsToChange: (json['minCheckInsToChange'] as num?)?.toInt() ?? 12,
      asaasSubscriptionId: json['asaasSubscriptionId'] as String?,
      cardLastFour: json['cardLastFour'] as String?,
      savedPaymentMethods: methods,
      unitSubscription: unitSub,
      confirmedCheckInToday: json['confirmedCheckInToday'] as bool? ?? false,
      pendingCheckInToday: json['pendingCheckInToday'] as bool? ?? false,
    );
  }
}

class ConnectSavedPaymentMethodProfile {
  const ConnectSavedPaymentMethodProfile({
    required this.id,
    required this.brand,
    required this.lastFour,
    required this.holderName,
    required this.expiryMonth,
    required this.expiryYear,
    required this.isDefault,
    required this.addedAt,
    this.usedForSubscription = false,
    this.hasAsaasToken = false,
  });

  final String id;
  final String brand;
  final String lastFour;
  final String holderName;
  final String expiryMonth;
  final String expiryYear;
  final bool isDefault;
  final String addedAt;
  final bool usedForSubscription;
  final bool hasAsaasToken;

  factory ConnectSavedPaymentMethodProfile.fromJson(Map<String, dynamic> json) {
    final token = json['asaasToken'] as String?;
    return ConnectSavedPaymentMethodProfile(
      id: json['id'] as String? ?? '',
      brand: json['brand'] as String? ?? 'Cartão',
      lastFour: json['lastFour'] as String? ?? '',
      holderName: json['holderName'] as String? ?? '',
      expiryMonth: json['expiryMonth'] as String? ?? '',
      expiryYear: json['expiryYear'] as String? ?? '',
      isDefault: json['isDefault'] as bool? ?? false,
      addedAt: json['addedAt'] as String? ?? '',
      usedForSubscription: json['usedForSubscription'] as bool? ?? false,
      hasAsaasToken: json['hasAsaasToken'] as bool? ?? (token != null && token.trim().isNotEmpty),
    );
  }
}

class ConnectUnitGymSubscription {
  const ConnectUnitGymSubscription({
    required this.unitId,
    required this.unitName,
    required this.planId,
    required this.connectPlanId,
    required this.planName,
    required this.pricePerMonth,
    required this.since,
  });

  final String unitId;
  final String unitName;
  final String planId;
  final String connectPlanId;
  final String planName;
  final double pricePerMonth;
  final String since;

  factory ConnectUnitGymSubscription.fromJson(Map<String, dynamic> json) {
    return ConnectUnitGymSubscription(
      unitId: json['unitId'] as String? ?? '',
      unitName: json['unitName'] as String? ?? '',
      planId: json['planId'] as String? ?? '',
      connectPlanId: json['connectPlanId'] as String? ?? '',
      planName: json['planName'] as String? ?? '',
      pricePerMonth: (json['pricePerMonth'] as num?)?.toDouble() ?? 0,
      since: json['since'] as String? ?? '',
    );
  }
}

class ConnectPlanChangeApiResult {
  const ConnectPlanChangeApiResult({
    required this.ok,
    this.profile,
    this.errorMessage,
    this.kind,
    this.upgradeChargeNow,
    this.downgradeReceivable,
    this.paymentOutcome,
    this.upgradePaymentId,
    this.upgradePaymentStatus,
  });

  final bool ok;
  final ConnectMemberProfile? profile;
  final String? errorMessage;
  final String? kind;
  final double? upgradeChargeNow;
  final double? downgradeReceivable;
  final String? paymentOutcome;
  final String? upgradePaymentId;
  final String? upgradePaymentStatus;
}

class ConnectMemberApiResult {
  const ConnectMemberApiResult({
    required this.ok,
    this.profile,
    this.errorMessage,
    this.cardLastFour,
    this.asaasSubscriptionId,
    this.firstPaymentStatus,
    this.firstPaymentId,
  });

  final bool ok;
  final ConnectMemberProfile? profile;
  final String? errorMessage;
  final String? cardLastFour;
  final String? asaasSubscriptionId;
  final String? firstPaymentStatus;
  final String? firstPaymentId;
}

class ActiveDailyPassCode {
  const ActiveDailyPassCode({
    required this.code,
    required this.unitId,
    required this.holderName,
    required this.validUntil,
    this.pricePaid,
    this.allowedModalities = const [],
    this.validWindowStart,
    this.validWindowEnd,
    this.occurrenceDate,
  });

  final String code;
  final String unitId;
  final String holderName;
  final String validUntil;
  final double? pricePaid;
  final List<String> allowedModalities;
  final String? validWindowStart;
  final String? validWindowEnd;
  final String? occurrenceDate;

  factory ActiveDailyPassCode.fromJson(Map<String, dynamic> json) {
    return ActiveDailyPassCode(
      code: json['code'] as String? ?? '',
      unitId: json['unitId'] as String? ?? '',
      holderName: json['holderName'] as String? ?? '',
      validUntil: json['validUntil'] as String? ?? '',
      pricePaid: (json['pricePaid'] as num?)?.toDouble(),
      allowedModalities:
          (json['allowedModalities'] as List<dynamic>?)?.cast<String>() ?? const [],
      validWindowStart: json['validWindowStart'] as String?,
      validWindowEnd: json['validWindowEnd'] as String?,
      occurrenceDate: json['occurrenceDate'] as String?,
    );
  }
}

class GymPortalUnitPublic {
  GymPortalUnitPublic({
    required this.networkId,
    required this.networkName,
    required this.id,
    required this.unitName,
    required this.dailyPassPrice,
    required this.dailyPassActive,
    required this.modalities,
    required this.dailyPassModalities,
    required this.hasHeroPhoto,
    required this.galleryCount,
    required this.scheduledModalities,
  });

  final String networkId;
  final String networkName;
  final String id;
  final String unitName;
  final double dailyPassPrice;
  final bool dailyPassActive;
  final List<String> modalities;
  final List<String> dailyPassModalities;
  final bool hasHeroPhoto;
  final int galleryCount;
  final List<String> scheduledModalities;

  factory GymPortalUnitPublic.fromJson({
    required String networkId,
    required String networkName,
    required Map<String, dynamic> unit,
    List<String> scheduledModalities = const [],
  }) {
    return GymPortalUnitPublic(
      networkId: networkId,
      networkName: networkName,
      id: unit['id'] as String,
      unitName: unit['unitName'] as String,
      dailyPassPrice: (unit['dailyPassPrice'] as num).toDouble(),
      dailyPassActive: unit['dailyPassActive'] as bool? ?? true,
      modalities: (unit['modalities'] as List<dynamic>).cast<String>(),
      dailyPassModalities:
          (unit['dailyPassModalities'] as List<dynamic>?)?.cast<String>() ?? const [],
      hasHeroPhoto: unit['hasHeroPhoto'] as bool? ?? false,
      galleryCount: unit['galleryCount'] as int? ?? 0,
      scheduledModalities: scheduledModalities,
    );
  }
}
