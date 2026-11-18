import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../data/city_map_centers.dart';
import '../data/search_areas.dart';
import '../state/catalog_state.dart';

/// Localização do usuário para ordenar unidades por distância.
class LocationState extends ChangeNotifier {
  LocationState(this._catalog);

  final CatalogState _catalog;

  static const Duration _positionTimeout = Duration(seconds: 8);

  bool _loading = false;
  String _currentLocationLabel = '';
  bool _usingCurrentLocation = true;
  SearchArea? _manualArea;
  double? _lastLatitude;
  double? _lastLongitude;

  bool get loading => _loading;

  bool get usingCurrentLocation => _usingCurrentLocation;

  SearchArea? get manualArea => _manualArea;

  List<SearchArea> get availableAreas {
    final cities = _catalog.repository.cities;
    if (cities.isEmpty) {
      return searchAreasFromCities(['Curitiba']);
    }
    return searchAreasFromCities(cities);
  }

  String get currentLocationLabel {
    if (_loading) return 'Atualizando...';
    return _currentLocationLabel.isEmpty ? 'Curitiba, PR' : _currentLocationLabel;
  }

  String get areaLabel {
    if (_loading && _usingCurrentLocation) return 'Obtendo localização...';
    if (_usingCurrentLocation) return currentLocationLabel;
    return _manualArea?.label ?? currentLocationLabel;
  }

  String get cityFilter {
    if (_usingCurrentLocation) {
      return _inferCityFromGpsLabel(_currentLocationLabel);
    }
    return _manualArea?.cityMatch ?? 'Curitiba';
  }

  /// Sem filtro de cidade quando a lista usa GPS (ordena por distância).
  String? get listCityFilter {
    if (_usingCurrentLocation) return null;
    return _manualArea?.cityMatch ?? 'Curitiba';
  }

  /// Coordenadas do último fix de GPS (quando disponível).
  double? get lastLatitude => _lastLatitude;

  double? get lastLongitude => _lastLongitude;

  /// True quando o mapa pode mostrar o pin do usuário com GPS ativo.
  bool get hasUserMapPosition =>
      _usingCurrentLocation && _lastLatitude != null && _lastLongitude != null;

  /// Centro do mapa: GPS atual ou cidade selecionada / fallback.
  (double lat, double lng) get mapCenter {
    if (hasUserMapPosition) {
      return (_lastLatitude!, _lastLongitude!);
    }
    if (_manualArea != null) {
      return CityMapCenters.forCity(_manualArea!.cityMatch);
    }
    return CityMapCenters.forCity(
      _usingCurrentLocation ? 'Curitiba' : cityFilter,
    );
  }

  Future<void> resolveNearbyArea() async {
    final shouldAnnounceLoading = !_loading;
    _loading = true;
    if (shouldAnnounceLoading) {
      notifyListeners();
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _applyLocationFallback('Curitiba, PR');
        _loading = false;
        notifyListeners();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _applyLocationFallback('Curitiba, PR');
        _loading = false;
        notifyListeners();
        return;
      }

      final position = await _resolvePositionWithTimeout();
      if (position != null) {
        _lastLatitude = position.latitude;
        _lastLongitude = position.longitude;
        _applyDistances(position.latitude, position.longitude);
        _currentLocationLabel = 'Perto de você';
      } else {
        _applyLocationFallback('Curitiba, PR');
      }
    } catch (e) {
      debugPrint('App: falha ao obter localização: $e');
      _applyLocationFallback('Curitiba, PR');
    }

    _loading = false;
    notifyListeners();
  }

  void _applyLocationFallback(String label) {
    _currentLocationLabel = label;
    final (lat, lng) = CityMapCenters.forCity('Curitiba');
    _lastLatitude = lat;
    _lastLongitude = lng;
    if (_catalog.repository.isLoaded) {
      _applyDistances(lat, lng);
    }
  }

  void _applyDistances(double latitude, double longitude) {
    _catalog.repository.applyDistancesFrom(latitude, longitude);
    _catalog.notifyDistancesRecalculated();
  }

  Future<Position?> _resolvePositionWithTimeout() async {
    final lastKnown = await Geolocator.getLastKnownPosition();
    if (lastKnown != null) {
      final age = DateTime.now().difference(lastKnown.timestamp);
      if (age <= const Duration(minutes: 30)) {
        return lastKnown;
      }
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _positionTimeout,
        ),
      );
    } on TimeoutException {
      debugPrint('App: timeout ao obter localização (${_positionTimeout.inSeconds}s).');
      return lastKnown;
    }
  }

  Future<void> useCurrentLocation() async {
    _usingCurrentLocation = true;
    _manualArea = null;
    await resolveNearbyArea();
  }

  void selectArea(SearchArea area) {
    _usingCurrentLocation = false;
    _manualArea = area;
    _loading = false;
    notifyListeners();
  }

  /// Recalcula distâncias após o catálogo ser recarregado (coordenadas novas na API).
  void refreshDistancesFromCache() {
    if (_lastLatitude == null || _lastLongitude == null) return;
    _applyDistances(_lastLatitude!, _lastLongitude!);
    notifyListeners();
  }

  static String _inferCityFromGpsLabel(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('são paulo') || lower.contains('sao paulo')) return 'São Paulo';
    if (lower.contains('florianópolis') || lower.contains('florianopolis')) return 'Florianópolis';
    if (lower.contains('joinville')) return 'Joinville';
    return 'Curitiba';
  }
}
