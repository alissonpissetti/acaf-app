import 'package:flutter/material.dart';

import '../data/unit_subscription_plans.dart';
import '../utils/unit_address.dart';
import 'daily_pass_offer.dart';
import 'network_social_contacts.dart';

class GymFacility {
  const GymFacility({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.pricePerMonth,
    required this.description,
    required this.benefits,
    this.connectPlanId,
    this.includedModalities = const [],
  });

  final String id;
  final String name;
  final double pricePerMonth;
  final String description;
  final List<String> benefits;

  /// Mesmo tier do plano app (`connect-start`, `connect-plus`, …).
  final String? connectPlanId;

  /// Modalidades liberadas neste plano (configuração da unidade no painel da academia).
  final List<String> includedModalities;

  String get modalitiesLabel {
    if (includedModalities.isEmpty) {
      return 'Modalidades definidas pela unidade';
    }
    if (includedModalities.length == 1) {
      return includedModalities.first;
    }
    return includedModalities.join(', ');
  }
}

class Gym {
  const Gym({
    required this.id,
    required this.networkId,
    required this.name,
    required this.neighborhood,
    required this.city,
    this.state,
    this.zip,
    this.streetAddress,
    this.streetNumber,
    this.addressComplement,
    required this.rating,
    required this.distanceKm,
    required this.modalities,
    required this.facilities,
    required this.openHours,
    required this.dailyPassPrice,
    required this.plans,
    required this.heroTint,
    required this.heroIcon,
    this.dailyPassModalities = const [],
    this.dailyPassActive = true,
    this.planSpecs = const [],
    this.scheduledModalities = const [],
    this.weeklySchedule,
    this.heroImageAsset,
    this.heroImageUrl,
    this.brandLogoAsset,
    this.brandLogoUrl,
    this.brandLogoWidthFactor = 1,
    this.galleryImageAssets = const [],
    this.galleryImageUrls = const [],
    this.latitude,
    this.longitude,
    this.description,
    this.networkSocial,
  });

  final String id;
  final String networkId;
  final String name;
  final String neighborhood;
  final String city;
  final String? state;
  final String? zip;
  final String? streetAddress;
  final String? streetNumber;
  final String? addressComplement;
  final double rating;
  final double distanceKm;
  /// Modalidades oferecidas na unidade (musculação, yoga, cross, etc.).
  final List<String> modalities;
  /// Estrutura e vantagens do local.
  final List<GymFacility> facilities;
  final String openHours;
  final double dailyPassPrice;
  /// Modalidades liberadas na diária (painel academia). Vazio = todas [modalities].
  final List<String> dailyPassModalities;
  final bool dailyPassActive;
  final List<UnitPlanSpec> planSpecs;
  final List<String> scheduledModalities;
  /// Horários por dia (`mon`…`sun`) vindos da API.
  final Map<String, dynamic>? weeklySchedule;
  final List<SubscriptionPlan> plans;
  final Color heroTint;
  final IconData heroIcon;
  /// Foto local (legado).
  final String? heroImageAsset;
  /// Foto da API.
  final String? heroImageUrl;
  /// Marca local (legado).
  final String? brandLogoAsset;
  /// Logo da rede na API.
  final String? brandLogoUrl;
  final double brandLogoWidthFactor;
  final List<String> galleryImageAssets;
  final List<String> galleryImageUrls;
  final double? latitude;
  final double? longitude;
  /// Texto cadastrado no portal parceiro (`GymUnit.description`).
  final String? description;
  final NetworkSocialContacts? networkSocial;

  bool get hasRating => rating > 0;

  String? get trimmedDescription {
    final text = description?.trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }

  /// URLs e assets para carrossel (prioriza API).
  List<String> get photoSources {
    if (galleryImageUrls.isNotEmpty) return galleryImageUrls;
    if (galleryImageAssets.isNotEmpty) return galleryImageAssets;
    if (heroImageUrl != null && heroImageUrl!.isNotEmpty) return [heroImageUrl!];
    if (heroImageAsset != null) return [heroImageAsset!];
    return const [];
  }

  List<String> get photoAssets => photoSources;

  String get locationLabel => '$neighborhood · $city';

  String get cityWithState {
    final parsed = UnitAddressFormat.parseCityState(city, state);
    return parsed.state.isNotEmpty ? '${parsed.city}/${parsed.state}' : parsed.city;
  }

  List<String> get addressLines => UnitAddressFormat.lines(
        address: streetAddress,
        number: streetNumber,
        complement: addressComplement,
        neighborhood: neighborhood,
        city: city,
        state: state,
        zip: zip,
      );

  bool get hasStructuredAddress => addressLines.isNotEmpty;

  String get mapsSearchQuery => UnitAddressFormat.singleLine(
        address: streetAddress,
        number: streetNumber,
        complement: addressComplement,
        neighborhood: neighborhood,
        city: city,
        state: state,
        zip: zip,
      );

  /// Modalidades que o visitante vê na compra de diária.
  List<String> get dailyPassIncludedModalities {
    if (dailyPassModalities.isEmpty) return modalities;
    return dailyPassModalities
        .where((m) => modalities.any((u) => u.toLowerCase() == m.toLowerCase()))
        .toList();
  }

  /// Modalidades da unidade que **não** entram na diária (para transparência na compra).
  List<String> get dailyPassExcludedModalities {
    final included = dailyPassIncludedModalities.map((m) => m.toLowerCase()).toSet();
    return modalities.where((m) => !included.contains(m.toLowerCase())).toList();
  }

  String get dailyPassModalitiesSummary {
    final list = dailyPassIncludedModalities;
    if (list.isEmpty) return 'Consulte a recepção';
    return list.join(', ');
  }

  /// Diária ativa no catálogo com preço publicado (> 0).
  bool get offersPurchasableDailyPass => dailyPassActive && dailyPassPrice > 0;

  /// Rótulo da unidade no card (bairro ou nome curto).
  String get unitLabel => name.contains('·') ? name.split('·').last.trim() : neighborhood;

  Gym copyWith({
    List<SubscriptionPlan>? plans,
    List<String>? dailyPassModalities,
    double? distanceKm,
    String? description,
    String? state,
    String? zip,
    String? streetAddress,
    String? streetNumber,
    String? addressComplement,
  }) {
    return Gym(
      id: id,
      networkId: networkId,
      name: name,
      neighborhood: neighborhood,
      city: city,
      state: state ?? this.state,
      zip: zip ?? this.zip,
      streetAddress: streetAddress ?? this.streetAddress,
      streetNumber: streetNumber ?? this.streetNumber,
      addressComplement: addressComplement ?? this.addressComplement,
      rating: rating,
      distanceKm: distanceKm ?? this.distanceKm,
      modalities: modalities,
      facilities: facilities,
      openHours: openHours,
      dailyPassPrice: dailyPassPrice,
      dailyPassModalities: dailyPassModalities ?? this.dailyPassModalities,
      dailyPassActive: dailyPassActive,
      planSpecs: planSpecs,
      scheduledModalities: scheduledModalities,
      weeklySchedule: weeklySchedule,
      plans: plans ?? this.plans,
      heroTint: heroTint,
      heroIcon: heroIcon,
      heroImageAsset: heroImageAsset,
      heroImageUrl: heroImageUrl,
      brandLogoAsset: brandLogoAsset,
      brandLogoUrl: brandLogoUrl,
      brandLogoWidthFactor: brandLogoWidthFactor,
      galleryImageAssets: galleryImageAssets,
      galleryImageUrls: galleryImageUrls,
      latitude: latitude,
      longitude: longitude,
      description: description ?? this.description,
      networkSocial: this.networkSocial,
    );
  }
}

enum PurchaseType { subscription, dailyPass }

class WalletItem {
  WalletItem({
    required this.id,
    required this.gym,
    required this.type,
    required this.title,
    required this.purchasedAt,
    this.planName,
    this.validUntil,
    this.checkInCode,
    this.pricePaid,
    this.offerId,
    this.validWindowStart,
    this.validWindowEnd,
    this.allowedModalities = const [],
  });

  final String id;
  final Gym gym;
  final PurchaseType type;
  final String title;
  final DateTime purchasedAt;
  final String? planName;
  final DateTime? validUntil;
  final String? checkInCode;
  final double? pricePaid;
  final String? offerId;
  final String? validWindowStart;
  final String? validWindowEnd;
  final List<String> allowedModalities;

  bool get isActiveDailyPass {
    if (type != PurchaseType.dailyPass) return false;
    final until = validUntil;
    if (until == null) return true;
    return !DateTime.now().isAfter(until);
  }

  bool get hasTimeWindow => validWindowStart != null && validWindowEnd != null;

  String get validitySummary {
    if (hasTimeWindow) {
      return 'Válida hoje ${formatDailyPassTime(validWindowStart!)}–${formatDailyPassTime(validWindowEnd!)}';
    }
    if (validUntil != null) {
      final h = validUntil!.hour.toString().padLeft(2, '0');
      final m = validUntil!.minute.toString().padLeft(2, '0');
      return 'Válida até ${validUntil!.day}/${validUntil!.month} · $h:$m';
    }
    return 'Válida hoje nesta unidade';
  }

  String get modalitiesSummary {
    if (allowedModalities.isEmpty) return gym.dailyPassModalitiesSummary;
    return allowedModalities.join(', ');
  }
}
