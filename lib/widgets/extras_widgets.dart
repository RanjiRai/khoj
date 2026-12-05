import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';

import '../core/theme.dart';
import '../services/extras_db.dart';
import 'common.dart';

/// ♡ button that saves a material ('listing') or supplier ('supplier').
class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.type, required this.refId, this.onDark = false, this.size = 22});
  final String type;
  final String refId;

  /// White circle background, for use on photos / dark headers.
  final bool onDark;
  final double size;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: ExtrasDb.instance.isSaved(type, refId),
        builder: (context, snap) {
          final saved = snap.data ?? false;
          final icon = Icon(
            saved ? Icons.favorite : Icons.favorite_border,
            color: saved ? K.crimson : (onDark ? const Color(0xFF2A1E17) : K.muted),
            size: size,
          );
          return IconButton(
            tooltip: saved ? context.tr('remove') : context.tr('save'),
            style: onDark ? IconButton.styleFrom(backgroundColor: K.white) : null,
            icon: icon,
            onPressed: () async {
              try {
                await ExtrasDb.instance.setSaved(type, refId, !saved);
                if (context.mounted) context.toast(context.trNow(saved ? 'savedRemoved' : 'savedAdded'));
              } catch (e) {
                if (context.mounted) context.toast(firestoreError(e), error: true);
              }
            },
          );
        },
      );
}

/// 🔔 with a red unread count. Opens the notifications list.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, this.color, this.path = '/notifications'});
  final Color? color;
  final String path;

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: ExtrasDb.instance.unreadCount(),
        builder: (context, snap) {
          final n = snap.data ?? 0;
          return IconButton(
            tooltip: context.tr('notifications'),
            onPressed: () => context.push(path),
            icon: Badge(
              isLabelVisible: n > 0,
              label: Text(n > 9 ? '9+' : '$n'),
              backgroundColor: K.crimson,
              child: Icon(n > 0 ? Icons.notifications : Icons.notifications_none, color: color ?? K.ink),
            ),
          );
        },
      );
}

/// Label for the current theme setting ("System" / "Light" / "Dark").
String themeLabel(BuildContext context) => context.tr(switch (context.watch<AppState>().themeMode) {
      'light' => 'themeLight',
      'dark' => 'themeDark',
      _ => 'themeSystem',
    });

/// Bottom sheet: System · Light · Dark.
Future<void> showThemePicker(BuildContext context) async {
  final app = context.read<AppState>();
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (s) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text(context.trNow('theme'), style: T.h2)),
        ),
        for (final (v, key, icon) in [
          ('system', 'themeSystem', Icons.brightness_auto_outlined),
          ('light', 'themeLight', Icons.light_mode_outlined),
          ('dark', 'themeDark', Icons.dark_mode_outlined),
        ])
          ListTile(
            leading: Icon(icon, color: K.crimson),
            title: Text(context.trNow(key), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: v == 'system' ? Text(context.trNow('themeSystemSub'), style: T.small) : null,
            trailing: app.themeMode == v ? Icon(Icons.check_circle, color: K.crimson) : null,
            onTap: () => Navigator.pop(s, v),
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (picked != null) await app.setThemeMode(picked);
}
