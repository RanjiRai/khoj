import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../widgets/common.dart';
import 'admin_shell.dart';

/// Reports: growth, popular categories and the most active suppliers — all from live data.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  int _months = 6;

  static const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final db = AdminDb.instance;
    return StreamBuilder<List<AppUser>>(
      stream: db.allUsers(),
      builder: (context, uSnap) => StreamBuilder<List<Supplier>>(
        stream: db.allSuppliers(),
        builder: (context, sSnap) => StreamBuilder<List<Listing>>(
          stream: db.allListings(),
          builder: (context, lSnap) => StreamBuilder<List<Enquiry>>(
            stream: db.allEnquiries(),
            builder: (context, eSnap) => StreamBuilder<List<MatCategory>>(
              stream: db.allCategories(),
              builder: (context, cSnap) {
                final err = uSnap.error ?? sSnap.error ?? lSnap.error ?? eSnap.error ?? cSnap.error;
                if (err != null) {
                  return AdminPage(crumb: 'Reports', title: 'Reports', children: [AdminPanel(child: Text(firestoreError(err)))]);
                }
                if (!uSnap.hasData || !sSnap.hasData || !lSnap.hasData || !eSnap.hasData) return const LoadingView();
                return _build(context, uSnap.data!, sSnap.data!, lSnap.data!, eSnap.data!, cSnap.data ?? const []);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, List<AppUser> users, List<Supplier> suppliers, List<Listing> listings,
      List<Enquiry> enquiries, List<MatCategory> cats) {
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);
    final lastMonth = DateTime(now.year, now.month - 1);
    bool inRange(DateTime? d, DateTime from, DateTime to) => d != null && !d.isBefore(from) && d.isBefore(to);

    final buyers = users.where((u) => u.role == Role.buyer).toList();
    final newBuyers = buyers.where((u) => inRange(u.createdAt, thisMonth, DateTime(now.year, now.month + 1))).length;
    final prevBuyers = buyers.where((u) => inRange(u.createdAt, lastMonth, thisMonth)).length;
    final buyerChange = prevBuyers == 0 ? null : ((newBuyers - prevBuyers) / prevBuyers * 100);
    final newSuppliers = suppliers.where((s) => inRange(s.createdAt, thisMonth, DateTime(now.year, now.month + 1))).length;
    final pending = suppliers.where((s) => s.verification == 'pending').length;
    final monthEnquiries = enquiries.where((e) => inRange(e.createdAt, thisMonth, DateTime(now.year, now.month + 1))).length;
    final replied = enquiries.where((e) => e.repliedAt != null).length;
    final replyRate = enquiries.isEmpty ? 0 : (replied / enquiries.length * 100).round();
    final accepted = enquiries.where((e) => e.accepted).length;

    // ---- growth per month
    final months = [for (var i = _months - 1; i >= 0; i--) DateTime(now.year, now.month - i)];
    final growth = [
      for (final m in months)
        (
          _monthNames[m.month - 1],
          buyers.where((u) => inRange(u.createdAt, m, DateTime(m.year, m.month + 1))).length,
          enquiries.where((e) => inRange(e.createdAt, m, DateTime(m.year, m.month + 1))).length,
        ),
    ];

    // ---- popular categories by enquiry volume
    final catOfListing = {for (final l in listings) l.id: l.categoryId};
    final catName = {for (final c in cats) c.id: c.nameEn};
    final byCat = <String, int>{};
    for (final e in enquiries) {
      final c = catOfListing[e.listingId];
      if (c != null) byCat[c] = (byCat[c] ?? 0) + 1;
    }
    final catTotal = byCat.values.fold<int>(0, (a, b) => a + b);
    final topCats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // ---- most active suppliers
    final stats = <String, (int, int)>{}; // supplierId -> (enquiries, replied)
    for (final e in enquiries) {
      final s = stats[e.supplierId] ?? (0, 0);
      stats[e.supplierId] = (s.$1 + 1, s.$2 + (e.repliedAt != null ? 1 : 0));
    }
    final liveListings = <String, int>{};
    for (final l in listings.where((l) => l.isLive)) {
      liveListings[l.supplierId] = (liveListings[l.supplierId] ?? 0) + 1;
    }
    final active = suppliers.where((s) => (stats[s.id]?.$1 ?? 0) > 0 || (liveListings[s.id] ?? 0) > 0).toList()
      ..sort((a, b) {
        final ra = stats[a.id]?.$2 ?? 0, rb = stats[b.id]?.$2 ?? 0;
        if (rb != ra) return rb.compareTo(ra);
        return (liveListings[b.id] ?? 0).compareTo(liveListings[a.id] ?? 0);
      });
    final top = active.take(10).toList();

    String csv() {
      final b = StringBuffer()
        ..writeln('Khoj report,${now.toIso8601String().substring(0, 10)}')
        ..writeln('New buyers this month,$newBuyers')
        ..writeln('New suppliers this month,$newSuppliers')
        ..writeln('Suppliers pending verification,$pending')
        ..writeln('Enquiries this month,$monthEnquiries')
        ..writeln('Enquiries total,${enquiries.length}')
        ..writeln('Reply rate %,$replyRate')
        ..writeln('Quotes accepted,$accepted')
        ..writeln()
        ..writeln('Month,New buyers,Enquiries');
      for (final g in growth) {
        b.writeln('${g.$1},${g.$2},${g.$3}');
      }
      b
        ..writeln()
        ..writeln('Category,Enquiries');
      for (final c in topCats) {
        b.writeln('"${catName[c.key] ?? c.key}",${c.value}');
      }
      b
        ..writeln()
        ..writeln('Supplier,City,Enquiries,Replied,Live listings,Status');
      for (final s in top) {
        final st = stats[s.id] ?? (0, 0);
        b.writeln('"${s.name}","${s.city}",${st.$1},${st.$2},${liveListings[s.id] ?? 0},${s.verification}');
      }
      return b.toString();
    }

    final maxBar = growth.fold<int>(1, (m, g) => [m, g.$2, g.$3].reduce((a, b) => a > b ? a : b));

    return AdminPage(
      crumb: 'Reports',
      title: 'Reports',
      actions: [
        AdminButton('Export report', icon: Icons.download_outlined, outlined: true, onPressed: () async {
          await Clipboard.setData(ClipboardData(text: csv()));
          if (context.mounted) context.toast('Report copied as CSV. Paste it into Excel or Google Sheets.');
        }),
      ],
      children: [
        Text('Performance reports', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: K.ink)),
        Text('Marketplace growth and sourcing behaviour, from live data.', style: T.small),
        const SizedBox(height: 14),
        Wrap(spacing: 14, runSpacing: 14, children: [
          _Kpi(
            icon: Icons.people_outline,
            bg: K.crimsonSoft,
            fg: K.crimson,
            label: 'New buyers (this month)',
            value: '+$newBuyers',
            note: buyerChange == null ? '${buyers.length} buyers in total' : '${buyerChange >= 0 ? '+' : ''}${buyerChange.toStringAsFixed(1)}% vs last month',
          ),
          _Kpi(
            icon: Icons.storefront_outlined,
            bg: K.ochreSoft,
            fg: K.ochreText,
            label: 'New suppliers (this month)',
            value: '+$newSuppliers',
            note: '$pending pending verification',
          ),
          _Kpi(
            icon: Icons.chat_bubble_outline,
            bg: K.blueSoft,
            fg: K.blue,
            label: 'Enquiries (this month)',
            value: '$monthEnquiries',
            note: '$replyRate% got a reply · $accepted accepted',
          ),
        ]),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final chart = AdminPanel(
            title: 'Marketplace growth',
            subtitle: 'New buyers and enquiries per month',
            trailing: DropdownButton<int>(
              value: _months,
              underline: const SizedBox.shrink(),
              style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800, fontSize: 14),
              items: const [
                DropdownMenuItem(value: 3, child: Text('Last 3 months')),
                DropdownMenuItem(value: 6, child: Text('Last 6 months')),
                DropdownMenuItem(value: 12, child: Text('Last 12 months')),
              ],
              onChanged: (v) => setState(() => _months = v ?? 6),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _Legend(K.crimson, 'New buyers'),
                const SizedBox(width: 16),
                _Legend(K.ochre, 'Enquiries'),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final g in growth)
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          _Bar(value: g.$2, max: maxBar, color: K.crimson),
                          const SizedBox(width: 4),
                          _Bar(value: g.$3, max: maxBar, color: K.ochre),
                        ]),
                        const SizedBox(height: 6),
                        Text(g.$1, style: T.tiny),
                      ]),
                    ),
                ]),
              ),
            ]),
          );
          final popular = AdminPanel(
            title: 'Popular categories',
            subtitle: 'By enquiry volume',
            child: topCats.isEmpty
                ? Text('No enquiries yet.', style: T.body)
                : Column(children: [
                    for (var i = 0; i < topCats.length && i < 6; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: K.line))),
                        child: Row(children: [
                          SizedBox(width: 20, child: Text('${i + 1}', style: T.small)),
                          Expanded(
                            child: Text(catName[topCats[i].key] ?? topCats[i].key,
                                style: TextStyle(fontWeight: FontWeight.w800, color: K.ink)),
                          ),
                          SizedBox(
                            width: 90,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: catTotal == 0 ? 0 : topCats[i].value / catTotal,
                                minHeight: 6,
                                color: K.crimson,
                                backgroundColor: K.chipBg,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Text('${(topCats[i].value / catTotal * 100).round()}%', textAlign: TextAlign.right, style: T.small),
                          ),
                        ]),
                      ),
                  ]),
          );
          return box.maxWidth >= 920
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 2, child: chart),
                  const SizedBox(width: 14),
                  Expanded(child: popular),
                ])
              : Column(children: [chart, const SizedBox(height: 14), popular]);
        }),
        const SizedBox(height: 14),
        AdminPanel(
          title: 'Most active suppliers',
          subtitle: 'Ranked by replies to buyers, then live listings',
          child: AdminTable(
            columns: const [
              AdminCol('Supplier', flex: 3),
              AdminCol('Location'),
              AdminCol('Enquiries'),
              AdminCol('Reply rate'),
              AdminCol('Live listings'),
              AdminCol('Status'),
              AdminCol('', width: 70, alignEnd: true),
            ],
            empty: 'No supplier activity yet.',
            onTap: (i) => context.go('/admin/suppliers/${top[i].id}'),
            rows: [
              for (final s in top)
                [
                  Text(s.name, style: TextStyle(fontWeight: FontWeight.w800, color: K.ink), overflow: TextOverflow.ellipsis),
                  Text(s.city.isEmpty ? '—' : s.city, style: T.body),
                  Text('${stats[s.id]?.$1 ?? 0}', style: T.body),
                  Text(
                    (stats[s.id]?.$1 ?? 0) == 0 ? '—' : '${((stats[s.id]!.$2) / stats[s.id]!.$1 * 100).round()}%',
                    style: T.body,
                  ),
                  Text('${liveListings[s.id] ?? 0}', style: T.body),
                  VerificationPill(s.verification),
                  Text('View →', style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.icon, required this.bg, required this.fg, required this.label, required this.value, required this.note});
  final IconData icon;
  final Color bg;
  final Color fg;
  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) => Container(
        width: 300,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, border: Border.all(color: K.line)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: bg, borderRadius: K.r14),
            child: Icon(icon, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: T.small),
              Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: K.ink, height: 1.15)),
              Text(note, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: K.green)),
            ]),
          ),
        ]),
      );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.max, required this.color});
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: '$value',
        child: Container(
          width: 16,
          height: 4 + 170 * (value / (max == 0 ? 1 : max)),
          decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(6))),
        ),
      );
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: T.small),
      ]);
}
