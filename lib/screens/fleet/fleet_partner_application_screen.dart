import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/auth/user_provider.dart';
import '../../core/theme/app_colors.dart';

class FleetPartnerApplicationScreen extends ConsumerStatefulWidget {
  const FleetPartnerApplicationScreen({super.key});

  @override
  ConsumerState<FleetPartnerApplicationScreen> createState() => _FleetPartnerApplicationScreenState();
}

class _FleetPartnerApplicationScreenState extends ConsumerState<FleetPartnerApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  int _currentStep = 0;

  // Step 1: Business Info
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _businessNameController;
  late TextEditingController _addressController;
  late TextEditingController _gstController;

  // Step 2: Fleet Details
  late TextEditingController _fleetSizeController;
  final Set<String> _selectedCategories = {};
  bool _isVerifiedDriver = false;

  // Step 3: Documents
  // In a real app, you'd handle file paths/XFile here

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _businessNameController = TextEditingController();
    _addressController = TextEditingController();
    _gstController = TextEditingController();
    _fleetSizeController = TextEditingController();

    // Pre-fill from user provider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(userProvider).value;
      if (user != null) {
        setState(() {
          _nameController.text = user.fullName;
          _emailController.text = user.emailAddress ?? '';
        });
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _businessNameController.dispose();
    _addressController.dispose();
    _gstController.dispose();
    _fleetSizeController.dispose();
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.grey),
          onPressed: () {
            if (_currentStep > 0) {
              setState(() => _currentStep--);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            Text(
              'fleet_partner_app'.tr(),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: navyText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'partner_with_us_grow'.tr(),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 32),
            _buildStepper(),
            const SizedBox(height: 32),
            _buildStepContent(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStepper() {
    return Row(
      children: [
        _buildStepItem(0, Icons.business, 'business_info'.tr()),
        _buildStepDivider(0),
        _buildStepItem(1, Icons.swap_horiz, 'fleet_details_label'.tr()),
        _buildStepDivider(1),
        _buildStepItem(2, Icons.description_outlined, 'documents_label'.tr()),
        _buildStepDivider(2),
        _buildStepItem(3, Icons.check_circle_outline, 'review'.tr()),
      ],
    );
  }

  Widget _buildStepItem(int step, IconData icon, String label) {
    final bool isActive = _currentStep == step;
    final bool isCompleted = _currentStep > step;
    final Color color = isActive || isCompleted ? AppColors.primaryOrange : Colors.grey[300]!;

    return Expanded(
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isActive || isCompleted ? AppColors.primaryOrange : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
            child: Icon(
              isCompleted ? Icons.check : icon,
              color: isActive || isCompleted ? Colors.white : Colors.grey[400],
              size: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              color: isActive ? AppColors.primaryOrange : Colors.grey[400],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepDivider(int afterStep) {
    final bool isCompleted = _currentStep > afterStep;
    return Container(
      width: 20,
      height: 2,
      margin: const EdgeInsets.only(bottom: 20),
      color: isCompleted ? AppColors.primaryOrange : Colors.grey[200],
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildBusinessInfoForm();
      case 1:
        return _buildFleetDetailsForm();
      case 2:
        return _buildDocumentsForm();
      case 3:
        return _buildReviewSection();
      default:
        return const SizedBox();
    }
  }

  Widget _buildBusinessInfoForm() {
    return _buildCardWrapper(
      title: 'business_information_label'.tr(),
      content: [
        _buildLabel('full_name'.tr(), required: true),
        _buildTextField(_nameController, ''),
        const SizedBox(height: 20),
        _buildLabel('email_optional'.tr()),
        _buildTextField(_emailController, 'business@example.com'),
        const SizedBox(height: 20),
        _buildLabel('business_fleet_name'.tr(), required: true),
        _buildTextField(_businessNameController, 'business_fleet_name_hint'.tr()),
        const SizedBox(height: 20),
        _buildLabel('business_address'.tr(), required: true),
        _buildTextField(_addressController, 'business_address_hint'.tr(), maxLines: 3),
        const SizedBox(height: 20),
        _buildLabel('gst_registration'.tr()),
        _buildTextField(_gstController, 'gst_registration_hint'.tr()),
      ],
      onNext: () {
        if (_nameController.text.isNotEmpty && _businessNameController.text.isNotEmpty && _addressController.text.isNotEmpty) {
          setState(() => _currentStep = 1);
        }
      },
    );
  }

  Widget _buildFleetDetailsForm() {
    final List<Map<String, String>> vehicleOptions = [
      {'key': '3w', 'title': 'three_wheeler'.tr(), 'desc': 'three_wheeler_desc'.tr(), 'icon': '🚚'},
      {'key': 'bike', 'title': 'bike_delivery'.tr(), 'desc': 'bike_delivery_desc'.tr(), 'icon': '🏍️'},
      {'key': 'mini', 'title': 'mini_truck'.tr(), 'desc': 'mini_truck_desc'.tr(), 'icon': '🚛'},
      {'key': 'pickup', 'title': 'pickup_vehicle'.tr(), 'desc': 'pickup_vehicle_desc'.tr(), 'icon': '🚚'},
      {'key': '10ft', 'title': 'ten_feet_truck'.tr(), 'desc': 'ten_feet_truck_desc'.tr(), 'icon': '🚛'},
      {'key': '14ft', 'title': 'fourteen_feet_truck'.tr(), 'desc': 'fourteen_feet_truck_desc'.tr(), 'icon': '🚛'},
    ];

    return _buildCardWrapper(
      title: 'fleet_details_label'.tr(),
      content: [
        _buildLabel('estimated_fleet_size'.tr(), required: true),
        _buildTextField(_fleetSizeController, 'number_of_vehicles'.tr(), keyboardType: TextInputType.number),
        const SizedBox(height: 24),
        _buildLabel('vehicle_categories_operate'.tr(), required: true),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: vehicleOptions.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.85,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final opt = vehicleOptions[index];
            final isSelected = _selectedCategories.contains(opt['key']);
            return GestureDetector(
              onTap: () {
                setState(() {
                  if (isSelected) {
                    _selectedCategories.remove(opt['key']);
                  } else {
                    _selectedCategories.add(opt['key']!);
                  }
                });
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFFFF7F2) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppColors.primaryOrange : Colors.grey[200]!,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(opt['icon']!, style: const TextStyle(fontSize: 20)),
                    const SizedBox(height: 8),
                    Text(
                      opt['title']!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? AppColors.primaryOrange : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        opt['desc']!,
                        style: TextStyle(fontSize: 10, color: Colors.grey[600], height: 1.3),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD0E5FF)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: _isVerifiedDriver,
                  onChanged: (v) => setState(() => _isVerifiedDriver = v ?? false),
                  activeColor: AppColors.primaryOrange,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'verified_driver_checkbox'.tr(),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E3A8A)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'verified_driver_notice'.tr(),
                      style: const TextStyle(fontSize: 11, color: Color(0xFF1E3A8A)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      onNext: () {
        if (_fleetSizeController.text.isNotEmpty && _selectedCategories.isNotEmpty) {
          setState(() => _currentStep = 2);
        }
      },
    );
  }

  Widget _buildDocumentsForm() {
    return _buildCardWrapper(
      title: 'business_documents_label'.tr(),
      content: [
        if (_isVerifiedDriver)
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FFF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFC6F6D5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle_outline, color: Color(0xFF2F855A), size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'verified_driver_doc_note'.tr(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF2F855A), height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        _buildLabel('business_reg_cert'.tr()),
        Text(
          'business_reg_cert_desc'.tr(),
          style: TextStyle(fontSize: 11, color: Colors.grey[500]),
        ),
        const SizedBox(height: 16),
        Container(
          height: 160,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!, style: BorderStyle.solid),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_upload_outlined, color: AppColors.primaryOrange, size: 32),
              const SizedBox(height: 12),
              Text(
                'click_upload_drag'.tr(),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primaryOrange),
              ),
              const SizedBox(height: 4),
              Text(
                'upload_formats'.tr(),
                style: TextStyle(fontSize: 11, color: Colors.grey[400]),
              ),
            ],
          ),
        ),
      ],
      onNext: () {
        setState(() => _currentStep = 3);
      },
    );
  }

  Widget _buildReviewSection() {
    return _buildCardWrapper(
      title: 'review_your_application'.tr(),
      content: [
        _buildReviewItem('business_info'.tr(), {
          'full_name'.tr(): _nameController.text,
          'business_fleet_name'.tr(): _businessNameController.text,
        }, icon: Icons.business),
        const SizedBox(height: 16),
        _buildReviewItem('fleet_details_label'.tr(), {
          'estimated_fleet_size'.tr(): '${_fleetSizeController.text} ${'vehicles'.tr()}',
          'vehicle_categories_operate'.tr(): _selectedCategories.join(', '),
          'verified_driver_checkbox'.tr(): _isVerifiedDriver ? 'Yes' : 'No',
        }, icon: Icons.swap_horiz),
        const SizedBox(height: 16),
        _buildReviewItem('documents_label'.tr(), {
          'verified_driver_checkbox'.tr(): _isVerifiedDriver ? 'Using existing driver verification' : '-',
          'business_reg_cert'.tr(): 'Business Registration',
        }, icon: Icons.description_outlined, isCheckList: true),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(value: false, onChanged: null), // Add state if needed
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'review_app_confirm'.tr(),
                  style: const TextStyle(fontSize: 11, color: Color(0xFF1E3A8A), height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
      onNext: () {
        // Final submission logic
      },
      nextLabel: 'submit_kyc'.tr(),
      isFinal: true,
    );
  }

  Widget _buildCardWrapper({
    required String title,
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
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A237E),
            ),
          ),
          const SizedBox(height: 24),
          ...content,
          const Divider(height: 48),
          Row(
            children: [
              if (_currentStep > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _currentStep--),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: BorderSide(color: Colors.grey[300]!),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text('back'.tr()),
                  ),
                ),
                const SizedBox(width: 16),
              ] else ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: BorderSide(color: Colors.grey[300]!),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text('cancel'.tr()),
                  ),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: onNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(nextLabel ?? 'continue'.tr(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(width: 8),
                      Icon(isFinal ? Icons.check_circle : Icons.arrow_forward, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewItem(String title, Map<String, String> items, {required IconData icon, bool isCheckList = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.primaryOrange),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1A237E))),
            ],
          ),
          const SizedBox(height: 12),
          ...items.entries.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: isCheckList 
              ? Row(
                  children: [
                    const Icon(Icons.check, size: 14, color: Colors.green),
                    const SizedBox(width: 8),
                    Expanded(child: Text(e.value, style: const TextStyle(fontSize: 12, color: Colors.black87))),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("${e.key}: ", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.black54)),
                    Expanded(child: Text(e.value, style: const TextStyle(fontSize: 12, color: Colors.black87))),
                  ],
                ),
          )),
        ],
      ),
    );
  }

  Widget _buildLabel(String label, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xFF1A237E),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          children: [
            if (required)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Colors.red),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String hint, {
        bool enabled = true,
        TextInputType? keyboardType,
        int maxLines = 1,
      }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: enabled ? Colors.white : Colors.grey[50],
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.primaryOrange),
          ),
        ),
      ),
    );
  }
}
