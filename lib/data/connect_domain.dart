import '../data/connect_plans.dart';
import '../models/connect_product_plan.dart';
import '../services/connect_api.dart';
import 'modality_catalog.dart';

/// Domínio Movly (planos e catálogo de modalidades) via API.
class ConnectDomain {
  ConnectDomain._({
    required this.schemaVersion,
    required this.dailyFeePercent,
    required this.checkInMaxRadiusKm,
    required this.gymSwitchMinCheckinsAtUnit,
    required this.connectPlans,
    required this.modalityCatalog,
  });

  static const double defaultCheckInMaxRadiusKm = 1;
  static const int defaultGymSwitchMinCheckinsAtUnit = 12;

  final int schemaVersion;
  final double dailyFeePercent;
  final double checkInMaxRadiusKm;
  final int gymSwitchMinCheckinsAtUnit;
  final List<ConnectDomainPlan> connectPlans;
  final List<String> modalityCatalog;

  static ConnectDomain? _cache;

  /// Raio configurado na API (fallback 1 km se o domínio ainda não carregou).
  static double get checkInMaxRadiusKmOrDefault => _cache?.checkInMaxRadiusKm ?? defaultCheckInMaxRadiusKm;

  /// Mesmo valor — nome explícito: só validação de check-in, não exibição de distância na UI.
  static double get checkInValidationRadiusKm => checkInMaxRadiusKmOrDefault;

  /// Valor 0 = validação por distância desativada no app.
  static bool get checkInDistanceEnforced => checkInMaxRadiusKmOrDefault > 0;

  static int get gymSwitchMinCheckinsAtUnitOrDefault =>
      _cache?.gymSwitchMinCheckinsAtUnit ?? defaultGymSwitchMinCheckinsAtUnit;

  static String get checkInConfirmHint {
    if (!checkInDistanceEnforced) {
      return 'Toque em confirmar para fazer check-in na academia principal.';
    }
    final km = checkInMaxRadiusKmOrDefault;
    final kmLabel = km.toStringAsFixed(1).replaceAll('.', ',');
    return 'Toque em confirmar quando estiver na academia (dentro de $kmLabel km).';
  }

  static String get checkInFooterHint {
    if (!checkInDistanceEnforced) {
      return 'Check-in na academia principal.';
    }
    final km = checkInMaxRadiusKmOrDefault;
    final kmLabel = km.toStringAsFixed(1).replaceAll('.', ',');
    return 'Check-in na academia principal, dentro de $kmLabel km, com GPS ativo.';
  }

  static Future<ConnectDomain> load({ConnectApi? api, bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) return _cache!;
    final client = api ?? ConnectApi();
    final map = await client.fetchDomain();
    if (map == null) {
      throw StateError('Domínio Movly indisponível (fetchDomain sem dados).');
    }

    final checkInGeo = map['checkInGeo'] as Map<String, dynamic>?;
    final checkInMaxRadiusKm = (map['checkInMaxRadiusKm'] as num?)?.toDouble() ??
        (checkInGeo?['maxRadiusKm'] as num?)?.toDouble() ??
        defaultCheckInMaxRadiusKm;

    final rawMinCheckins = (map['gymSwitchMinCheckinsAtUnit'] as num?)?.toInt() ??
        defaultGymSwitchMinCheckinsAtUnit;
    final gymSwitchMinCheckinsAtUnit = rawMinCheckins < 0 ? 0 : rawMinCheckins;

    final domain = ConnectDomain._(
      schemaVersion: map['schemaVersion'] as int? ?? 1,
      dailyFeePercent: (map['connectFeePercent'] as num?)?.toDouble() ??
          (map['dailyFeePercent'] as num?)?.toDouble() ??
          20,
      checkInMaxRadiusKm: checkInMaxRadiusKm < 0 ? 0 : checkInMaxRadiusKm,
      gymSwitchMinCheckinsAtUnit: gymSwitchMinCheckinsAtUnit,
      connectPlans: (map['connectPlans'] as List<dynamic>)
          .map((e) => ConnectDomainPlan.fromJson(e as Map<String, dynamic>))
          .toList(),
      modalityCatalog: (map['modalityCatalog'] as List<dynamic>?)?.cast<String>() ?? const [],
    );

    _cache = domain;
    _syncConnectProductPlans(domain);
    setModalityCatalogOptions(domain.modalityCatalog);
    return domain;
  }

  static void _syncConnectProductPlans(ConnectDomain domain) {
    final highlightId = domain.connectPlans.length > 2 ? domain.connectPlans[2].id : null;
    setConnectProductPlans(
      domain.connectPlans
          .map(
            (plan) => ConnectProductPlan(
              id: plan.id,
              name: plan.name,
              pricePerMonth: plan.pricePerMonth,
              description: plan.description,
              tierIndex: plan.tierIndex,
              highlight: plan.id == highlightId,
              benefits: [
                'Rede completa de associados',
                '1 check-in por dia na sua academia escolhida',
                if (plan.tierIndex >= 2) 'Suporte prioritário',
              ],
            ),
          )
          .toList(),
    );
  }

  ConnectDomainPlan? planById(String id) {
    for (final p in connectPlans) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class ConnectDomainPlan {
  const ConnectDomainPlan({
    required this.id,
    required this.name,
    required this.pricePerMonth,
    required this.tierIndex,
    required this.description,
  });

  final String id;
  final String name;
  final double pricePerMonth;
  final int tierIndex;
  final String description;

  factory ConnectDomainPlan.fromJson(Map<String, dynamic> json) {
    return ConnectDomainPlan(
      id: json['id'] as String,
      name: json['name'] as String,
      pricePerMonth: (json['pricePerMonth'] as num).toDouble(),
      tierIndex: json['tierIndex'] as int? ?? 0,
      description: json['description'] as String? ?? '',
    );
  }
}
