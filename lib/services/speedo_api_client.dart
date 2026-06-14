import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import '../models/booking.dart';
import '../app/constant.dart';

class SpeedoApiException implements Exception {
  final String message;
  final int? statusCode;
  SpeedoApiException(this.message, {this.statusCode});

  @override
  String toString() => 'SpeedoApiException: $message (Status: $statusCode)';
}

class SpeedoApiClient {
  final String baseUrl;
  String? _accessToken;
  String? _refreshToken;

  SpeedoApiClient({required this.baseUrl});

  // Getter to check authentication state
  bool get isAuthenticated => token != null;
  String? get token => _accessToken ?? Supabase.instance.client.auth.currentSession?.accessToken;

  // Set tokens manually (e.g. if loaded from secure storage)
  void setSessionTokens(String access, String refresh) {
    _accessToken = access;
    _refreshToken = refresh;
  }

  Map<String, String> _headers() {
    final headers = {'Content-Type': 'application/json'};
    final activeToken = token;
    if (activeToken != null) {
      headers['Authorization'] = 'Bearer $activeToken';
    }
    return headers;
  }

  // Handle HTTP Responses helper
  dynamic _processResponse(http.Response response) {
    final body = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    } else {
      final errorMsg = body['error'] ?? body['message'] ?? 'An error occurred';
      throw SpeedoApiException(errorMsg, statusCode: response.statusCode);
    }
  }

  // ================= AUTH ENDPOINTS =================

  /// Logs in the user using email and password
  Future<UserProfile> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: _headers(),
      body: jsonEncode({'email': email, 'password': password}),
    );

    final data = _processResponse(response);
    _accessToken = data['accessToken'];
    _refreshToken = data['refreshToken'];
    return UserProfile.fromJson(data['user']);
  }

  /// Registers a new user account
  Future<void> signup({
    required String email,
    required String password,
    required String fullName,
    String role = 'customer',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/signup'),
      headers: _headers(),
      body: jsonEncode({
        'email': email,
        'password': password,
        'fullName': fullName,
        'role': role,
      }),
    );

    _processResponse(response);
  }

  /// Refreshes the active JWT using the refresh token
  Future<void> refreshSession() async {
    if (_refreshToken == null) {
      throw SpeedoApiException('No refresh token available');
    }

    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/refresh'),
      headers: _headers(),
      body: jsonEncode({'refreshToken': _refreshToken}),
    );

    final data = _processResponse(response);
    _accessToken = data['accessToken'];
    _refreshToken = data['refreshToken'];
  }

  /// Modifies customer metadata profiles details
  Future<UserProfile> updateProfile({
    String? fullName,
    String? dateOfBirth,
    String? mobileNumber,
    String? emailAddress,
  }) async {
    final Map<String, dynamic> body = {};
    if (fullName != null) body['fullName'] = fullName;
    if (dateOfBirth != null) body['dateOfBirth'] = dateOfBirth;
    if (mobileNumber != null) body['mobileNumber'] = mobileNumber;
    if (emailAddress != null) body['emailAddress'] = emailAddress;

    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/update-profile'),
      headers: _headers(),
      body: jsonEncode(body),
    );

    final data = _processResponse(response);
    return UserProfile.fromJson(data['profile']);
  }

  // ================= OTP / PASSWORD RESET =================

  /// Dispatches verification OTP (email or phone)
  Future<void> sendOtp({
    String? email,
    String? phone,
    String channel = 'email',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/sendotp'),
      headers: _headers(),
      body: jsonEncode({
        'email': email,
        'phone': phone,
        'channel': channel,
      }),
    );

    _processResponse(response);
  }

  /// Verifies OTP code correctness and updates profile verification status
  Future<void> verifyOtp({
    String? email,
    String? phone,
    required String otp,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/verifyotp'),
      headers: _headers(),
      body: jsonEncode({
        'email': email,
        'phone': phone,
        'otp': otp,
      }),
    );

    _processResponse(response);
  }

  /// Initiates password recovery process
  Future<void> forgotPassword(String email) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/forgotPassword'),
      headers: _headers(),
      body: jsonEncode({'email': email}),
    );

    _processResponse(response);
  }

  // ================= BOOKINGS ENDPOINTS =================

  /// Creates a booking (automatically runs matching to active drivers in nearest order)
  Future<Booking> createBooking({
    required String vehicleType,
    required String pickupAddress,
    required String dropoffAddress,
    required double pickupLatitude,
    required double pickupLongitude,
    required double dropoffLatitude,
    required double dropoffLongitude,
    required double distanceMeters,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/bookings/create'),
      headers: _headers(),
      body: jsonEncode({
        'vehicleType': vehicleType,
        'pickupAddress': pickupAddress,
        'dropoffAddress': dropoffAddress,
        'pickupLatitude': pickupLatitude,
        'pickupLongitude': pickupLongitude,
        'dropoffLatitude': dropoffLatitude,
        'dropoffLongitude': dropoffLongitude,
        'distanceMeters': distanceMeters,
      }),
    );

    final data = _processResponse(response);
    return Booking.fromJson(data['booking']);
  }

  /// Cancels an existing booking
  Future<Booking> cancelBooking(String bookingId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/bookings/$bookingId/status'),
      headers: _headers(),
      body: jsonEncode({'status': 'cancelled'}),
    );

    final data = _processResponse(response);
    return Booking.fromJson(data['booking']);
  }

  /// Fetches customer booking / ride history list
  Future<List<Booking>> getMyHistory() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/bookings/my'),
      headers: _headers(),
    );

    final data = _processResponse(response);
    final List<dynamic> bookingsJson = data['bookings'] ?? [];
    return bookingsJson.map((b) => Booking.fromJson(b)).toList();
  }
}

final speedoApiClientProvider = Provider<SpeedoApiClient>((ref) {
  return SpeedoApiClient(baseUrl: Constant.baseUrl);
});
