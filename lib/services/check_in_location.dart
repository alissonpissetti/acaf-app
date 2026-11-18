import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../data/connect_domain.dart';
import '../utils/geo_distance.dart';

class CheckInLocationService {
  /// Raio configurado no admin; **só** para validar check-in (0 = homologação, sem validação).
  static double get checkInValidationRadiusKm => ConnectDomain.checkInValidationRadiusKm;

  static const Duration _homologationGpsTimeLimit = Duration(seconds: 8);

  /// GPS para check-in; em homologação (raio 0) não bloqueia em fix de alta precisão.
  Future<Position> resolvePositionForCheckIn({
    double? gymLatitude,
    double? gymLongitude,
  }) {
    if (checkInValidationRadiusKm == 0) {
      return _resolvePositionHomologation(
        gymLatitude: gymLatitude,
        gymLongitude: gymLongitude,
      );
    }
    return resolvePosition(
      gymLatitude: gymLatitude,
      gymLongitude: gymLongitude,
      homologationFallback: false,
    );
  }

  /// Homologação: GPS opcional; prioriza última posição conhecida ou coordenadas da unidade.
  Future<Position> _resolvePositionHomologation({
    double? gymLatitude,
    double? gymLongitude,
  }) async {
    final lastKnown = await Geolocator.getLastKnownPosition();
    if (lastKnown != null) return lastKnown;

    final fromGps = await _tryGpsWithTimeLimit(_homologationGpsTimeLimit);
    if (fromGps != null) return fromGps;

    if (gymLatitude != null && gymLongitude != null) {
      return _unitFallbackPosition(gymLatitude, gymLongitude);
    }

    throw const CheckInLocationException(
      'Não foi possível obter coordenadas para o check-in. Tente novamente.',
    );
  }

  Future<Position?> _tryGpsWithTimeLimit(Duration timeLimit) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: timeLimit,
        ),
      );
    } on TimeoutException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// GPS real; [homologationFallback] só no fluxo de check-in quando o admin desativou validação por distância.
  Future<Position> resolvePosition({
    double? gymLatitude,
    double? gymLongitude,
    bool homologationFallback = false,
  }) async {
    try {
      return await _resolveGps();
    } catch (e) {
      if (homologationFallback && checkInValidationRadiusKm == 0) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) return lastKnown;
        if (gymLatitude != null && gymLongitude != null) {
          return _unitFallbackPosition(gymLatitude, gymLongitude);
        }
      }
      if (e is CheckInLocationException) rethrow;
      throw CheckInLocationException(
        e is Exception ? e.toString().replaceFirst('Exception: ', '') : 'Não foi possível obter localização.',
      );
    }
  }

  Future<Position> _resolveGps() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const CheckInLocationException('Ative o GPS do celular para fazer check-in.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const CheckInLocationException('Permissão de localização necessária para check-in.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const CheckInLocationException(
        'Permissão de localização bloqueada. Libere nas configurações do celular.',
      );
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  static Position _unitFallbackPosition(double latitude, double longitude) {
    return Position(
      latitude: latitude,
      longitude: longitude,
      timestamp: DateTime.now(),
      accuracy: 9999,
      altitude: 0,
      heading: 0,
      speed: 0,
      speedAccuracy: 0,
      altitudeAccuracy: 0,
      headingAccuracy: 0,
    );
  }

  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    return GeoDistance.kmBetween(lat1, lon1, lat2, lon2);
  }
}

class CheckInLocationException implements Exception {
  const CheckInLocationException(this.message);
  final String message;

  @override
  String toString() => message;
}