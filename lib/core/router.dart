import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../services/account_db.dart' show Address;
import '../screens/admin/admin_categories.dart';
import '../screens/admin/admin_dashboard.dart';
import '../screens/admin/admin_enquiries.dart';
import '../screens/admin/admin_listings.dart';
import '../screens/admin/admin_login_screen.dart';
import '../screens/admin/admin_profile.dart';
import '../screens/admin/admin_reports.dart';
import '../screens/admin/admin_settings.dart';
import '../screens/admin/admin_shell.dart';
import '../screens/admin/admin_suppliers.dart';
import '../screens/admin/admin_users.dart';
import '../screens/account/account_screens.dart';
import '../screens/account/addresses_screens.dart';
import '../screens/account/settings_screens.dart';
import '../screens/auth/forgot_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/buyer/buyer_shell.dart';
import '../screens/buyer/categories_screen.dart';
import '../screens/buyer/enquiry_screens.dart';
import '../screens/buyer/home_screen.dart';
import '../screens/buyer/listing_screen.dart';
import '../screens/buyer/location_screen.dart';
import '../screens/buyer/material_suppliers_screen.dart';
import '../screens/buyer/profile_screen.dart';
import '../screens/buyer/recent_screen.dart';
import '../screens/buyer/saved_screen.dart';
import '../screens/buyer/search_screen.dart';
import '../screens/common/info_screens.dart';
import '../screens/common/notifications_screen.dart';
import '../screens/buyer/supplier_screen.dart';
import '../screens/start/onboarding_screen.dart';
import '../screens/supplier/business_screen.dart';
import '../screens/supplier/dashboard_screen.dart';
import '../screens/supplier/documents.dart';
import '../screens/supplier/enquiries_screen.dart';
import '../screens/supplier/listing_form_screen.dart';
import '../screens/supplier/listing_published_screen.dart';
import '../screens/supplier/listings_screen.dart';
import '../screens/supplier/supplier_shell.dart';
import '../screens/supplier/supplier_signup_screen.dart';
import '../screens/supplier/verification_screen.dart';
import '../screens/start/splash_screen.dart';
import '../screens/start/welcome_screen.dart';
import '../services/auth_service.dart';
import 'app_state.dart';

/// Where a signed-in person should land, based on their role.
String homeRouteFor(AuthController auth, AppState app) {
  if (!auth.signedIn || auth.profile == null) return '/login';
  return switch (auth.profile!.role) {
    Role.supplier => '/sp/home',
    Role.admin => '/admin',
    Role.buyer => app.place == null ? '/location' : '/home',
  };
}

const _publicPaths = {
  '/splash', '/welcome', '/onboarding', '/login', '/signup', '/forgot', '/supplier-signup', '/admin-login',
  '/info/help', '/info/about', '/info/privacy', '/info/terms',
};

/// On the web, Khoj is the admin portal: visitors who are not signed in go to the admin log-in.
const _webToAdminLogin = {'/splash', '/welcome', '/onboarding', '/login', '/signup', '/supplier-signup'};

final _rootKey = GlobalKey<NavigatorState>();

GoRouter buildRouter(AuthController auth) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.matchedLocation;
      if (!auth.ready) return null;
      final isPublic = _publicPaths.contains(path);
      final role = auth.profile?.role;
      // On the web, Khoj is the admin portal only: buyer start pages never show there.
      if (kIsWeb && _webToAdminLogin.contains(path)) {
        return auth.signedIn && role == Role.admin ? '/admin' : '/admin-login';
      }
      if (!auth.signedIn) {
        if (kIsWeb && _webToAdminLogin.contains(path)) return '/admin-login';
        if (!isPublic) return kIsWeb ? '/admin-login' : '/login';
        return null;
      }
      // Each role stays inside its own area:
      //   buyers -> buyer app, suppliers -> /sp..., admins -> /admin...
      final inSupplierArea = path == '/sp' || path.startsWith('/sp/');
      final inAdminArea = path == '/admin' || path.startsWith('/admin/');
      if (role == Role.admin && path == '/admin-login') return '/admin';
      if (kIsWeb && role != null && role != Role.admin && !isPublic) return '/admin-login';
      // Shared pages every role may open (notifications, help & legal).
      if (path == '/notifications' || path.startsWith('/info/')) return null;
      // Account pages buyers and suppliers both use.
      if (role != Role.admin && const ['/account/password', '/settings/notifications', '/support'].contains(path)) return null;
      if (role != null && !isPublic) {
        if (role == Role.supplier && !inSupplierArea) return '/sp/home';
        if (role == Role.admin && !inAdminArea) return '/admin';
        if (role == Role.buyer && (inSupplierArea || inAdminArea)) return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(
        path: '/login',
        builder: (_, s) => LoginScreen(
          initialRole: s.uri.queryParameters['role'] == 'supplier' ? Role.supplier : Role.buyer,
        ),
      ),
      GoRoute(path: '/signup', builder: (_, __) => const SignupScreen()),
      GoRoute(path: '/forgot', builder: (_, __) => const ForgotScreen()),
      GoRoute(path: '/supplier-signup', builder: (_, __) => const SupplierSignupScreen()),
      GoRoute(
        path: '/location',
        builder: (_, s) => LocationScreen(fromSettings: s.uri.queryParameters['fromSettings'] == '1'),
      ),

      // ---------------- buyer app with bottom navigation
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => BuyerShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/categories', builder: (_, __) => const CategoriesScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/enquiries', builder: (_, __) => const MyEnquiriesScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/saved', builder: (_, __) => const SavedScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen())]),
        ],
      ),

      // ---------------- full-screen buyer pages
      GoRoute(path: '/search', builder: (_, s) => SearchScreen(initialQuery: s.uri.queryParameters['q'])),
      GoRoute(path: '/category/:id', builder: (_, s) => CategoryScreen(categoryId: s.pathParameters['id']!)),
      GoRoute(path: '/suppliers', builder: (_, __) => const SuppliersScreen()),
      GoRoute(path: '/supplier/:id', builder: (_, s) => SupplierScreen(supplierId: s.pathParameters['id']!)),
      GoRoute(path: '/listing/:id', builder: (_, s) => ListingScreen(listingId: s.pathParameters['id']!)),
      GoRoute(path: '/material/:key', builder: (_, s) => MaterialSuppliersScreen(materialKey: s.pathParameters['key']!)),
      GoRoute(path: '/enquire/:id', builder: (_, s) => EnquiryFormScreen(listingId: s.pathParameters['id']!)),
      GoRoute(path: '/enquiry-sent/:id', builder: (_, s) => EnquirySentScreen(enquiryId: s.pathParameters['id']!)),
      GoRoute(path: '/enquiry/:id', builder: (_, s) => EnquiryDetailScreen(enquiryId: s.pathParameters['id']!)),

      // ---------------- shared: notifications, help & legal
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
      GoRoute(path: '/info/help', builder: (_, __) => const HelpScreen()),
      GoRoute(path: '/info/about', builder: (_, __) => const AboutScreen()),
      GoRoute(path: '/info/privacy', builder: (_, __) => const LegalScreen(kind: 'privacy')),
      GoRoute(path: '/info/terms', builder: (_, __) => const LegalScreen(kind: 'terms')),
      GoRoute(path: '/account/password', builder: (_, __) => const ChangePasswordScreen()),
      GoRoute(path: '/settings/notifications', builder: (_, __) => const NotificationPrefsScreen()),
      GoRoute(path: '/support', builder: (_, __) => const ContactSupportScreen()),
      // ---------------- buyer account
      GoRoute(path: '/account/edit', builder: (_, __) => const EditProfileScreen()),
      GoRoute(path: '/account/settings', builder: (_, __) => const AccountSettingsScreen()),
      GoRoute(path: '/account/addresses', builder: (_, __) => const AddressesScreen()),
      GoRoute(path: '/account/addresses/new', builder: (_, __) => const AddressFormScreen()),
      GoRoute(
        path: '/account/addresses/:id',
        builder: (_, st) => AddressFormScreen(address: st.extra is Address ? st.extra as Address : null),
      ),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
      GoRoute(path: '/recent', builder: (_, __) => const RecentlyViewedScreen()),

      // ---------------- supplier portal (/sp...)
      GoRoute(path: '/sp', redirect: (_, __) => '/sp/home'),
      GoRoute(path: '/sp/verification', builder: (_, __) => const VerificationScreen()),
      GoRoute(path: '/sp/listing/new', builder: (_, __) => const ListingFormScreen()),
      GoRoute(
        path: '/sp/listing/:id/published',
        builder: (_, s) => ListingPublishedScreen(listingId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/sp/listing/:id', builder: (_, s) => ListingFormScreen(listingId: s.pathParameters['id'])),
      GoRoute(
        path: '/sp/enquiry/:id/reply',
        builder: (_, s) => SupplierReplyScreen(enquiryId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/sp/enquiry/:id',
        builder: (_, s) => SupplierEnquiryDetailScreen(enquiryId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/sp/profile/edit', builder: (_, __) => const SupplierEditProfileScreen()),
      GoRoute(path: '/sp/documents', builder: (_, __) => const SupplierDocumentsScreen()),
      GoRoute(path: '/sp/reviews', builder: (_, __) => const SupplierReviewsScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => SupplierShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/sp/home', builder: (_, __) => const SupplierDashboardScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/sp/listings', builder: (_, __) => const SupplierListingsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/sp/enquiries', builder: (_, __) => const SupplierEnquiriesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/sp/profile', builder: (_, __) => const SupplierBusinessScreen()),
          ]),
        ],
      ),

      // ---------------- admin portal (web)
      GoRoute(path: '/admin-login', builder: (_, __) => const AdminLoginScreen()),
      ShellRoute(
        builder: (_, state, child) => AdminShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/admin', builder: (_, __) => const AdminDashboardScreen()),
          GoRoute(
            path: '/admin/suppliers',
            builder: (_, s) => AdminSuppliersScreen(
              key: ValueKey(s.uri.queryParameters['status']),
              initialStatus: s.uri.queryParameters['status'],
            ),
          ),
          GoRoute(
            path: '/admin/suppliers/:id',
            builder: (_, s) => AdminSupplierReviewScreen(supplierId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/admin/listings',
            builder: (_, s) => AdminListingsScreen(
              key: ValueKey(s.uri.queryParameters['status']),
              initialStatus: s.uri.queryParameters['status'],
            ),
          ),
          GoRoute(path: '/admin/categories', builder: (_, __) => const AdminCategoriesScreen()),
          GoRoute(path: '/admin/users', builder: (_, __) => const AdminUsersScreen()),
          GoRoute(path: '/admin/enquiries', builder: (_, __) => const AdminEnquiriesScreen()),
          GoRoute(path: '/admin/profile', builder: (_, __) => const AdminProfileScreen()),
          GoRoute(path: '/admin/reports', builder: (_, __) => const AdminReportsScreen()),
          GoRoute(path: '/admin/settings', builder: (_, __) => const AdminSettingsScreen()),
        ],
      ),
    ],
    errorBuilder: (context, state) => ComingSoonScreen(
      title: 'Page not found',
      message: 'This page does not exist: ${state.uri}',
    ),
  );
}
