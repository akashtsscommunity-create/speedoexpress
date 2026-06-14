import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/auth/auth_controller.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/dashboard/home_screen.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/profile/edit_profile_screen.dart';
import '../screens/kyc/kyc_submission_screen.dart';
import '../screens/fleet/fleet_partner_application_screen.dart';
import '../screens/chat/booking_chat_screen.dart';
import '../screens/wallet/wallet_screen.dart';
import '../screens/wallet/refer_earn_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/express/booking_tracking_screen.dart';
import '../services/speedo_api_client.dart';
import '../services/booking_tracking_service.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.read(authControllerProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final loggedIn = auth.isLoggedIn;
      final location = state.matchedLocation;

      final isSplash = location == '/splash';
      final isAuth = location == '/login' || location == '/register';

      if (isSplash) return null;

      if (!loggedIn) {
        return isAuth ? null : '/login';
      }

      if (loggedIn && isAuth) {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/contacts',
        builder: (context, state) => const Scaffold(body: Center(child: Text('Contacts'))),
      ),
      GoRoute(
        path: '/campaignlist',
        builder: (context, state) => const Scaffold(body: Center(child: Text('Campaign List'))),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/kyc',
        builder: (context, state) => const KycSubmissionScreen(),
      ),
      GoRoute(
        path: '/fleet/apply',
        builder: (context, state) => const FleetPartnerApplicationScreen(),
      ),
      GoRoute(
        path: '/chat/:bookingId',
        builder: (context, state) {
          final bookingId = state.pathParameters['bookingId']!;
          return BookingChatScreen(bookingId: bookingId);
        },
      ),
      GoRoute(
        path: '/wallet',
        builder: (context, state) => const WalletScreen(),
      ),
      GoRoute(
        path: '/refer',
        builder: (context, state) => const ReferEarnScreen(),
      ),
      GoRoute(
        path: '/tracking',
        builder: (context, state) => Consumer(
          builder: (context, ref, child) {
            return BookingTrackingScreen(
              apiClient: ref.watch(speedoApiClientProvider),
              trackingService: ref.watch(bookingTrackingServiceProvider),
            );
          },
        ),
      ),
    ],
  );
});
