import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'user_provider.dart';

class AuthController extends ChangeNotifier {
  final Ref _ref;
  final GoTrueClient _auth = Supabase.instance.client.auth;
  final SupabaseClient _client = Supabase.instance.client;

  AuthController(this._ref);

  bool _loggedIn = false;
  bool _otpVerify = false;
  bool _busy = false;

  bool _otpSent = false;
  bool _otpVerified = false;

  String? _loginOtpPhone;
  String? _registerOtpPhone;
  String? _pendingReferralCode;

  bool get isLoggedIn => _loggedIn || _auth.currentSession != null;
  bool get otpVerify => _otpVerify;
  bool get isBusy => _busy;

  bool get isOtpSent => _otpSent;
  bool get isOtpVerified => _otpVerified;

  String? get loginOtpPhone => _loginOtpPhone;
  String? get registerOtpPhone => _registerOtpPhone;

  Future<void> bootstrap() async {
    final session = _auth.currentSession;
    _loggedIn = session != null;
    notifyListeners();
  }

  Future<void> login(String email, String password, String s) async {
    _busy = true;
    notifyListeners();

    try {
      final response = await _auth.signInWithPassword(
        email: email,
        password: password,
      );

      _loggedIn = response.session != null;
      _busy = false;
      _ref.invalidate(userProvider);
      notifyListeners();
    } catch (e) {
      _busy = false;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<void> login2222() async {
    _loggedIn = true;
    notifyListeners();
  }

  Future<String> sendLoginOtp(String phone) async {
    _busy = true;
    _otpSent = false;
    _otpVerified = false;
    
    // Ensure phone has a leading country code (+91 by default if 10 digits)
    final formattedPhone = phone.startsWith('+') ? phone : '+91$phone';
    _loginOtpPhone = formattedPhone;
    notifyListeners();

    try {
      await _auth.signInWithOtp(
        phone: formattedPhone,
      );

      _otpSent = true;
      _otpVerified = false;
      _busy = false;
      notifyListeners();

      return 'OTP sent successfully';
    } catch (e) {
      _busy = false;
      _otpSent = false;
      _otpVerified = false;
      _loginOtpPhone = null;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<String> verifyLoginOtp({
    required String phone,
    required String otp,
  }) async {
    _busy = true;
    notifyListeners();

    try {
      final formattedPhone = phone.startsWith('+') ? phone : '+91$phone';
      final response = await _auth.verifyOTP(
        phone: formattedPhone,
        token: otp,
        type: OtpType.sms,
      );

      _loggedIn = response.session != null;
      _otpVerify = true;
      _otpVerified = response.session != null;
      _busy = false;
      _ref.invalidate(userProvider);
      notifyListeners();

      if (response.session == null) {
        throw Exception('Verification failed. Session is null.');
      }

      return 'OTP verified successfully';
    } catch (e) {
      _busy = false;
      _otpVerified = false;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<String> sendRegisterOtp({
    required String fullName,
    required String dob,
    required String phone,
  }) async {
    // Forwarding to standard signup or signInWithOtp to keep signature compatible
    return signup(
      fullName: fullName,
      dob: dob,
      phone: phone,
      email: '',
      password: '',
      termsAccepted: true,
    );
  }

  Future<String> verifyRegisterOtp({
    required String otp,
  }) async {
    _busy = true;
    notifyListeners();

    try {
      if (_registerOtpPhone == null) {
        throw Exception('Registration phone number not found. Please try again.');
      }

      final response = await _auth.verifyOTP(
        phone: _registerOtpPhone!,
        token: otp,
        type: OtpType.sms,
      );

      _otpVerified = response.session != null;
      _loggedIn = response.session != null;

      if (_loggedIn && response.user != null) {
        // Create profile for phone user if it doesn't exist
        await _client.from('profiles').upsert({
          'id': response.user!.id,
          'full_name': response.user!.userMetadata?['full_name'],
          'role': response.user!.userMetadata?['role'] ?? 'customer',
          'date_of_birth': response.user!.userMetadata?['date_of_birth'],
          'mobile_number': _registerOtpPhone,
        });

        // Apply pending referral
        if (_pendingReferralCode != null && _pendingReferralCode!.isNotEmpty) {
          try {
            final referrer = await _client
                .from('profiles')
                .select('id')
                .eq('referral_code', _pendingReferralCode!.toUpperCase())
                .maybeSingle();

            if (referrer != null && referrer['id'] != response.user!.id) {
              await _client.from('profiles').update({
                'referred_by': referrer['id'],
              }).eq('id', response.user!.id);

              await _client.from('referrals').insert({
                'referrer_id': referrer['id'],
                'referred_id': response.user!.id,
                'status': 'pending'
              });
            }
          } catch (e) {
            debugPrint("Referral application failed: $e");
          }
          _pendingReferralCode = null;
        }
      }

      _busy = false;
      _ref.invalidate(userProvider);
      notifyListeners();

      if (response.session == null) {
        throw Exception('OTP verification failed.');
      }

      return 'OTP verified successfully';
    } catch (e) {
      _busy = false;
      _otpVerified = false;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<void> sendOTp(String email, String password) async {
    await _auth.signInWithOtp(email: email);
  }

  Future<void> verifyOTp() async {
    _otpVerify = true;
    notifyListeners();
  }

  Future<void> forgotPassword(String email) async {
    _busy = true;
    notifyListeners();
    try {
      await _auth.resetPasswordForEmail(email);
      _busy = false;
      notifyListeners();
    } catch (e) {
      _busy = false;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<String> signup({
    required String fullName,
    required String dob,
    required String phone,
    required String email,
    required String password,
    required bool termsAccepted,
    String? referralCode,
    String role = 'customer', // options: 'customer', 'driver', 'fleet'
  }) async {
    _busy = true;
    _pendingReferralCode = referralCode;
    notifyListeners();

    try {
      if (email.isNotEmpty) {
        // Email signup with password
        final response = await _auth.signUp(
          email: email,
          password: password,
          data: {
            'full_name': fullName,
            'role': role,
            'date_of_birth': dob,
          },
        );

        if (response.user != null) {
          // Also insert/upsert into profile table
          await _client.from('profiles').upsert({
            'id': response.user!.id,
            'full_name': fullName,
            'role': role,
            'date_of_birth': dob,
            'email_address': email,
            'mobile_number': phone.isNotEmpty ? phone : null,
          });

          // Apply referral if provided
          if (referralCode != null && referralCode.isNotEmpty) {
            try {
              // We'll use the repository's logic but directly here since we have _client
              final referrer = await _client
                  .from('profiles')
                  .select('id')
                  .eq('referral_code', referralCode.toUpperCase())
                  .maybeSingle();

              if (referrer != null) {
                await _client.from('profiles').update({
                  'referred_by': referrer['id'],
                }).eq('id', response.user!.id);

                await _client.from('referrals').insert({
                  'referrer_id': referrer['id'],
                  'referred_id': response.user!.id,
                  'status': 'pending'
                });
              }
            } catch (e) {
              debugPrint("Referral application failed: $e");
            }
          }
        }

        _busy = false;
        _ref.invalidate(userProvider);
        notifyListeners();
        return 'Registration successful! Verification required.';
      } else {
        // Phone signup (OTP flow)
        final formattedPhone = phone.startsWith('+') ? phone : '+91$phone';
        _registerOtpPhone = formattedPhone;
        
        await _auth.signInWithOtp(
          phone: formattedPhone,
          data: {
            'full_name': fullName,
            'role': role,
            'date_of_birth': dob,
          },
        );

        _otpSent = true;
        _busy = false;
        notifyListeners();
        return 'OTP sent successfully';
      }
    } catch (e) {
      _busy = false;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<void> updateProfile({
    required String fullName,
    required String email,
    required String phone,
    String? dob,
    String? password,
  }) async {
    _busy = true;
    notifyListeners();

    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      await _auth.updateUser(
        UserAttributes(
          email: email != user.email && email.isNotEmpty ? email : null,
          phone: phone != user.phone && phone.isNotEmpty ? phone : null,
          password: password,
          data: {
            'full_name': fullName,
            if (dob != null) 'date_of_birth': dob,
          },
        ),
      );

      try {
        await _client.from('profiles').upsert({
          'id': user.id,
          'full_name': fullName,
          'role': user.userMetadata?['role'] ?? 'customer',
          'date_of_birth': dob ?? user.userMetadata?['date_of_birth'],
          'email_address': email,
          'mobile_number': phone,
        });
      } catch (_) {
        // profiles table lookup error
      }

      _ref.invalidate(userProvider);
      _busy = false;
      notifyListeners();
    } catch (e) {
      _busy = false;
      notifyListeners();
      throw Exception(_cleanError(e));
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    _loggedIn = false;
    _otpVerify = false;
    resetOtpState(notify: false);
    _ref.invalidate(userProvider);
    notifyListeners();
  }

  void resetOtpState({bool notify = true}) {
    if (!_otpSent && !_otpVerified && _loginOtpPhone == null && _registerOtpPhone == null) {
      return;
    }

    _otpSent = false;
    _otpVerified = false;
    _loginOtpPhone = null;
    _registerOtpPhone = null;

    if (notify) {
      notifyListeners();
    }
  }

  String _cleanError(Object error) {
    return error.toString()
        .replaceAll('Exception: ', '')
        .replaceAll('AuthException: ', '')
        .trim();
  }
}

final authControllerProvider = ChangeNotifierProvider<AuthController>((ref) {
  final controller = AuthController(ref);
  controller.bootstrap();
  return controller;
});