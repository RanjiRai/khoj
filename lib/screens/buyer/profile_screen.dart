import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../../widgets/user_avatar.dart';
import '../../core/tx.dart';

Future<void> confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(context.trNow('logOutQ')),
      content: Text(context.trNow('logOutSub')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(context.trNow('cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(context.trNow('logOut'), style: TextStyle(color: K.error)),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    await context.read<AuthController>().signOut();
    if (context.mounted) context.go('/login');
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AuthController>().profile;
    final app = context.watch<AppState>();
    Widget row(IconData icon, String title, {String? value, VoidCallback? onTap, Widget? trailing}) => ListTile(
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: K.crimson, size: 19),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: value == null ? null : Text(value, style: T.small),
          trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right, color: K.muted2)),
          onTap: onTap,
        );

    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('navProfile'), showBack: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        KCard(
          onTap: () => context.push('/account/edit'),
          child: Row(children: [
            Stack(clipBehavior: Clip.none, children: [
              UserAvatar(p, size: 64),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: K.inkBg, shape: BoxShape.circle, border: Border.all(color: K.surface, width: 2)),
                  child: const Icon(Icons.photo_camera_outlined, size: 13, color: K.white),
                ),
              ),
            ]),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p?.name ?? '', style: T.h2),
                Text(p?.email ?? '', style: T.small),
                if ((p?.phone ?? '').isNotEmpty) Text('+977 ${p!.phone}', style: T.small),
                const SizedBox(height: 4),
                Text(tx('Edit profile'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800, fontSize: 14)),
              ]),
            ),
            Pill(context.tr('buyer'), bg: K.crimsonSoft, fg: K.crimson),
          ]),
        ),
        const SizedBox(height: 14),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            row(Icons.chat_bubble_outline, context.tr('myEnquiries'), onTap: () => context.go('/enquiries')),
            row(Icons.favorite_border, tx('Saved'), onTap: () => context.go('/saved')),
            row(Icons.history, tx('Recently viewed'),
                value: app.recentViews.isEmpty ? null : '${app.recentViews.length} ${tx('materials')}',
                onTap: () => context.push('/recent')),
            row(Icons.home_work_outlined, tx('Saved addresses'), onTap: () => context.push('/account/addresses')),
            row(Icons.storefront_outlined, context.tr('findSuppliers'), onTap: () => context.push('/suppliers')),
          ]),
        ),
        const SizedBox(height: 14),
        KCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            row(Icons.location_on_outlined, context.tr('deliveryLocation'),
                value: app.placeLabel(), onTap: () => context.push('/location?fromSettings=1')),
            row(Icons.translate, context.tr('language'), value: app.isNepali ? 'नेपाली' : 'English', trailing: const LangPill()),
            row(Icons.notifications_none, context.tr('notifications'), onTap: () => context.push('/notifications')),
            row(Icons.settings_outlined, tx('Settings'), onTap: () => context.push('/settings')),
            row(Icons.support_agent, tx('Help & support'), onTap: () => context.push('/info/help')),
          ]),
        ),
        const SizedBox(height: 18),
        KButton(label: context.tr('logOut'), icon: Icons.logout, style: KButtonStyle.outline, onPressed: () => confirmLogout(context)),
        const SizedBox(height: 10),
        Text('Khoj 1.0', textAlign: TextAlign.center, style: T.tiny),
      ]),
    );
  }
}

/// Shown for parts that arrive in later stages (supplier portal, admin web).
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.message, this.showLogout = false});
  final String title;
  final String message;
  final bool showLogout;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: K.cream,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Align(
                alignment: Alignment.centerLeft,
                child: KBackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/login')),
              ),
              const Spacer(),
              const KhojLogo(size: 72, radius: 22),
              const SizedBox(height: 18),
              Text(title, style: T.h1, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(message, style: T.body, textAlign: TextAlign.center),
              const Spacer(),
              if (showLogout)
                KButton(label: context.tr('logOut'), style: KButtonStyle.outline, onPressed: () => confirmLogout(context))
              else
                KButton(label: context.tr('backToLogin'), style: KButtonStyle.dark, onPressed: () => context.go('/login')),
            ]),
          ),
        ),
      );
}
