import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speedoexpress/state/supabase_providers.dart';
import '../../core/auth/user_provider.dart';
import '../../core/theme/app_colors.dart';

class KycSubmissionScreen extends ConsumerStatefulWidget {
  const KycSubmissionScreen({super.key});

  @override
  ConsumerState<KycSubmissionScreen> createState() => _KycSubmissionScreenState();
}

class _KycSubmissionScreenState extends ConsumerState<KycSubmissionScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Controllers for all steps
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _dobController;

  late TextEditingController _aadharNumberController;
  late TextEditingController _licenseNumberController;
  late TextEditingController _licenseExpiryController;

  XFile? _profileFile;
  XFile? _aadharFrontFile;
  XFile? _aadharBackFile;
  XFile? _licenseFrontFile;
  XFile? _licenseBackFile;

  int _currentStep = 0;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _emailController = TextEditingController();
    _dobController = TextEditingController();

    _aadharNumberController = TextEditingController();
    _licenseNumberController = TextEditingController();
    _licenseExpiryController = TextEditingController();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.3, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward();

    // Pre-fill from user provider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(userProvider).value;
      if (user != null) {
        setState(() {
          _nameController.text = user.fullName;
          _phoneController.text = user.mobileNumber ?? '';
          _emailController.text = user.emailAddress ?? '';
          if (user.dateOfBirth != null) {
            _dobController.text = user.dateOfBirth!;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _aadharNumberController.dispose();
    _licenseNumberController.dispose();
    _licenseExpiryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Color bgLight = Color(0xFFF8F9FB);
    const Color navyText = Color(0xFF1A237E);

    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.grey, size: 18),
            onPressed: () {
              if (_currentStep > 0) {
                setState(() => _currentStep--);
              } else {
                Navigator.of(context).pop();
              }
            },
          ),
        ),
        title: Text(
          'back'.tr(),
          style: const TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.w500),
        ),
        titleSpacing: 0,
        actions: [
          if (_currentStep < 3)
            TextButton(
              onPressed: () => setState(() => _currentStep = 3),
              child: Text(
                'skip_review'.tr(),
                style: const TextStyle(color: AppColors.primaryOrange, fontSize: 14),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primaryOrange.withOpacity(0.1), Colors.transparent],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user, color: AppColors.primaryOrange, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'verify_to_earn'.tr(),
                    style: TextStyle(color: AppColors.primaryOrange, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'become_driver'.tr(),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: navyText,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'complete_app_to_earn'.tr(),
              style: TextStyle(color: Colors.grey[600], fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 32),
            _buildStepper(),
            const SizedBox(height: 32),
            FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: _buildStepContent(),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildStepItem(0, Icons.person_outline, Icons.person, 'personal_info'.tr()),
          _buildStepDivider(0),
          _buildStepItem(1, Icons.credit_card_outlined, Icons.credit_card, 'aadhaar_card'.tr()),
          _buildStepDivider(1),
          _buildStepItem(2, Icons.car_rental_outlined, Icons.car_rental, 'driving_license'.tr()),
          _buildStepDivider(2),
          _buildStepItem(3, Icons.checklist_outlined, Icons.checklist, 'review'.tr()),
        ],
      ),
    );
  }

  Widget _buildStepItem(int step, IconData inactiveIcon, IconData activeIcon, String label) {
    final bool isActive = _currentStep == step;
    final bool isCompleted = _currentStep > step;
    final Color color = isActive || isCompleted ? AppColors.primaryOrange : Colors.grey[300]!;

    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: isActive || isCompleted
                    ? LinearGradient(
                  colors: [AppColors.primaryOrange, AppColors.primaryOrange.withOpacity(0.8)],
                )
                    : null,
                color: isActive || isCompleted ? null : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isActive ? AppColors.primaryOrange : (isCompleted ? AppColors.primaryOrange : Colors.grey[200]!),
                  width: isActive ? 3 : 2,
                ),
                boxShadow: isActive
                    ? [
                  BoxShadow(
                    color: AppColors.primaryOrange.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
                    : null,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  isCompleted ? Icons.check : (isActive ? activeIcon : inactiveIcon),
                  key: ValueKey(isCompleted),
                  color: isActive || isCompleted ? Colors.white : Colors.grey[400],
                  size: 22,
                ),
              ),
            ),
            const SizedBox(height: 10),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive ? AppColors.primaryOrange : Colors.grey[500],
                letterSpacing: 0.3,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepDivider(int afterStep) {
    final bool isCompleted = _currentStep > afterStep;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 20,
      height: 2,
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        gradient: isCompleted
            ? LinearGradient(
          colors: [AppColors.primaryOrange, AppColors.primaryOrange.withOpacity(0.5)],
        )
            : null,
        color: isCompleted ? null : Colors.grey[200],
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildStepContent() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.1, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: Container(
        key: ValueKey(_currentStep),
        child: () {
          switch (_currentStep) {
            case 0:
              return _buildPersonalInfoForm();
            case 1:
              return _buildAadharForm();
            case 2:
              return _buildLicenseForm();
            case 3:
              return _buildReviewSection();
            default:
              return const SizedBox();
          }
        }(),
      ),
    );
  }

  Widget _buildPersonalInfoForm() {
    return _buildCardWrapper(
      title: 'personal_information'.tr(),
      icon: Icons.person_outline,
      content: [
        _buildInputField(
          label: 'full_name'.tr(),
          controller: _nameController,
          hint: 'enter_full_name'.tr(),
          required: true,
          icon: Icons.person_outline,
        ),
        const SizedBox(height: 20),
        _buildInputField(
          label: 'mobile_number'.tr(),
          controller: _phoneController,
          hint: 'registered_mobile'.tr(),
          required: true,
          enabled: false,
          icon: Icons.phone_android_outlined,
          helperText: 'registered_phone_notice'.tr(),
        ),
        const SizedBox(height: 20),
        _buildInputField(
          label: 'email_optional'.tr(),
          controller: _emailController,
          hint: 'enter_email'.tr(),
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 20),
        _buildInputField(
          label: 'date_of_birth'.tr(),
          controller: _dobController,
          hint: 'select_date'.tr(),
          required: true,
          readOnly: true,
          suffixIcon: Icons.calendar_today,
          onTap: () => _pickDate(_dobController),
          helperText: 'age_requirement_notice'.tr(),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[100]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.photo_camera_outlined, color: AppColors.primaryOrange, size: 20),
                  const SizedBox(width: 8),
                  _buildLabel('profile_photo_optional'.tr(), required: false),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: _profileFile != null
                            ? [
                          BoxShadow(
                            color: AppColors.primaryOrange.withOpacity(0.3),
                            blurRadius: 8,
                          ),
                        ]
                            : null,
                      ),
                      child: CircleAvatar(
                        radius: 36,
                        backgroundColor: Colors.grey[100],
                        backgroundImage: _profileFile != null
                            ? (kIsWeb ? NetworkImage(_profileFile!.path!) : FileImage(File(_profileFile!.path!))) as ImageProvider
                            : null,
                        child: _profileFile == null
                            ? Icon(Icons.camera_alt, color: Colors.grey[400], size: 28)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showImagePickerSourceDialog((file) => _profileFile = file),
                      icon: Icon(Icons.upload_file, color: AppColors.primaryOrange, size: 18),
                      label: Text('upload_photo'.tr(), style: const TextStyle(fontWeight: FontWeight.w500)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1A237E),
                        side: BorderSide(color: AppColors.primaryOrange.withOpacity(0.3)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
      onNext: () {
        if (_nameController.text.isNotEmpty && _dobController.text.isNotEmpty) {
          setState(() => _currentStep = 1);
        }
      },
    );
  }

  Widget _buildAadharForm() {
    return _buildCardWrapper(
      title: 'aadhar_card_details'.tr(),
      icon: Icons.credit_card_outlined,
      content: [
        _buildInputField(
          label: 'aadhaar_number'.tr(),
          controller: _aadharNumberController,
          hint: 'enter_12_digit_aadhar'.tr(),
          required: true,
          icon: Icons.numbers,
          keyboardType: TextInputType.number,
          maxLength: 12,
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'upload_documents'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1A237E)),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildUploadBox(
                      'aadhar_front'.tr(),
                      'upload_front'.tr(),
                      file: _aadharFrontFile,
                      onTap: () => _showImagePickerSourceDialog((f) => _aadharFrontFile = f),
                      required: true
                  )),
                  const SizedBox(width: 16),
                  Expanded(child: _buildUploadBox(
                      'aadhar_back'.tr(),
                      'upload_back'.tr(),
                      file: _aadharBackFile,
                      onTap: () => _showImagePickerSourceDialog((f) => _aadharBackFile = f),
                      required: true
                  )),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue[700], size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'photo_clear_notice'.tr(),
                  style: TextStyle(color: Colors.blue[700], fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ],
      onNext: () {
        if (_aadharNumberController.text.length >= 12 && _aadharFrontFile != null && _aadharBackFile != null) {
          setState(() => _currentStep = 2);
        }
      },
    );
  }

  Widget _buildLicenseForm() {
    return _buildCardWrapper(
      title: 'driving_license_details'.tr(),
      icon: Icons.car_rental_outlined,
      content: [
        _buildInputField(
          label: 'license_number'.tr(),
          controller: _licenseNumberController,
          hint: 'license_hint'.tr(),
          required: true,
          icon: Icons.credit_card_outlined,
        ),
        const SizedBox(height: 20),
        _buildInputField(
          label: 'license_expiry_date'.tr(),
          controller: _licenseExpiryController,
          hint: 'select_expiry_date'.tr(),
          required: true,
          readOnly: true,
          suffixIcon: Icons.event,
          onTap: () => _pickDate(_licenseExpiryController),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'upload_documents'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1A237E)),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildUploadBox(
                      'license_front'.tr(),
                      'upload_front'.tr(),
                      file: _licenseFrontFile,
                      onTap: () => _showImagePickerSourceDialog((f) => _licenseFrontFile = f),
                      required: true
                  )),
                  const SizedBox(width: 16),
                  Expanded(child: _buildUploadBox(
                    'license_back_optional'.tr(),
                    'upload_back'.tr(),
                    file: _licenseBackFile,
                    onTap: () => _showImagePickerSourceDialog((f) => _licenseBackFile = f),
                  )),
                ],
              ),
            ],
          ),
        ),
      ],
      onNext: () {
        if (_licenseNumberController.text.isNotEmpty && _licenseExpiryController.text.isNotEmpty && _licenseFrontFile != null) {
          setState(() => _currentStep = 3);
        }
      },
    );
  }

  Widget _buildReviewSection() {
    return _buildCardWrapper(
      title: 'review_your_application'.tr(),
      icon: Icons.checklist_outlined,
      content: [
        _buildReviewItem('personal_information'.tr(), Icons.person_outline, {
          'full_name'.tr(): _nameController.text,
          'phone'.tr(): _phoneController.text,
          'email'.tr(): _emailController.text.isNotEmpty ? _emailController.text : 'not_provided'.tr(),
          'date_of_birth'.tr(): _dobController.text,
        }, profileImage: _profileFile),
        const SizedBox(height: 16),
        _buildReviewItem('aadhaar_card'.tr(), Icons.credit_card, {
          'aadhaar_number'.tr(): 'XXXX XXXX ${_aadharNumberController.text.length > 4 ? _aadharNumberController.text.substring(_aadharNumberController.text.length - 4) : ""}',
        }, docs: [_aadharFrontFile, _aadharBackFile]),
        const SizedBox(height: 16),
        _buildReviewItem('driving_license'.tr(), Icons.car_rental, {
          'license_number'.tr(): _licenseNumberController.text,
          'license_expiry_date'.tr(): _licenseExpiryController.text,
        }, docs: [_licenseFrontFile, _licenseBackFile]),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryOrange.withOpacity(0.1), Colors.transparent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primaryOrange.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Icon(Icons.shield_outlined, color: AppColors.primaryOrange),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'submission_confirm_notice'.tr(),
                  style: TextStyle(color: Colors.grey[700], fontSize: 12, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
      onNext: () async {
        // Handle final submission
        try {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)),
          );

          final repo = ref.read(supabaseRepoProvider);

          // Upload documents
          final aadharUrl = await repo.uploadFile(_aadharFrontFile!.path, 'kyc-documents');
          final licenseUrl = await repo.uploadFile(_licenseFrontFile!.path, 'kyc-documents');

          await repo.submitKYC(
            license: _licenseNumberController.text,
            aadhaar: _aadharNumberController.text,
            licenseUrl: licenseUrl,
            aadhaarUrl: aadharUrl,
          );

          if (mounted) {
            Navigator.pop(context); // Close loading
            _showSubmissionSuccess();
          }
        } catch (e) {
          if (mounted) {
            Navigator.pop(context); // Close loading
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Submission failed: $e')),
            );
          }
        }
      },
      nextLabel: 'submit_application'.tr(),
      isFinal: true,
    );
  }

  Widget _buildCardWrapper({
    required String title,
    required IconData icon,
    required List<Widget> content,
    required VoidCallback onNext,
    String? nextLabel,
    bool isFinal = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primaryOrange.withOpacity(0.2), AppColors.primaryOrange.withOpacity(0.1)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.primaryOrange, size: 24),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A237E),
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          ...content,
          const Divider(height: 48, thickness: 1, color: Color(0xFFF0F0F0)),
          Row(
            children: [
              if (_currentStep > 0) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _currentStep--),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: Text('back'.tr(), style: const TextStyle(fontWeight: FontWeight.w500)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: BorderSide(color: Colors.grey[300]!),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                flex: 2,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  child: ElevatedButton(
                    onPressed: onNext,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                      shadowColor: AppColors.primaryOrange.withOpacity(0.3),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isFinal)
                          const Icon(Icons.send, size: 18)
                        else
                          const Icon(Icons.arrow_forward, size: 18),
                        const SizedBox(width: 8),
                        Text(
                            nextLabel ?? 'next'.tr(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5)
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUploadBox(String label, String hint, {bool required = false, XFile? file, VoidCallback? onTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label, required: required),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 110,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: file != null ? AppColors.primaryOrange : Colors.grey[200]!,
                  width: file != null ? 2 : 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: file != null
                    ? Stack(
                  fit: StackFit.expand,
                  children: [
                    kIsWeb
                        ? Image.network(file.path!, fit: BoxFit.cover)
                        : Image.file(File(file.path!), fit: BoxFit.cover),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black.withOpacity(0.3), Colors.transparent],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryOrange,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.check, color: Colors.white, size: 12),
                      ),
                    ),
                  ],
                )
                    : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.cloud_upload_outlined, color: AppColors.primaryOrange.withOpacity(0.6), size: 32),
                    const SizedBox(height: 8),
                    Text(hint, style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w500)),
                    Text(
                      'tap_to_upload'.tr(),
                      style: TextStyle(fontSize: 10, color: AppColors.primaryOrange.withOpacity(0.7)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReviewItem(String title, IconData icon, Map<String, String> items, {List<XFile?>? docs, XFile? profileImage}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFFF8F9FB), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[100]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryOrange, size: 18),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1A237E))),
            ],
          ),
          const SizedBox(height: 12),
          ...items.entries.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4,
                  height: 4,
                  margin: const EdgeInsets.only(top: 7, right: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: "${e.key}: ",
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
                        ),
                        TextSpan(
                          text: e.value,
                          style: const TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          )),
          if (profileImage != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primaryOrange, width: 2),
                    image: DecorationImage(
                      image: kIsWeb
                          ? NetworkImage(profileImage.path!)
                          : FileImage(File(profileImage.path!)) as ImageProvider,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('profile_photo_added'.tr(), style: TextStyle(fontSize: 11, color: Colors.green[600])),
              ],
            ),
          ],
          if (docs != null && docs.any((d) => d != null)) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: docs.where((d) => d != null).map((d) => _buildSmallDocPreview(d!)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSmallDocPreview(XFile file) {
    return Container(
      width: 55,
      height: 55,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            kIsWeb
                ? Image.network(file.path!, fit: BoxFit.cover)
                : Image.file(File(file.path!), fit: BoxFit.cover),
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool required = false,
    bool enabled = true,
    bool readOnly = false,
    IconData? icon,
    IconData? suffixIcon,
    VoidCallback? onTap,
    TextInputType? keyboardType,
    String? helperText,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label, required: required),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            maxLength: maxLength,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: hint,
              counterText: maxLength != null ? null : '',
              filled: true,
              fillColor: enabled ? Colors.white : Colors.grey[50],
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              prefixIcon: icon != null ? Icon(icon, size: 20, color: AppColors.primaryOrange) : null,
              suffixIcon: suffixIcon != null ? Icon(suffixIcon, size: 20, color: AppColors.primaryOrange) : null,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey[200]!),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey[200]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primaryOrange, width: 2),
              ),
            ),
          ),
        ),
        if (helperText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              helperText,
              style: TextStyle(color: Colors.grey[500], fontSize: 11, fontStyle: FontStyle.italic),
            ),
          ),
      ],
    );
  }

  Widget _buildLabel(String label, {bool required = false}) {
    return RichText(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Color(0xFF1A237E),
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: Colors.red, fontSize: 14),
            ),
        ],
      ),
    );
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime(1950),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primaryOrange,
              onPrimary: Colors.white,
              surface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        controller.text = "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
      });
    }
  }

  void _showImagePickerSourceDialog(Function(XFile?) onPicked) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'upload_photo'.tr(),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _buildPickerOption(
                      icon: Icons.camera_alt,
                      label: 'camera'.tr(),
                      onTap: () {
                        Navigator.pop(context);
                        _pickImage(ImageSource.camera, onPicked);
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildPickerOption(
                      icon: Icons.photo_library,
                      label: 'gallery'.tr(),
                      onTap: () {
                        Navigator.pop(context);
                        _pickImage(ImageSource.gallery, onPicked);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPickerOption({required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: AppColors.primaryOrange),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source, Function(XFile?) onPicked) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        imageQuality: 70,
      );
      if (image != null) {
        onPicked(image);
        setState(() {});
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _showSubmissionSuccess() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryOrange.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: AppColors.primaryOrange,
                  size: 64,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'submission_successful'.tr(),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'kyc_submitted_notice'.tr(),
                style: TextStyle(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('done'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}