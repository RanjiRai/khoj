import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'admin_shell.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Future<AdminCounts> _counts = AdminDb.instance.counts();

  @override
  Widget build(BuildContext context) {
    final name = (context.watch<AuthController>().profile?.name ?? 'Admin').split(' ').first;
    final f = NumberFormat.decimalPattern('en_IN');
    return AdminPage(
      crumb: 'Dashboard',
      title: 'Marketplace overview',
      actions: [
        AdminButton('Refresh', icon: Icons.refresh, outlined: true, onPressed: () => setState(() => _counts = AdminDb.instance.counts())),
      ],
      children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Namaste, $name', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: K.ink)),
              Text('Here’s what is happening across Khoj today.', style: TextStyle(fontSize: 14, color: K.muted)),
            ]),
          ),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: K.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: K.line)),
            child: Row(children: [
              Icon(Icons.schedule, size: 16, color: K.ink),
              const SizedBox(width: 6),
              Text(DateFormat('d MMM yyyy').format(DateTime.now()), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        FutureBuilder<AdminCounts>(
          future: _counts,
          builder: (context, snap) {
            if (snap.hasError) {
              return AdminPanel(child: Text(firestoreError(snap.error), style: TextStyle(color: K.error)));
            }
            final c = snap.data;
            String v(int? n) => c == null ? '–' : f.format(n);
            final tiles = [
              _Stat('Total buyers', v(c?.buyers), Icons.people_outline, K.crimsonSoft, K.crimson,
                  sub: 'Registered buyer accounts', onTap: () => context.go('/admin/users')),
              _Stat('Suppliers', v(c?.suppliers), Icons.storefront_outlined, K.ochreSoft, K.ochreText,
                  sub: c == null ? null : '${c.pendingSuppliers} awaiting verification',
                  subColor: (c?.pendingSuppliers ?? 0) > 0 ? K.ochreText : K.green,
                  onTap: () => context.go('/admin/suppliers')),
              _Stat('Materials listed', v(c?.allListings), Icons.inventory_2_outlined, K.blueSoft, K.blue,
                  sub: c == null ? null : '${c.hiddenListings} hidden by admin',
                  subColor: (c?.hiddenListings ?? 0) > 0 ? K.error : K.green,
                  onTap: () => context.go('/admin/listings')),
              _Stat('Categories', v(c?.categories), Icons.grid_view_outlined, K.greenSoft, K.green,
                  sub: 'Industries live', onTap: () => context.go('/admin/categories')),
              _Stat('Open enquiries', v(c?.openEnquiries), Icons.chat_bubble_outline, K.crimsonSoft, K.crimson,
                  sub: c == null ? null : '${c.newEnquiries} not opened yet',
                  subColor: (c?.newEnquiries ?? 0) > 0 ? K.crimson : K.green,
                  onTap: () => context.go('/admin/enquiries')),
              _Stat('Active listings', v(c?.liveListings), Icons.check, K.greenSoft, K.green,
                  sub: c == null || c.allListings == 0 ? null : '${(c.liveListings * 100 / c.allListings).toStringAsFixed(1)}% live',
                  onTap: () => context.go('/admin/listings')),
            ];
            return LayoutBuilder(builder: (context, box) {
              final perRow = (box.maxWidth / 230).floor().clamp(1, 5);
              final w = (box.maxWidth - 14 * (perRow - 1)) / perRow;
              return Wrap(spacing: 14, runSpacing: 14, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
            });
          },
        ),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, box) {
          return box.maxWidth >= 900
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Expanded(flex: 3, child: _ActivityChart()),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: _NeedsAttention(counts: _counts)),
                ])
              : Column(children: [const _ActivityChart(), const SizedBox(height: 16), _NeedsAttention(counts: _counts)]);
        }),
        const SizedBox(height: 18),
        const _RecentEnquiries(),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon, this.tileBg, this.tileFg, {this.sub, Color? subColor, this.onTap}) : _subColor = subColor;
  final String label;
  final String value;
  final IconData icon;
  final Color tileBg;
  final Color tileFg;
  final String? sub;
  final Color? _subColor;
  Color get subColor => _subColor ?? K.green;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: K.surface,
        borderRadius: K.r18,
        child: InkWell(
          borderRadius: K.r18,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(borderRadius: K.r18, border: Border.all(color: K.line)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: tileBg, borderRadius: K.r14),
                child: Icon(icon, color: tileFg, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontSize: 13, color: K.muted)),
                  Text(value, style: TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w800, color: K.ink)),
                  if (sub != null) Text(sub!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: subColor)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Bar chart of enquiries per day for the last 7 days.
class _ActivityChart extends StatelessWidget {
  const _ActivityChart();

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 6));
    return AdminPanel(
      title: 'Enquiry activity',
      subtitle: 'Last 7 days',
      child: StreamBuilder<List<Enquiry>>(
        stream: AdminDb.instance.enquiriesSince(start),
        builder: (context, snap) {
          if (snap.hasError) return Text(firestoreError(snap.error), style: TextStyle(color: K.error));
          final list = snap.data ?? const <Enquiry>[];
          final days = [for (var i = 0; i < 7; i++) start.add(Duration(days: i))];
          final counts = [
            for (final d in days)
              list.where((e) => e.createdAt != null && DateUtils.isSameDay(e.createdAt, d)).length,
          ];
          final maxV = counts.fold<int>(0, (a, b) => a > b ? a : b);
          return SizedBox(
            height: 200,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(counts[i] == 0 ? '' : '${counts[i]}', style: T.tiny.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Container(
                      width: 28,
                      height: maxV == 0 ? 4 : 4 + 140 * counts[i] / maxV,
                      decoration: BoxDecoration(
                        color: counts[i] == 0 ? K.line2 : K.crimson,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(DateFormat('EEE').format(days[i]), style: T.small),
                  ]),
                ),
            ]),
          );
        },
      ),
    );
  }
}

class _NeedsAttention extends StatelessWidget {
  const _NeedsAttention({required this.counts});
  final Future<AdminCounts> counts;

  @override
  Widget build(BuildContext context) => AdminPanel(
        title: 'Needs attention',
        subtitle: 'Pending admin actions',
        child: FutureBuilder<AdminCounts>(
          future: counts,
          builder: (context, snap) {
            final c = snap.data;
            if (c == null) return const LoadingView();
            Widget row(IconData icon, Color bg, Color fg, String title, String sub, String path) => InkWell(
                  onTap: () => context.go(path),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: KA.rowLine))),
                    child: Row(children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: bg, borderRadius: K.r12),
                        child: Icon(icon, color: fg, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          Text(sub, style: T.small),
                        ]),
                      ),
                      Icon(Icons.chevron_right, color: K.muted2),
                    ]),
                  ),
                );
            return Column(children: [
              row(Icons.storefront_outlined, K.ochreSoft, K.ochreText, '${c.pendingSuppliers} suppliers', 'Awaiting verification',
                  '/admin/suppliers?status=pending'),
              row(Icons.visibility_off_outlined, K.blueSoft, K.blue, '${c.hiddenListings} materials', 'Hidden by admin',
                  '/admin/listings?status=hidden'),
              row(Icons.warning_amber_rounded, K.crimsonSoft, K.crimson, '${c.newEnquiries} enquiries',
                  'Not opened by the supplier yet', '/admin/enquiries'),
            ]);
          },
        ),
      );
}

class _RecentEnquiries extends StatelessWidget {
  const _RecentEnquiries();

  @override
  Widget build(BuildContext context) => AdminPanel(
        title: 'Recent enquiries',
        subtitle: 'Latest buyer-to-supplier requests',
        trailing: AdminLink('View all →', onTap: () => context.go('/admin/enquiries')),
        child: StreamBuilder<List<Enquiry>>(
          stream: AdminDb.instance.recentEnquiries(),
          builder: (context, snap) {
            if (snap.hasError) return Text(firestoreError(snap.error), style: TextStyle(color: K.error));
            if (!snap.hasData) return const LoadingView();
            final list = snap.data!;
            return AdminTable(
              columns: const [
                AdminCol('Buyer', flex: 2),
                AdminCol('Request', flex: 3),
                AdminCol('Supplier', flex: 2),
                AdminCol('Status', width: 110),
                AdminCol('Time', width: 110),
              ],
              empty: 'No enquiries yet.',
              rows: [
                for (final e in list)
                  [
                    Text(e.buyerName.isEmpty ? 'Buyer' : e.buyerName, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${e.listingName} · ${e.quantity == e.quantity.roundToDouble() ? e.quantity.toInt() : e.quantity} ${e.unit}',
                        overflow: TextOverflow.ellipsis),
                    Text(e.supplierName, overflow: TextOverflow.ellipsis),
                    enquiryTag(e.status),
                    Text(timeAgo(e.createdAt), style: T.small),
                  ],
              ],
            );
          },
        ),
      );
}

/// Enquiry status tag in admin colours (Sent · Viewed · Responded · Closed).
Widget enquiryTag(EnquiryStatus s) => switch (s) {
      EnquiryStatus.sent => const AdminTag('Sent', TagKind.grey),
      EnquiryStatus.opened => const AdminTag('Viewed', TagKind.blue),
      EnquiryStatus.replied => const AdminTag('Responded', TagKind.gold),
      EnquiryStatus.closed => const AdminTag('Closed', TagKind.grey),
    };
