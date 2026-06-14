import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:speedoexpress/state/supabase_providers.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/user_provider.dart';
import '../../core/theme/app_colors.dart';

class AuraDrawer extends ConsumerStatefulWidget {
  final String currentRoute;

  const AuraDrawer({super.key, required this.currentRoute});

  @override
  ConsumerState<AuraDrawer> createState() => _AuraDrawerState();
}

class _AuraDrawerState extends ConsumerState<AuraDrawer> {
  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userProvider);

    void _showLanguageDialog(BuildContext context) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('select_language'.tr()),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('English'),
                leading: Radio<Locale>(
                  value: const Locale('en'),
                  groupValue: context.locale,
                  onChanged: (Locale? value) {
                    context.setLocale(value!);
                    Navigator.pop(context);
                  },
                ),
                onTap: () {
                  context.setLocale(const Locale('en'));
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('हिन्दी (Hindi)'),
                leading: Radio<Locale>(
                  value: const Locale('hi'),
                  groupValue: context.locale,
                  onChanged: (Locale? value) {
                    context.setLocale(value!);
                    Navigator.pop(context);
                  },
                ),
                onTap: () {
                  context.setLocale(const Locale('hi'));
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      );
    }

    Widget _buildModernItem({
      required IconData icon,
      required String title,
      required VoidCallback onTap,
      bool selected = false,
      Color? customIconColor,
      Widget? trailing,
    }) {
      final isSelected = selected;
      final defaultIconColor = Colors.grey.shade600;
      final activeColor = AppColors.primaryOrange;

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              Navigator.of(context).pop();
              onTap();
            },
            borderRadius: BorderRadius.circular(16),
            splashColor: activeColor.withOpacity(0.1),
            highlightColor: activeColor.withOpacity(0.05),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: isSelected
                    ? activeColor.withOpacity(0.08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: isSelected
                    ? Border.all(color: activeColor.withOpacity(0.3), width: 1)
                    : null,
              ),
              child: Row(
                children: [
                  // Icon with modern gradient background when selected
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [activeColor, activeColor.withOpacity(0.8)],
                      )
                          : null,
                      color: isSelected ? null : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isSelected
                          ? Colors.white
                          : (customIconColor ?? defaultIconColor),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Title
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? activeColor
                            : Colors.grey.shade800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  // Trailing (e.g., version badge or arrow)
                  if (trailing != null) trailing,
                  if (!isSelected && trailing == null)
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: Colors.grey.shade400,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Drawer(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Premium Header with avatar and gradient
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primaryOrange.withOpacity(0.12),
                    Colors.white,
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(24),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: userAsync.when(
                  data: (user) {
                    final name = user?.fullName ?? '';
                    final displayName = name.isNotEmpty ? name : 'User';
                    final contactInfo = user?.mobileNumber ?? user?.emailAddress ?? '';
                    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

                    return Row(
                      children: [
                        // Animated avatar with ring
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.primaryOrange, Color(0xFFFF8C42)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryOrange.withOpacity(0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (contactInfo.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  contactInfo,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                  loading: () => const Row(
                    children: [
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 16),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                  error: (err, stack) => Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.error_outline, color: Colors.grey),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text('Error loading user info'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Main Menu Options
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _buildModernItem(
                    icon: Icons.person_outline_rounded,
                    title: 'my_profile'.tr(),
                    onTap: () => context.push('/profile/edit'),
                    selected: widget.currentRoute == '/profile/edit',
                  ),
                  _buildModernItem(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'wallet'.tr(),
                    onTap: () => context.push('/wallet'),
                    selected: widget.currentRoute == '/wallet',
                  ),
                  _buildModernItem(
                    icon: Icons.settings_outlined,
                    title: 'Settings'.tr(),
                    onTap: () => context.push('/settings'),
                    selected: widget.currentRoute == '/settings',
                  ),
                  _buildModernItem(
                    icon: Icons.my_location_rounded,
                    title: 'Live Tracking Demo',
                    onTap: () => context.push('/tracking'),
                    selected: widget.currentRoute == '/tracking',
                  ),
                  _buildModernItem(
                    icon: Icons.language_rounded,
                    title: 'language'.tr(),
                    onTap: () => _showLanguageDialog(context),
                    trailing: Text(
                      context.locale.languageCode == 'en' ? 'English' : 'हिन्दी',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.primaryOrange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _buildModernItem(
                    icon: Icons.headset_mic_outlined,
                    title: 'support_chat'.tr(),
                    onTap: () async {
                      try {
                        final bookings = await ref.read(supabaseRepoProvider).getActiveBookingsStream().first;
                        final chatId = bookings.isNotEmpty ? bookings.first.id : 'general_support';
                        if (mounted) context.push('/chat/$chatId');
                      } catch (e) {
                        if (mounted) context.push('/chat/111');
                      }
                    },
                    selected: widget.currentRoute.startsWith('/chat'),
                  ),
                  const SizedBox(height: 8),
                  // Modern expand section header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryOrange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'expand_business'.tr(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryOrange,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildModernItem(
                    icon: Icons.electric_rickshaw_outlined,
                    title: 'become_driver'.tr(),
                    onTap: () => context.push('/kyc'),
                    selected: widget.currentRoute == '/kyc',
                  ),
                  _buildModernItem(
                    icon: Icons.apartment_outlined,
                    title: 'become_fleet_owner'.tr(),
                    onTap: () => context.push('/fleet/apply'),
                    selected: widget.currentRoute == '/fleet/apply',
                  ),
                ],
              ),
            ),

            // Footer Section
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade100, width: 1),
                ),
              ),
              child: Column(
                children: [
                  _buildModernItem(
                    icon: Icons.info_outline_rounded,
                    title: 'version'.tr(),
                    onTap: () {},
                    customIconColor: Colors.grey.shade500,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primaryOrange, AppColors.primaryOrange.withOpacity(0.8)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'v4.1.1',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  _buildModernItem(
                    icon: Icons.logout_rounded,
                    title: 'sign_out'.tr(),
                    onTap: () async {
                      await ref.read(authControllerProvider).logout();
                      if (mounted) context.go('/login');
                    },
                    customIconColor: Colors.red.shade400,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}