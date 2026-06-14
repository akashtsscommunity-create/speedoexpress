class Booking {
  final String id;
  final String customerId;
  final String? driverId;
  final String vehicleType;
  final String pickupAddress;
  final String dropoffAddress;
  final double pickupLatitude;
  final double pickupLongitude;
  final double dropoffLatitude;
  final double dropoffLongitude;
  final double distanceMeters;
  final int pricePaise; // Price in Paise (100 paise = 1 Rupee)
  final String status; // pending, accepted, in_transit, completed, cancelled
  final String createdAt;
  final String updatedAt;

  Booking({
    required this.id,
    required this.customerId,
    this.driverId,
    required this.vehicleType,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.dropoffLatitude,
    required this.dropoffLongitude,
    required this.distanceMeters,
    required this.pricePaise,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  double get priceRupees => pricePaise / 100.0;

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      driverId: json['driver_id'] as String?,
      vehicleType: json['vehicle_type'] as String,
      pickupAddress: json['pickup_address'] as String,
      dropoffAddress: json['dropoff_address'] as String,
      pickupLatitude: (json['pickup_latitude'] as num).toDouble(),
      pickupLongitude: (json['pickup_longitude'] as num).toDouble(),
      dropoffLatitude: (json['dropoff_latitude'] as num).toDouble(),
      dropoffLongitude: (json['dropoff_longitude'] as num).toDouble(),
      distanceMeters: (json['distance_meters'] as num).toDouble(),
      pricePaise: json['price_paise'] as int,
      status: json['status'] as String,
      createdAt: json['created_at'] as String? ?? '',
      updatedAt: json['updated_at'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customer_id': customerId,
      'driver_id': driverId,
      'vehicle_type': vehicleType,
      'pickup_address': pickupAddress,
      'dropoff_address': dropoffAddress,
      'pickup_latitude': pickupLatitude,
      'pickup_longitude': pickupLongitude,
      'dropoff_latitude': dropoffLatitude,
      'dropoff_longitude': dropoffLongitude,
      'distance_meters': distanceMeters,
      'price_paise': pricePaise,
      'status': status,
    };
  }
}
