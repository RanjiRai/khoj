import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../services/extras_db.dart';
import '../../widgets/common.dart';

/// In-app notifications for buyers and suppliers.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  (IconData, Color, Color) _look(String type) => switch (type) {
        'enquiry' => (Icons.chat_bubble_outline, K.crimsonSoft, K.crimson),
        'review' => (Icons.star_rounded, K.ochreSoft, K.ochre),
        'reply' => (Icons.request_quote_outlined, K.greenSoft, K.green),
        'verified' => (Icons.verified_outlined, K.greenSoft, K.green),
        'restored' => (Icons.visibility_outlined, K.greenSoft, K.green),
        'hidden' => (Icons.visibility_off_outlined, K.errorSoft, K.error),
        'suspended' => (Icons.block, K.errorSoft, K.error),
        _ => (Icons.notifications_none, K.ochreSoft, K.ochreText),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(
        title: context.tr('notifications'),
        actions: [
          TextButton(
            onPressed: () => ExtrasDb.instance.markAllRead(),
            child: Text(context.tr('markAllRead'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: ExtrasDb.instance.myNotifications(),
        builder: (context, snap) {
          if (snap.hasError) return MessageView(icon: Icons.cloud_off, title: firestoreError(snap.error));
          if (!snap.hasData) return const LoadingView();
          final list = snap.data!;
          if (list.isEmpty) {
            return MessageView(
              icon: Icons.notifications_none,
              title: context.tr('noNotifications'),
              message: context.tr('noNotificationsSub'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final n = list[i];
              final (icon, bg, fg) = _look(n.type);
              return Dismissible(
                key: ValueKey(n.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r16),
                  child: Icon(Icons.delete_outline, color: K.error),
                ),
                onDismissed: (_) => ExtrasDb.instance.deleteNotification(n.id),
                child: Material(
                  color: n.read ? K.surface : K.surface2,
                  borderRadius: K.r16,
                  child: InkWell(
                    borderRadius: K.r16,
                    onTap: () {
                      if (!n.read) ExtrasDb.instance.markRead(n.id);
                      if (n.link.isNotEmpty) context.push(n.link);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: K.r16,
                        border: Border.all(color: n.read ? K.line : K.crimson.withValues(alpha: 0.35)),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: bg, borderRadius: K.r12),
                          child: Icon(icon, color: fg, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n.title,
                                style: TextStyle(fontSize: 15, fontWeight: n.read ? FontWeight.w700 : FontWeight.w800, color: K.ink)),
                            const SizedBox(height: 2),
                            Text(n.body, style: T.small.copyWith(height: 1.35), maxLines: 3, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 4),
                            Text(timeAgo(n.createdAt), style: T.tiny),
                          ]),
                        ),
                        if (!n.read)
                          Container(
                            margin: const EdgeInsets.only(top: 6, left: 6),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(color: K.crimson, shape: BoxShape.circle),
                          ),
                      ]),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
