import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';

/// Buyer bottom navigation: Home · Categories · Enquiries · Saved · Profile.
class BuyerShell extends StatelessWidget {
  const BuyerShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthController>().user?.uid;
    return Scaffold(
      body: shell,
      bottomNavigationBar: StreamBuilder<List<Enquiry>>(
        stream: uid == null ? const Stream.empty() : Db.instance.myEnquiries(uid),
        builder: (context, snap) {
          final replies = (snap.data ?? const <Enquiry>[]).where((e) => e.status == EnquiryStatus.replied).length;
          return NavigationBar(
            backgroundColor: K.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: K.crimsonSoft,
            height: 68,
            selectedIndex: shell.currentIndex,
            onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: K.crimson),
                label: context.tr('navHome'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded, color: K.crimson),
                label: context.tr('navCategories'),
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: replies > 0,
                  label: Text('$replies'),
                  backgroundColor: K.ochre,
                  child: const Icon(Icons.chat_bubble_outline),
                ),
                selectedIcon: Icon(Icons.chat_bubble, color: K.crimson),
                label: context.tr('navEnquiries'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.favorite_border),
                selectedIcon: Icon(Icons.favorite, color: K.crimson),
                label: context.tr('navSaved'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: K.crimson),
                label: context.tr('navProfile'),
              ),
            ],
          );
        },
      ),
    );
  }
}
