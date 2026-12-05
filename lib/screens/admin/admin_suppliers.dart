import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../services/extras_db.dart';
import '../../widgets/common.dart';
import '../../widgets/reviews.dart';
import '../supplier/documents.dart' show supplierDocTypes, showDocumentPreview, hasRequiredDocs;
import 'admin_shell.dart';
import '../../widgets/supplier_media.dart';

// =================================================================== list
class AdminSuppliersScreen extends StatefulWidget {
  const AdminSuppliersScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  State<AdminSuppliersScreen> createState() => _AdminSuppliersScreenState();
}

class _AdminSuppliersScreenState extends State<AdminSuppliersScreen> {
  late String _status = widget.initialStatus ?? 'all';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Supplier>>(
      stream: AdminDb.instance.allSuppliers(),
      builder: (context, snap) {
        final all = snap.data ?? const <Supplier>[];
        int count(String st) => st == 'all' ? all.length : all.where((s) => s.verification == st).length;
        final q = _q.trim().toLowerCase();
        final shown = all.where((s) {
          if (_status != 'all' && s.verification != _status) return false;
          if (q.isEmpty) return true;
          return '${s.name} ${s.place} ${s.email} ${s.contactPerson} ${s.panVat}'.toLowerCase().contains(q);
        }).toList()
          ..sort((a, b) {
            // pending first, newest first
            int rank(Supplier s) => s.verification == 'pending' ? 0 : (s.verification == 'suspended' ? 2 : 1);
            final r = rank(a).compareTo(rank(b));
            return r != 0 ? r : (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000));
          });

        return AdminPage(
          crumb: 'Suppliers',
          title: 'Suppliers',
          children: [
            Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminSearch(hint: 'Search suppliers, place, email, PAN…', onChanged: (v) => setState(() => _q = v)),
              AdminFilterChips(
                value: _status,
                onChanged: (v) => setState(() => _status = v),
                options: [
                  ('all', 'All · ${count('all')}'),
                  ('pending', 'Pending · ${count('pending')}'),
                  ('verified', 'Verified · ${count('verified')}'),
                  ('suspended', 'Suspended · ${count('suspended')}'),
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
                  AdminCol('Business', flex: 4),
                  AdminCol('Location', flex: 3),
                  AdminCol('Documents', flex: 2),
                  AdminCol('Joined', flex: 2),
                  AdminCol('Status', width: 180),
                  AdminCol('Action', width: 70, alignEnd: true),
                ],
                empty: 'No suppliers match.',
                onTap: (i) => context.go('/admin/suppliers/${shown[i].id}'),
                rows: [
                  for (final s in shown)
                    [
                      Row(children: [
                        SupplierLogo(s, size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                            Text(s.email.isEmpty ? s.contactPerson : s.email, style: T.tiny, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                      ]),
                      Text(s.place.isEmpty ? '—' : s.place, overflow: TextOverflow.ellipsis),
                      Text(
                        hasRequiredDocs(s) ? '${s.documents.length} on file' : (s.documents.isEmpty ? 'None' : 'Incomplete'),
                        style: TextStyle(fontWeight: FontWeight.w700, color: hasRequiredDocs(s) ? K.green : K.ochreText),
                      ),
                      Text(s.createdAt == null ? '—' : DateFormat('d MMM yyyy').format(s.createdAt!)),
                      VerificationPill(s.verification),
                      AdminLink('View →', onTap: () => context.go('/admin/suppliers/${s.id}')),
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

// =================================================================== review
class AdminSupplierReviewScreen extends StatefulWidget {
  const AdminSupplierReviewScreen({super.key, required this.supplierId});
  final String supplierId;

  @override
  State<AdminSupplierReviewScreen> createState() => _AdminSupplierReviewScreenState();
}

class _AdminSupplierReviewScreenState extends State<AdminSupplierReviewScreen> {
  late final Future<Map<String, Uint8List>> _docs = Db.instance.supplierDocuments(widget.supplierId);
  final _note = TextEditingController();
  String? _choice;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(Supplier s) async {
    final status = _choice ?? s.verification;
    if (status == s.verification && _note.text.trim().isEmpty) {
      context.toast('Nothing changed.');
      return;
    }
    if (status == 'verified' && !hasRequiredDocs(s)) {
      final go = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Documents are missing'),
          content: const Text('This supplier has not uploaded both required documents. Verify anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Verify anyway')),
          ],
        ),
      );
      if (go != true) return;
    }
    if (status == 'suspended' && s.verification != 'suspended') {
      final go = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('Suspend ${s.name}?'),
          content: const Text('All of this supplier’s listings will be hidden from buyers until you change the status again.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text('Suspend', style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    if (!mounted) return;
    final admin = context.read<AuthController>().profile?.name ?? 'Admin';
    setState(() => _busy = true);
    try {
      if (status == s.verification) {
        await AdminDb.instance.addNote(s.id, _note.text, admin);
      } else {
        await AdminDb.instance.setVerification(supplier: s, status: status, note: _note.text, adminName: admin);
      }
      if (!mounted) return;
      _note.clear();
      setState(() {
        _busy = false;
        _choice = null;
      });
      context.toast(status == s.verification ? 'Note saved' : 'Status saved — listings updated');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Supplier?>(
      stream: Db.instance.supplier(widget.supplierId),
      builder: (context, snap) {
        if (snap.hasError) {
          return AdminPage(crumb: 'Suppliers', title: 'Supplier review', children: [Text(firestoreError(snap.error))]);
        }
        if (!snap.hasData) return const LoadingView();
        final s = snap.data;
        if (s == null) {
          return const AdminPage(crumb: 'Suppliers', title: 'Supplier not found', children: []);
        }
        final status = _choice ?? s.verification;
        return AdminPage(
          crumb: 'Suppliers / ${s.name}',
          title: 'Supplier review',
          actions: [
            AdminButton('All suppliers', icon: Icons.arrow_back, outlined: true, onPressed: () => context.go('/admin/suppliers')),
          ],
          children: [
            LayoutBuilder(builder: (context, box) {
              final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _details(s),
                const SizedBox(height: 16),
                _documents(s),
                const SizedBox(height: 16),
                _reviews(s),
                const SizedBox(height: 16),
                _history(s),
              ]);
              final right = _statusPanel(s, status);
              return box.maxWidth >= 920
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: left),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: right),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 16), right]);
            }),
          ],
        );
      },
    );
  }

  Widget _details(Supplier s) => AdminPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SupplierLogo(s, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: T.h2),
                Text(
                  'Supplier since ${s.createdAt == null ? '—' : DateFormat('d MMM yyyy').format(s.createdAt!)} · ${s.place.isEmpty ? '—' : s.place}',
                  style: T.small,
                ),
              ]),
            ),
            VerificationPill(s.verification),
          ]),
          const SizedBox(height: 14),
          _fact('Contact', '${s.contactPerson.isEmpty ? '—' : s.contactPerson} · +977 ${s.businessPhone}'),
          _fact('Email', s.email.isEmpty ? '—' : s.email),
          _fact('Address', s.address.isEmpty ? s.area : s.address),
          _fact('Business type', s.type),
          _fact('PAN / VAT', s.panVat.isEmpty ? '—' : s.panVat),
          _fact('Registration no.', s.regNo.isEmpty ? '—' : s.regNo),
          _fact('Categories', s.categories.isEmpty ? '—' : s.categories.join(', ')),
          StreamBuilder<List<Listing>>(
            stream: AdminDb.instance.listingsOf(s.id),
            builder: (context, l) {
              final all = l.data ?? const <Listing>[];
              final live = all.where((x) => x.isLive).length;
              final hidden = all.where((x) => x.hidden).length;
              return _fact('Listings', l.hasData ? '$live published · $hidden hidden · ${all.length} total' : '…');
            },
          ),
        ]),
      );

  Widget _fact(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 140, child: Text(label, style: T.small)),
          Expanded(child: SelectableText(value, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: K.ink))),
        ]),
      );

  Widget _documents(Supplier s) => AdminPanel(
        title: 'Documents',
        trailing: Text('Private · click to open', style: T.tiny),
        child: FutureBuilder<Map<String, Uint8List>>(
          future: _docs,
          builder: (context, snap) {
            if (snap.hasError) return Text(firestoreError(snap.error), style: TextStyle(color: K.error));
            if (!snap.hasData) return const LoadingView();
            final files = snap.data!;
            return Wrap(spacing: 14, runSpacing: 14, children: [
              for (final (key, title, _, req) in supplierDocTypes)
                SizedBox(
                  width: 200,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GestureDetector(
                      onTap: files[key] == null ? null : () => showDocumentPreview(context, title, files[key]!),
                      child: Container(
                        height: 140,
                        width: 200,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: K.chipBg,
                          borderRadius: K.r14,
                          border: Border.all(color: files[key] != null ? K.green : (req ? K.error : K.line2)),
                        ),
                        child: files[key] != null
                            ? Image.memory(files[key]!, fit: BoxFit.cover)
                            : Center(
                                child: Text(req ? 'Missing' : 'Not provided',
                                    style: TextStyle(color: req ? K.error : K.muted, fontWeight: FontWeight.w800)),
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  ]),
                ),
            ]);
          },
        ),
      );

  Widget _reviews(Supplier s) => AdminPanel(
        title: 'Buyer reviews',
        subtitle: s.reviews == 0 ? 'No reviews yet' : '★ ${s.rating.toStringAsFixed(1)} average · ${s.reviews} reviews',
        child: StreamBuilder<List<Review>>(
          stream: ExtrasDb.instance.reviewsOf(s.id, limit: 50),
          builder: (context, snap) {
            if (snap.hasError) return Text(firestoreError(snap.error), style: TextStyle(color: K.error));
            final list = snap.data ?? const <Review>[];
            if (list.isEmpty) return Text('Only buyers whose enquiry got a reply can review.', style: T.small);
            return Column(children: [
              for (final r in list)
                ReviewTile(
                  r,
                  trailing: IconButton(
                    tooltip: 'Delete review (spam / abuse)',
                    icon: Icon(Icons.delete_outline, color: K.error),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          title: const Text('Delete this review?'),
                          content: const Text('Use this only for spam or abuse. The supplier’s rating is recalculated.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      try {
                        await ExtrasDb.instance.deleteReview(s.id, r);
                        if (context.mounted) context.toast('Review deleted');
                      } catch (e) {
                        if (context.mounted) context.toast(firestoreError(e), error: true);
                      }
                    },
                  ),
                ),
            ]);
          },
        ),
      );

  Widget _history(Supplier s) => AdminPanel(
        title: 'History & internal notes',
        trailing: Text('Admins only', style: T.tiny),
        child: StreamBuilder<List<ReviewEntry>>(
          stream: AdminDb.instance.reviewHistory(s.id),
          builder: (context, snap) {
            if (snap.hasError) return Text(firestoreError(snap.error), style: TextStyle(color: K.error));
            final list = snap.data ?? const <ReviewEntry>[];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final h in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text.rich(TextSpan(style: T.small.copyWith(color: K.body), children: [
                    TextSpan(
                      text: h.at == null ? 'Now' : DateFormat('d MMM, h:mm a').format(h.at!),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: ' · ${h.by} · ${h.action}'),
                    if (h.note.isNotEmpty) TextSpan(text: ' — “${h.note}”', style: const TextStyle(fontStyle: FontStyle.italic)),
                  ])),
                ),
              Text(
                '${s.createdAt == null ? '' : '${DateFormat('d MMM, h:mm a').format(s.createdAt!)} · '}Supplier signed up'
                '${s.documents.isEmpty ? '' : ' and submitted documents'}',
                style: T.small,
              ),
            ]);
          },
        ),
      );

  Widget _statusPanel(Supplier s, String status) {
    Widget option(String value, String title, String sub, Color c) {
      final on = status == value;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: K.r14,
          onTap: () => setState(() => _choice = value),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: K.r14,
              color: on ? c.withValues(alpha: 0.08) : K.white,
              border: Border.all(color: on ? c : K.line2, width: on ? 2 : 1),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, color: on ? c : K.muted2, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: on ? c : K.ink)),
                  Text(sub, style: T.small),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return AdminPanel(
      title: 'Verification status',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Only admins can change this. Buyers see the result on the supplier page and every listing.', style: T.small),
        const SizedBox(height: 12),
        option('verified', 'Verified', 'Documents checked. Show the Verified badge to buyers.', K.green),
        option('pending', 'Pending', 'Still reviewing. Buyers see “Verification pending”.', K.ochreText),
        option('suspended', 'Suspended', 'Remove verification and hide all their listings.', K.error),
        const SizedBox(height: 6),
        TextField(
          controller: _note,
          maxLines: 3,
          decoration: kInput(hint: 'Internal note (only admins see it), e.g. “PAN and registration match the business name.”'),
        ),
        const SizedBox(height: 12),
        KButton(
          label: _busy ? 'Saving…' : (status == s.verification ? 'Save note' : 'Save status'),
          loading: _busy,
          onPressed: () => _save(s),
        ),
        const SizedBox(height: 14),
        Text('BUYER-FACING PREVIEW', style: T.label),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: K.cream, borderRadius: K.r14, border: Border.all(color: K.line)),
          child: Row(children: [
            SupplierLogo(s, size: 40),
            const SizedBox(width: 10),
            Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800))),
            if (status == 'suspended')
              Pill('Hidden from buyers', bg: K.errorSoft, fg: K.error)
            else
              VerifiedPill(verified: status == 'verified'),
          ]),
        ),
      ]),
    );
  }
}
