import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

class OsrmRoute {
  final double distanceMeters;
  final double durationSeconds;
  final List<LatLng> polylinePoints;

  OsrmRoute({
    required this.distanceMeters,
    required this.durationSeconds,
    required this.polylinePoints,
  });
}

class LocationService {
  static final Dio _dio = Dio();

  static Future<List<Map<String, dynamic>>> getSuggestions(String input, {LatLng? biasPosition}) async {
    if (input.trim().isEmpty) return [];

    try {
      final Map<String, dynamic> queryParams = {
        'format': 'json',
        'q': input,
        'limit': 5,
        'addressdetails': 1,
      };

      if (biasPosition != null) {
        final double lat = biasPosition.latitude;
        final double lon = biasPosition.longitude;
        // Bias results to a viewbox (+/- 0.5 degrees bounding box, roughly 50km radius)
        queryParams['viewbox'] = '${lon - 0.5},${lat + 0.5},${lon + 0.5},${lat - 0.5}';
      }

      final response = await _dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: queryParams,
        options: Options(
          headers: {
            'User-Agent': 'SpeedoExpressApp/1.0',
          },
        ),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((item) {
          return {
            'description': item['display_name']?.toString() ?? '',
            'place_id': item['place_id']?.toString() ?? '',
            'lat': item['lat']?.toString() ?? '0.0',
            'lon': item['lon']?.toString() ?? '0.0',
          };
        }).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<OsrmRoute?> getRoute(LatLng start, LatLng end) async {
    try {
      final response = await _dio.get(
        'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}',
        queryParameters: {
          'overview': 'full',
          'geometries': 'geojson',
        },
      );
      if (response.statusCode == 200) {
        final data = response.data;
        if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          final geometry = route['geometry'];
          final coordinates = geometry['coordinates'] as List;
          final distanceMeters = (route['distance'] as num).toDouble();
          final durationSeconds = (route['duration'] as num).toDouble();

          final points = coordinates.map((c) {
            final lon = c[0] as double;
            final lat = c[1] as double;
            return LatLng(lat, lon);
          }).toList();

          return OsrmRoute(
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            polylinePoints: points,
          );
        }
      }
    } catch (e) {
      throw Exception("Failed to fetch route details: $e");
    }
    return null;
  }
}
