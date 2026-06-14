import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/supabase_service.dart';
import '../../models/user_model.dart';

final userProvider = FutureProvider<UserModel?>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return null;

  try {
    final repo = ref.read(supabaseRepositoryProvider);
    final data = await repo.getProfile();

    if (data != null) {
      return UserModel(
        id: user.id,
        fullName: data['full_name'] as String? ?? user.userMetadata?['full_name'] as String? ?? '',
        mobileNumber: data['mobile_number']?.toString() ?? user.phone,
        emailAddress: data['email_address']?.toString() ?? user.email,
        role: data['role'] as String? ?? user.userMetadata?['role'] as String? ?? 'customer',
        isVerified: user.phoneConfirmedAt != null || user.emailConfirmedAt != null,
        referralCode: data['referral_code']?.toString(),
      );
    }
  } catch (_) {
    // Fallback to metadata if DB table does not exist yet or request fails
  }

  return UserModel(
    id: user.id,
    fullName: user.userMetadata?['full_name'] as String? ?? '',
    mobileNumber: user.phone,
    emailAddress: user.email,
    role: user.userMetadata?['role'] as String? ?? 'customer',
    isVerified: user.phoneConfirmedAt != null || user.emailConfirmedAt != null,
  );
});
