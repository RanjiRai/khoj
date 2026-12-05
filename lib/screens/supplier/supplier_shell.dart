import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../buyer/profile_screen.dart' show confirmLogout;

/// The supplier's id (suppliers/{id}) for the signed-in account.
String mySupplierId(BuildContext context, {bool listen = true}) {
  final auth = listen ? context.watch<AuthController>() : context.read<AuthController>();
  return auth.profile?.supplierId ?? auth.user?.uid ?? '';
}

/// Bottom tabs of the supplier portal: Dashboard · Listings · Enquiries · Business.
class SupplierShell extends StatelessWidget {
  const SupplierShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final sid = mySupplierId(context);
    return Scaffold(
      body: shell,
      bottomNavigationBar: StreamBuilder<List<Enquiry>>(
        stream: sid.isEmpty ? const Stream.empty() : Db.instance.supplierEnquiries(sid),
        builder: (context, snap) {
          final fresh = (snap.data ?? const <Enquiry>[]).where((e) => e.status == EnquiryStatus.sent).length;
          return NavigationBar(
            backgroundColor: K.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: K.crimsonSoft,
            height: 68,
            selectedIndex: shell.currentIndex,
            onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard, color: K.crimson),
                label: tx('Dashboard'),
              ),
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2, color: K.crimson),
                label: tx('Listings'),
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: fresh > 0,
                  label: Text('$fresh'),
                  backgroundColor: K.crimson,
                  child: const Icon(Icons.chat_bubble_outline),
                ),
                selectedIcon: Icon(Icons.chat_bubble, color: K.crimson),
                label: tx('Enquiries'),
              ),
              NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront, color: K.crimson),
                label: tx('Business'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Temporary tab body for parts built in the next steps of Stage 2.
class SupplierTabSoon extends StatelessWidget {
  const SupplierTabSoon({super.key, required this.title, required this.icon, required this.message, this.showLogout = false});
  final String title;
  final IconData icon;
  final String message;
  final bool showLogout;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: K.cream,
        appBar: KAppBar(title: title, showBack: false),
        body: Column(children: [
          Expanded(child: MessageView(icon: icon, title: tx('Coming in the next step'), message: message)),
          if (showLogout)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: KButton(
                label: context.tr('logOut'),
                icon: Icons.logout,
                style: KButtonStyle.outline,
                onPressed: () => confirmLogout(context),
              ),
            ),
        ]),
      );
}
