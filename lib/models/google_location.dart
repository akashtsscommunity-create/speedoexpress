import 'package:latlong2/latlong.dart';

class GoogleLocation {
  final String placeId;
  final String areaDetails;
  final LatLng? position;

  // NEW
  final double? routeDistanceKm;
  final double? routeDurationMin;

  GoogleLocation({
    required this.placeId,
    required this.areaDetails,
    this.position,
    this.routeDistanceKm,
    this.routeDurationMin,
  });

  GoogleLocation copyWith({
    String? placeId,
    String? areaDetails,
    LatLng? position,
    double? routeDistanceKm,
    double? routeDurationMin,
  }) {
    return GoogleLocation(
      placeId: placeId ?? this.placeId,
      areaDetails: areaDetails ?? this.areaDetails,
      position: position ?? this.position,
      routeDistanceKm: routeDistanceKm ?? this.routeDistanceKm,
      routeDurationMin: routeDurationMin ?? this.routeDurationMin,
    );
  }
}