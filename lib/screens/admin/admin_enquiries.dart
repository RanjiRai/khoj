import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../widgets/common.dart';
import 'admin_dashboard.dart' show enquiryTag;
import 'admin_shell.dart';

String _qty(double q) => q == q.roundToDouble() ? NumberFormat.decimalPattern('en_IN').format(q.toInt()) : '$q';

/// Enquiries: every buyer → supplier request, read-only with Close / Delete for problems.
class AdminEnquiriesScreen extends StatefulWidget {
  const AdminEnquiriesScreen({super.key});

  @override
  State<AdminEnquiriesScreen> createState() => _AdminEnquiriesScreenState();
}

class _AdminEnquiriesScreenState extends State<AdminEnquiriesScreen> {
  String _status = 'all';
  String _q = '';

  void _open(Enquiry e) => showDialog<void>(
        context: context,
        barrierColor: const Color(0x802A1E17),
        builder: (_) => _EnquiryDialog(enquiry: e),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Enquiry>>(
      stream: AdminDb.instance.allEnquiries(),
      builder: (context, snap) {
        final all = snap.data ?? const <Enquiry>[];
        bool match(Enquiry e, String st) => st == 'all' || e.status.name == st;
        int count(String st) => all.where((e) => match(e, st)).length;
        final q = _q.trim().toLowerCase();
        final shown = all
            .where((e) => match(e, _status))
            .where((e) => q.isEmpty || '${e.buyerName} ${e.supplierName} ${e.listingName}'.toLowerCase().contains(q))
            .toList();

        return AdminPage(
          crumb: 'Enquiries',
          title: 'Enquiries',
          children: [
            Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminSearch(hint: 'Search buyer, supplier or material…', onChanged: (v) => setState(() => _q = v)),
              AdminFilterChips(
                value: _status,
                onChanged: (v) => setState(() => _status = v),
                options: [
                  ('all', 'All · ${count('all')}'),
                  ('sent', 'Sent · ${count('sent')}'),
                  ('opened', 'Viewed · ${count('opened')}'),
                  ('replied', 'Responded · ${count('replied')}'),
                  ('closed', 'Closed · ${count('closed')}'),
                ],
              ),
            ]),
            const SizedBox(height: 14),
            if (snap.hasError)
              AdminPanel(child: Text(firestoreError(snap.error), style: TextStyle(color: K.error)))
            else if (!snap.hasData)
              const AdminPanel(child: LoadingView())
            else
              AdminTable(
                columns: const [
                  AdminCol('Buyer', flex: 2),
                  AdminCol('Request', flex: 3),
                  AdminCol('Supplier', flex: 2),
                  AdminCol('Status', width: 110),
                  AdminCol('Time', width: 130),
                  AdminCol('Action', width: 70, alignEnd: true),
                ],
                empty: 'No enquiries match.',
                onTap: (i) => _open(shown[i]),
                rows: [
                  for (final e in shown)
                    [
                      Text(e.buyerName.isEmpty ? 'Buyer' : e.buyerName,
                          style: const TextStyle(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                      Text('${e.listingName} · ${_qty(e.quantity)} ${e.unit}', overflow: TextOverflow.ellipsis),
                      Text(e.supplierName, overflow: TextOverflow.ellipsis),
                      enquiryTag(e.status),
                      Text(e.createdAt == null ? '—' : DateFormat('d MMM, h:mm a').format(e.createdAt!), style: T.small),
                      AdminLink('View →', onTap: () => _open(e)),
                    ],
                ],
              ),
            const SizedBox(height: 10),
            Text('Showing ${shown.length} of ${all.length}', style: T.small),
          ],
        );
      },
    );
  }
}

class _EnquiryDialog extends StatelessWidget {
  const _EnquiryDialog({required this.enquiry});
  final Enquiry enquiry;

  Future<void> _close(BuildContext context) async {
    try {
      await AdminDb.instance.closeEnquiry(enquiry.id);
      if (!context.mounted) return;
      Navigator.pop(context);
      context.toast('Enquiry closed');
    } catch (e) {
      if (context.mounted) context.toast(firestoreError(e), error: true);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete this enquiry?'),
        content: const Text('Use this only for spam or abuse. The buyer and supplier will no longer see it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text('Delete', style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await AdminDb.instance.deleteEnquiry(enquiry.id);
      if (!context.mounted) return;
      Navigator.pop(context);
      context.toast('Enquiry deleted');
    } catch (e) {
      if (context.mounted) context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = enquiry;
    String when(DateTime? d) => d == null ? '—' : DateFormat('d MMM yyyy, h:mm a').format(d);
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 120, child: Text(label, style: T.small)),
            Expanded(child: SelectableText(value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );
    return Dialog(
      backgroundColor: K.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(e.listingName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
              enquiryTag(e.status),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 14),
            fact('Quantity', '${_qty(e.quantity)} ${e.unit}'),
            if ((e.neededBy ?? '').isNotEmpty) fact('Needed by', e.neededBy!),
            fact('Buyer', [e.buyerName, if (e.buyerPhone.isNotEmpty) '+977 ${e.buyerPhone}', if (e.buyerEmail.isNotEmpty) e.buyerEmail].join(' · ')),
            fact('Supplier', e.supplierName),
            fact('Sent', when(e.createdAt)),
            if (e.repliedAt != null) fact('Replied', when(e.repliedAt)),
            if (e.message.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('BUYER’S MESSAGE', style: T.label),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: KA.page, borderRadius: K.r12),
                child: Text('“${e.message}”', style: const TextStyle(height: 1.45)),
              ),
            ],
            if (e.lastReply != null) ...[
              const SizedBox(height: 12),
              Text('SUPPLIER’S REPLY', style: T.label),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.lastReply!, style: const TextStyle(height: 1.45)),
                  if (e.quotePrice != null) ...[
                    const SizedBox(height: 6),
                    Text('Quote: ${npr(e.quotePrice!)} /${e.unit}', style: TextStyle(fontWeight: FontWeight.w800, color: K.green)),
                  ],
                ]),
              ),
            ],
            const SizedBox(height: 18),
            Row(children: [
              TextButton.icon(
                onPressed: () => _delete(context),
                icon: Icon(Icons.delete_outline, color: K.error),
                label: Text('Delete (spam)', style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
              ),
              const Spacer(),
              AdminButton('Open supplier', outlined: true, onPressed: () {
                Navigator.pop(context);
                context.go('/admin/suppliers/${e.supplierId}');
              }),
              if (e.status != EnquiryStatus.closed) ...[
                const SizedBox(width: 8),
                AdminButton('Close enquiry', onPressed: () => _close(context)),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}
