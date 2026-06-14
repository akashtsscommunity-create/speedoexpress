import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../core/theme/app_colors.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const Color bgLight = Color(0xFFF8F9FB);
    const Color textNavy = Color(0xFF1A237E);

    return Scaffold(
      backgroundColor: bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: textNavy, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Settings'.tr(),
          style: const TextStyle(
            color: textNavy,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey[200]!),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildSettingItem(
                    icon: Icons.notifications_none_rounded,
                    title: 'notifications'.tr(),
                    subtitle: 'notifications_desc'.tr(),
                    isSoon: true,
                  ),
                  const Divider(height: 1, indent: 64),
                  _buildSettingItem(
                    icon: Icons.dark_mode_outlined,
                    title: 'appearance'.tr(),
                    subtitle: 'appearance_desc'.tr(),
                    isSoon: true,
                  ),
                  const Divider(height: 1, indent: 64),
                  _buildSettingItem(
                    icon: Icons.language_rounded,
                    title: 'language'.tr(),
                    subtitle: context.locale.languageCode == 'en' ? 'English' : 'हिन्दी',
                    isSoon: true,
                  ),
                  const Divider(height: 1, indent: 64),
                  _buildSettingItem(
                    icon: Icons.security_outlined,
                    title: 'privacy_security'.tr(),
                    subtitle: 'privacy_security_desc'.tr(),
                    isSoon: true,
                  ),
                  const Divider(height: 1, indent: 64),
                  _buildSettingItem(
                    icon: Icons.help_outline_rounded,
                    title: 'help_support'.tr(),
                    subtitle: 'help_support_desc'.tr(),
                    iconColor: AppColors.primaryOrange,
                    isLast: true,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Text(
              'app_version_label'.tr(),
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    required String subtitle,
    bool isSoon = false,
    bool isLast = false,
    Color? iconColor,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: (iconColor ?? Colors.grey[600]!).withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor ?? Colors.grey[600], size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey[500],
        ),
      ),
      trailing: isSoon
          ? Text(
              'soon'.tr(),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[400],
                fontWeight: FontWeight.w500,
              ),
            )
          : const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
      onTap: isSoon ? null : () {},
      shape: isLast
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
            )
          : null,
    );
  }
}
