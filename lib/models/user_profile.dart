class UserProfile {
  final String id;
  final String fullName;
  final String role;
  final bool isVerified;
  final String? mobileNumber;
  final String? emailAddress;
  final String? dateOfBirth;

  UserProfile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.isVerified,
    this.mobileNumber,
    this.emailAddress,
    this.dateOfBirth,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? '',
      role: json['role'] as String? ?? 'customer',
      isVerified: json['is_verified'] as bool? ?? false,
      mobileNumber: json['mobile_number'] as String?,
      emailAddress: json['email_address'] as String?,
      dateOfBirth: json['date_of_birth'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'role': role,
      'is_verified': isVerified,
      'mobile_number': mobileNumber,
      'email_address': emailAddress,
      'date_of_birth': dateOfBirth,
    };
  }
}
