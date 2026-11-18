import 'package:geolocator/geolocator.dart';

/// Distância em linha reta (km) entre duas coordenadas — uso na UI e no check-in.
abstract final class GeoDistance {
  static double kmBetween(double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2) / 1000;
  }
}