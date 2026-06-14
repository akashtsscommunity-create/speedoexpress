class DriverTelemetry {
  final double latitude;
  final double longitude;
  final double heading;

  DriverTelemetry({
    required this.latitude,
    required this.longitude,
    required this.heading,
  });

  factory DriverTelemetry.fromJson(Map<String, dynamic> json) {
    return DriverTelemetry(
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      heading: (json['heading'] as num).toDouble(),
    );
  }
}
