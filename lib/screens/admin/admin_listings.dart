import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_image.dart';
import 'admin_shell.dart';

const _reasons = ['Wrong category', 'Photo doesn’t match', 'Misleading price', 'Duplicate', 'Prohibited item'];

/// Materials: every listing, with Hide (reason) / Restore.
class AdminListingsScreen extends StatefulWidget {
  const AdminListingsScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  State<AdminListingsScreen> createState() => _AdminListingsScreenState();
}

class _AdminListingsScreenState extends State<AdminListingsScreen> {
  late String _status = widget.initialStatus ?? 'all';
  String _q = '';
  Listing? _hiding;

  bool _match(Listing l, String st) => switch (st) {
        'published' => l.isLive,
        'hidden' => l.hidden,
        'unpublished' => !l.published && !l.hidden,
        'out' => l.stock == Stock.out,
        _ => true,
      };

  Future<void> _restore(Listing l) async {
    try {
      await AdminDb.instance.restoreListing(l.id); // the server tells the supplier
      if (mounted) context.toast('“${l.name}” is visible to buyers again');
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    }
  }

  void _startHide(Listing l, bool wide) {
    if (wide) {
      setState(() => _hiding = l);
    } else {
      showDialog<void>(
        context: context,
        builder: (d) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: _HidePanel(listing: l, onDone: () => Navigator.pop(d)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1280;
    return StreamBuilder<List<Listing>>(
      stream: AdminDb.instance.allListings(),
      builder: (context, snap) {
        final all = snap.data ?? const <Listing>[];
        final q = _q.trim().toLowerCase();
        final shown = all
            .where((l) => _match(l, _status))
            .where((l) => q.isEmpty || '${l.name} ${l.grade} ${l.supplierName} ${l.categoryId}'.toLowerCase().contains(q))
            .toList();
        int count(String st) => all.where((l) => _match(l, st)).length;

        final table = snap.hasError
            ? AdminPanel(child: Text(firestoreError(snap.error), style: TextStyle(color: K.error)))
            : !snap.hasData
                ? const AdminPanel(child: LoadingView())
                : AdminTable(
                    columns: const [
                      AdminCol('Listing', flex: 4),
                      AdminCol('Supplier', flex: 3),
                      AdminCol('Verification', width: 160),
                      AdminCol('Price', flex: 2),
                      AdminCol('Status', width: 140),
                      AdminCol('Moderation', width: 100, alignEnd: true),
                    ],
                    empty: 'No listings match.',
                    rows: [
                      for (final l in shown)
                        [
                          Row(children: [
                            ListingImage(l, width: 40, height: 40, radius: 10),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(l.grade.isEmpty ? l.name : '${l.name} · ${l.grade}',
                                  style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ),
                          ]),
                          Text(l.supplierName, overflow: TextOverflow.ellipsis),
                          l.supplierVerified
                              ? const AdminTag('Verified by Khoj', TagKind.green, icon: Icons.verified_outlined)
                              : const AdminTag('Verification pending', TagKind.gold, icon: Icons.schedule),
                          Text(priceText(l), overflow: TextOverflow.ellipsis),
                          l.hidden
                              ? const AdminTag('Hidden by admin', TagKind.red)
                              : !l.published
                                  ? const AdminTag('Unpublished', TagKind.grey)
                                  : l.stock == Stock.out
                                      ? const AdminTag('Out of stock', TagKind.gold)
                                      : const AdminTag('Published', TagKind.green),
                          l.hidden
                              ? AdminButton('Restore', color: K.green, onPressed: () => _restore(l))
                              : !l.published
                                  ? Text('Supplier draft', style: T.tiny)
                                  : _HideButton(onTap: () => _startHide(l, wide)),
                        ],
                    ],
                  );

        return AdminPage(
          crumb: 'Materials / Moderation',
          title: 'Listing moderation',
          children: [
            Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminSearch(hint: 'Search listings or suppliers…', onChanged: (v) => setState(() => _q = v)),
              AdminFilterChips(
                value: _status,
                onChanged: (v) => setState(() => _status = v),
                options: [
                  ('all', 'All · ${count('all')}'),
                  ('published', 'Published · ${count('published')}'),
                  ('hidden', 'Hidden · ${count('hidden')}'),
                  ('unpublished', 'Unpublished · ${count('unpublished')}'),
                  ('out', 'Out of stock · ${count('out')}'),
                ],
              ),
            ]),
            const SizedBox(height: 14),
            if (wide && _hiding != null)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: table),
                const SizedBox(width: 16),
                SizedBox(
                  width: 360,
                  child: _HidePanel(
                    key: ValueKey(_hiding!.id),
                    listing: _hiding!,
                    onDone: () => setState(() => _hiding = null),
                  ),
                ),
              ])
            else
              table,
            const SizedBox(height: 10),
            Text('Showing ${shown.length} of ${all.length}', style: T.small),
          ],
        );
      },
    );
  }
}

class _HideButton extends StatelessWidget {
  const _HideButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: K.crimson, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          child: Text('Hide', style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
        ),
      );
}

/// "Hide listing" panel: reason chips + message → Hide from buyers.
class _HidePanel extends StatefulWidget {
  const _HidePanel({super.key, required this.listing, required this.onDone});
  final Listing listing;
  final VoidCallback onDone;

  @override
  State<_HidePanel> createState() => _HidePanelState();
}

class _HidePanelState extends State<_HidePanel> {
  String? _reason;
  final _msg = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _hide() async {
    if (_reason == null) {
      context.toast('Choose a reason.', error: true);
      return;
    }
    final text = _msg.text.trim().isEmpty ? _reason! : '${_reason!} — ${_msg.text.trim()}';
    setState(() => _busy = true);
    try {
      await AdminDb.instance.hideListing(
        widget.listing.id,
        reason: text,
        adminName: context.read<AuthController>().profile?.name ?? 'Admin',
      );
      // The server tells the supplier, with the reason.
      if (!mounted) return;
      context.toast('Hidden from buyers. The supplier sees your reason.');
      widget.onDone();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    return AdminPanel(
      title: 'Hide listing',
      subtitle: '${l.name} · ${l.supplierName}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ListingImage(l, width: 56, height: 56, radius: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(
                  text: l.priceOnRequest ? 'Request a quote' : priceText(l),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: l.priceOnRequest ? ' · unit: ${l.unit}' : ''),
              ])),
              Text('Updated ${timeAgo(l.updatedAt)}', style: T.small),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        const Text('Reason', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in _reasons)
            ChoiceChip(
              label: Text(r),
              selected: _reason == r,
              showCheckmark: false,
              selectedColor: K.ink,
              backgroundColor: K.surface,
              side: BorderSide(color: _reason == r ? K.ink : K.line2),
              labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _reason == r ? K.white : K.ink),
              onSelected: (_) => setState(() => _reason = r),
            ),
        ]),
        const SizedBox(height: 10),
        TextField(
          controller: _msg,
          maxLines: 3,
          decoration: kInput(hint: 'Message to the supplier (optional), e.g. “Please upload a photo of the actual item.”'),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: AdminButton('Cancel', outlined: true, onPressed: _busy ? null : widget.onDone)),
          const SizedBox(width: 8),
          Expanded(child: AdminButton(_busy ? 'Hiding…' : 'Hide from buyers', color: K.error, onPressed: _busy ? null : _hide)),
        ]),
        const SizedBox(height: 10),
        Text(
          'Hidden listings disappear from buyer search and category pages. The supplier sees “Hidden by admin” with your reason.',
          style: T.tiny,
        ),
      ]),
    );
  }
}
