import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/app_log.dart';
import '../models/driver_models.dart';
import '../models/chat_message.dart';
import '../models/booking.dart';
import '../models/user_model.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final supabaseRepositoryProvider = Provider<SupabaseRepository>((ref) {
  return SupabaseRepository(ref.watch(supabaseClientProvider));
});

final walletBalanceProvider = FutureProvider<int>((ref) async {
  return ref.read(supabaseRepositoryProvider).getWalletBalance();
});

final walletTransactionsProvider =
FutureProvider<List<WalletTransaction>>((ref) async {
  return ref.read(supabaseRepositoryProvider).getWalletHistory();
});

class SupabaseRepository {
  final SupabaseClient _supabase;

  SupabaseRepository(this._supabase);

  // --- Pricing Calculation ---
  Future<int> calculatePrice(double distanceMeters, String vehicleType) async {
    try {
      final response = await _supabase.rpc('compute_price', params: {
        'distance_meters': distanceMeters,
        'vehicle_type': vehicleType,
      });
      return response as int; // price in paise
    } catch (e) {
      rethrow;
    }
  }

  // --- KYC Submission ---
  Future<String> uploadFile(String path, String bucket) async {
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_${path.split('/').last}';
    final file = File(path);
    
    await _supabase.storage.from(bucket).upload(fileName, file);
    return _supabase.storage.from(bucket).getPublicUrl(fileName);
  }

  Future<void> submitKYC({
    required String license,
    required String aadhaar,
    required String licenseUrl,
    required String aadhaarUrl,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not authenticated");

    await _supabase.from('driver_details').upsert({
      'id': userId,
      'license_number': license,
      'aadhaar_number': aadhaar,
      'license_url': licenseUrl,
      'aadhaar_url': aadhaarUrl,
      'kyc_status': 'pending',
    });
  }

  // --- Chat Realtime ---
  Stream<List<ChatMessage>> getMessagesStream(String bookingId) {
    return _supabase
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('booking_id', bookingId)
        .order('created_at', ascending: true)
        .map((data) => data.map((json) => ChatMessage.fromJson(json)).toList());
  }

  Future<void> sendMessage(String bookingId, String text, {String type = 'text', String? attachmentUrl}) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception("User not authenticated");

    await _supabase.from('chat_messages').insert({
      'booking_id': bookingId,
      'sender_id': userId,
      'message': text,
      'type': type,
      'attachment_url': attachmentUrl,
    });
  }

  // --- Admin Lite Views ---
  Future<bool> checkAdminStatus() async {
    try {
      final response = await _supabase.rpc('is_admin');
      return response as bool;
    } catch (e) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchLiveDeliveries() async {
    try {
      final response = await _supabase.from('admin_live_deliveries').select();
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      rethrow;
    }
  }

  // --- Driver & Vehicle ---
  Future<DriverDetails?> getDriverDetails() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final response = await _supabase
        .from('driver_details')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    return DriverDetails.fromJson(response);
  }

  Future<List<VehicleType>> getVehicles() async {
    final response = await _supabase
        .from('vehicles')
        .select();

    return (response as List)
        .map((e) => VehicleType.fromJson(e))
        .toList();
  }

  // --- Bookings ---
  Stream<List<Booking>> getActiveBookingsStream() {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return Stream.value([]);

    return _supabase
        .from('bookings')
        .stream(primaryKey: ['id'])
        .eq('customer_id', userId)
        .map((data) => data
            .map((json) => Booking.fromJson(json))
            .where((booking) =>
                booking.status != 'completed' && booking.status != 'cancelled')
            .toList());
  }

  Future<Booking> createBooking({
    required String vehicleType,
    required String pickupAddress,
    required String dropoffAddress,
    required double pickupLatitude,
    required double pickupLongitude,
    required double dropoffLatitude,
    required double dropoffLongitude,
    required double distanceMeters,
    required int pricePaise,
  }) async {
    try {
      AppLog.d("BOOKING", "Creating booking");

      final userId = _supabase.auth.currentUser?.id;

      AppLog.d("BOOKING", "User ID: $userId");
      AppLog.d("BOOKING", "Vehicle: $vehicleType");
      AppLog.d("BOOKING", "Pickup: $pickupAddress");
      AppLog.d("BOOKING", "Drop: $dropoffAddress");
      AppLog.d("BOOKING", "Distance: $distanceMeters");
      AppLog.d("BOOKING", "Price: $pricePaise");

      final response = await _supabase
          .from('bookings')
          .insert({
        'customer_id': userId,
        'vehicle_type': vehicleType,
        'pickup_address': pickupAddress,
        'dropoff_address': dropoffAddress,
        'pickup_latitude': pickupLatitude,
        'pickup_longitude': pickupLongitude,
        'dropoff_latitude': dropoffLatitude,
        'dropoff_longitude': dropoffLongitude,
        'distance_meters': distanceMeters,
        'price_paise': pricePaise,
        'status': 'pending',
      })
          .select()
          .single();

      AppLog.d("BOOKING_SUCCESS", response);

      return Booking.fromJson(response);
    } catch (e, st) {
      AppLog.e("BOOKING_ERROR", e, st);
      rethrow;
    }
  }
  Future<RouteResponse> calculateRoute({
    required double pickupLat,
    required double pickupLng,
    required double dropLat,
    required double dropLng,
    String? vehicleType,
    double? truckWeight,
    double? truckHeight,
  }) async {
    final response = await _supabase.functions.invoke(
      'calculate-route',
      body: {
        'pickup_lat': pickupLat,
        'pickup_lng': pickupLng,
        'drop_lat': dropLat,
        'drop_lng': dropLng,
        'vehicle_type': vehicleType,
        'truck_weight': truckWeight,
        'truck_height': truckHeight,
      },
    );

    if (response.data == null) {
      throw Exception('Route calculation failed');
    }

    return RouteResponse.fromJson(response.data);
  }
  Future<List<DriverCandidate>> findDrivers({
    required String bookingId,
  }) async {
    final response = await _supabase.functions.invoke(
      'optimal-dispatch',
      body: {
        'booking_id': bookingId,
      },
    );

    return (response.data as List)
        .map((e) => DriverCandidate.fromJson(e))
        .toList();
  }
  Future<List<Map<String, dynamic>>> getNearestDrivers(
      double latitude,
      double longitude,
      ) async {
    final response = await _supabase.rpc(
      'find_nearest_available_drivers',
      params: {
        'lat': latitude,
        'lng': longitude,
      },
    );

    return List<Map<String, dynamic>>.from(response);
  }
  Stream<List<Booking>> watchBookings() {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      return Stream.value([]);
    }

    return _supabase
        .from('bookings')
        .stream(primaryKey: ['id'])
        .eq('customer_id', userId)
        .map(
          (rows) => rows
          .map((e) => Booking.fromJson(e))
          .toList(),
    );
  }
  Stream<Map<String,dynamic>> watchDriverLocation(
      String driverId,
      ) {
    return _supabase
        .from('drivers')
        .stream(primaryKey: ['id'])
        .eq('id', driverId)
        .map((data) => data.first);
  }
  Future<void> updateDriverLocation({
    required double latitude,
    required double longitude,
  }) async {
    final driverId = _supabase.auth.currentUser!.id;

    await _supabase
        .from('drivers')
        .update({
      'latitude': latitude,
      'longitude': longitude,
      'last_seen': DateTime.now().toIso8601String(),
    }).eq('id', driverId);
  }
  Future<List<WalletTransaction>> getWalletHistory() async {
    final userId = _supabase.auth.currentUser!.id;

    final response = await _supabase
        .from('wallet_transactions')
        .select()
        .eq('user_id', userId)
        .order('created_at');

    return (response as List)
        .map((e) => WalletTransaction.fromJson(e))
        .toList();
  }
  // ================= PROFILE =================

  Future<Map<String, dynamic>?> getProfile() async {
    try {
      final userId = _supabase.auth.currentUser?.id;

      if (userId == null) return null;

      return await _supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
    } catch (e, st) {
      AppLog.e("PROFILE_ERROR", e, st);
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String fullName,
    required String mobileNumber,
    String? dateOfBirth,
  }) async {
    try {
      final userId = _supabase.auth.currentUser?.id;

      if (userId == null) {
        throw Exception("User not authenticated");
      }

      await _supabase
          .from('profiles')
          .update({
        'full_name': fullName,
        'mobile_number': mobileNumber,
      //  if (dateOfBirth != null) 'date_of_birth': dateOfBirth,
      })
          .eq('id', userId);

      AppLog.d("PROFILE", "Profile updated");
    } catch (e, st) {
      AppLog.e("PROFILE_UPDATE_ERROR", e, st);
      rethrow;
    }
  }

// ================= BOOKING STATUS =================

  Future<void> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    try {
      await _supabase
          .from('bookings')
          .update({
        'status': status,
      })
          .eq('id', bookingId);

      AppLog.d(
        "BOOKING_STATUS",
        "Booking $bookingId -> $status",
      );
    } catch (e, st) {
      AppLog.e("BOOKING_STATUS_ERROR", e, st);
      rethrow;
    }
  }

// ================= DRIVER ASSIGNMENT =================

  Future<DriverCandidate?> dispatchBooking(
      String bookingId,
      ) async {
    try {
      final drivers = await findDrivers(
        bookingId: bookingId,
      );

      if (drivers.isEmpty) {
        return null;
      }

      return drivers.first;
    } catch (e, st) {
      AppLog.e("DISPATCH_ERROR", e, st);
      rethrow;
    }
  }

// ================= WALLET BALANCE =================

  Future<int> getWalletBalance() async {
    try {
      final userId = _supabase.auth.currentUser!.id;

      final response = await _supabase
          .from('wallet_transactions')
          .select('amount,type')
          .eq('user_id', userId);

      int balance = 0;

      for (final row in response) {
        final amount = row['amount'] as int;
        final type = row['type'];

        switch (type) {
          case 'topup':
          case 'bonus':
          case 'refund':
            balance += amount;
            break;

          case 'payment':
          case 'withdrawal':
          case 'commission':
          case 'penalty':
            balance -= amount;
            break;
        }
      }

      return balance;
    } catch (e, st) {
      AppLog.e("WALLET_BALANCE_ERROR", e, st);
      rethrow;
    }
  }

// ================= DRIVER STREAM =================

  Stream<DriverDetails?> watchDriverDetails() {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      return Stream.value(null);
    }

    return _supabase
        .from('driver_details')
        .stream(primaryKey: ['id'])
        .eq('id', userId)
        .map((rows) {
      if (rows.isEmpty) return null;
      return DriverDetails.fromJson(rows.first);
    });
  }

// ================= BOOKING DETAILS =================

  Future<Booking?> getBookingById(
      String bookingId,
      ) async {
    try {
      final response = await _supabase
          .from('bookings')
          .select()
          .eq('id', bookingId)
          .maybeSingle();

      if (response == null) return null;

      return Booking.fromJson(response);
    } catch (e, st) {
      AppLog.e("BOOKING_FETCH_ERROR", e, st);
      rethrow;
    }
  }

  // ================= REFERRALS =================

  Future<void> applyReferralCode(String code) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception("User not authenticated");

      // 1. Find the referrer
      final referrer = await _supabase
          .from('profiles')
          .select('id')
          .eq('referral_code', code.toUpperCase())
          .maybeSingle();

      if (referrer == null) {
        throw Exception("Invalid referral code");
      }

      final referrerId = referrer['id'];
      if (referrerId == userId) {
        throw Exception("You cannot refer yourself");
      }

      // 2. Update profile and create referral record
      // We do this in a single operation or RPC to be atomic if possible,
      // but here we'll use standard Supabase calls.
      
      await _supabase.from('profiles').update({
        'referred_by': referrerId,
      }).eq('id', userId);

      await _supabase.from('referrals').insert({
        'referrer_id': referrerId,
        'referred_id': userId,
        'status': 'pending'
      });

    } catch (e, st) {
      AppLog.e("REFERRAL_ERROR", e, st);
      rethrow;
    }
  }

  Future<Map<String, int>> getReferralStats() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return {'invited': 0, 'pending': 0, 'qualified': 0};

      final response = await _supabase
          .from('referrals')
          .select('status')
          .eq('referrer_id', userId);

      final List data = response as List;
      
      int invited = data.length;
      int pending = data.where((r) => r['status'] == 'pending').length;
      int qualified = data.where((r) => r['status'] == 'qualified').length;

      return {
        'invited': invited,
        'pending': pending,
        'qualified': qualified,
      };
    } catch (e) {
      return {'invited': 0, 'pending': 0, 'qualified': 0};
    }
  }
}
class RouteResponse {
  final double distanceMeters;
  final int durationSeconds;
  final String polyline;

  RouteResponse({
    required this.distanceMeters,
    required this.durationSeconds,
    required this.polyline,
  });

  factory RouteResponse.fromJson(Map<String,dynamic> json) {
    return RouteResponse(
      distanceMeters: json['distance_meters'],
      durationSeconds: json['duration_seconds'],
      polyline: json['polyline'],
    );
  }
}
class DriverCandidate {
  final String id;
  final String name;
  final double distanceKm;
  final int etaMinutes;

  DriverCandidate({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.etaMinutes,
  });

  factory DriverCandidate.fromJson(Map<String,dynamic> json) {
    return DriverCandidate(
      id: json['id'],
      name: json['name'],
      distanceKm: json['distance_km'],
      etaMinutes: json['eta_minutes'],
    );
  }
}
class WalletTransaction {
  final String id;
  final String userId;
  final int amount; // amount in paise
  final String type; // topup, payment, bonus, refund
  final String? description;
  final String? bookingId;
  final DateTime createdAt;

  WalletTransaction({
    required this.id,
    required this.userId,
    required this.amount,
    required this.type,
    this.description,
    this.bookingId,
    required this.createdAt,
  });

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    return WalletTransaction(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      amount: json['amount'] as int,
      type: json['type'] as String,
      description: json['description'] as String?,
      bookingId: json['booking_id'] as String?,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'amount': amount,
      'type': type,
      'description': description,
      'booking_id': bookingId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  WalletTransaction copyWith({
    String? id,
    String? userId,
    int? amount,
    String? type,
    String? description,
    String? bookingId,
    DateTime? createdAt,
  }) {
    return WalletTransaction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      description: description ?? this.description,
      bookingId: bookingId ?? this.bookingId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

}
class VehicleType {
  final String id;
  final String name;
  final String capacity;
  final String description;
  final double baseRate;
  final double perKmRate;
  final double multiplier;
  final String? iconName;

  VehicleType({
    required this.id,
    required this.name,
    required this.capacity,
    required this.description,
    required this.baseRate,
    required this.perKmRate,
    required this.multiplier,
    this.iconName,
  });

  factory VehicleType.fromJson(Map<String, dynamic> json) {
    return VehicleType(
      id: json['id'],
      name: json['name'],
      capacity: json['capacity'],
      description: json['description'] ?? '',
      baseRate: (json['base_rate'] as num).toDouble(),
      perKmRate: (json['per_km_rate'] as num).toDouble(),
      multiplier: (json['multiplier'] as num).toDouble(),
      iconName: json['icon_name'],
    );
  }

  int getCalculatedPrice(double distanceKm) {
    final raw = baseRate + (distanceKm * perKmRate);
    return (raw * multiplier).round();
  }
}