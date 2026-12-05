import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/enquiry_thread.dart';
import '../auth/auth_header.dart' show ErrorBanner;
import '../buyer/listing_screen.dart' show callSupplier;
import 'supplier_shell.dart';

enum _Tab { all, fresh, opened, replied, closed }

String _qty(double q) => q == q.roundToDouble() ? NumberFormat.decimalPattern('en_IN').format(q.toInt()) : '$q';

String _initials(String name) {
  final w = name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (w.isEmpty) return 'B';
  if (w.length == 1) return w.first[0].toUpperCase();
  return (w[0][0] + w[1][0]).toUpperCase();
}

Widget _statusPill(EnquiryStatus s) => switch (s) {
      EnquiryStatus.sent => Pill(tx('NEW')),
      EnquiryStatus.opened => Pill(tx('Opened'), bg: K.blueSoft, fg: K.blue),
      EnquiryStatus.replied => Pill(tx('Replied'), bg: K.greenSoft, fg: K.green),
      EnquiryStatus.closed => Pill(tx('Closed'), bg: K.chipBg, fg: K.muted),
    };

// =================================================================== inbox
class SupplierEnquiriesScreen extends StatefulWidget {
  const SupplierEnquiriesScreen({super.key});

  @override
  State<SupplierEnquiriesScreen> createState() => _SupplierEnquiriesScreenState();
}

class _SupplierEnquiriesScreenState extends State<SupplierEnquiriesScreen> {
  _Tab _tab = _Tab.all;

  bool _match(Enquiry e, _Tab t) => switch (t) {
        _Tab.all => true,
        _Tab.fresh => e.status == EnquiryStatus.sent,
        _Tab.opened => e.status == EnquiryStatus.opened,
        _Tab.replied => e.status == EnquiryStatus.replied,
        _Tab.closed => e.status == EnquiryStatus.closed,
      };

  @override
  Widget build(BuildContext context) {
    final sid = mySupplierId(context);
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Enquiries'), subtitle: tx('Only enquiries sent to your business'), showBack: false),
      body: StreamBuilder<List<Enquiry>>(
        stream: Db.instance.supplierEnquiries(sid),
        builder: (context, snap) {
          if (snap.hasError) {
            return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(snap.error));
          }
          final all = snap.data;
          if (all == null) return const LoadingView();
          if (all.isEmpty) {
            return MessageView(
              icon: Icons.inbox_outlined,
              title: tx('No enquiries yet'),
              message: tx('When buyers ask about your listings, their enquiries arrive here. '
                  'Keep prices and stock up to date to get more.'),
            );
          }
          int count(_Tab t) => all.where((e) => _match(e, t)).length;
          final shown = all.where((e) => _match(e, _tab)).toList();
          return Column(children: [
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                children: [
                  for (final (t, label) in [
                    (_Tab.all, 'All'),
                    (_Tab.fresh, 'New'),
                    (_Tab.opened, tx('Opened')),
                    (_Tab.replied, tx('Replied')),
                    (_Tab.closed, tx('Closed')),
                  ])
                    if (t == _Tab.all || count(t) > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('$label · ${count(t)}'),
                          selected: _tab == t,
                          showCheckmark: false,
                          selectedColor: K.inkBg,
                          backgroundColor: K.surface,
                          side: BorderSide(color: _tab == t ? K.inkBg : K.line2),
                          labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _tab == t ? K.white : K.ink),
                          onSelected: (_) => setState(() => _tab = t),
                        ),
                      ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? MessageView(icon: Icons.filter_alt_off_outlined, title: tx('Nothing here'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => SupplierEnquiryRow(shown[i]),
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

/// One enquiry in a list. New ones are bold with a red border.
class SupplierEnquiryRow extends StatelessWidget {
  const SupplierEnquiryRow(this.e, {super.key});
  final Enquiry e;

  @override
  Widget build(BuildContext context) {
    final isNew = e.status == EnquiryStatus.sent;
    return Material(
      color: K.surface,
      borderRadius: K.r16,
      child: InkWell(
        borderRadius: K.r16,
        onTap: () => context.push('/sp/enquiry/${e.id}'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: K.r16,
            border: Border.all(color: isNew ? K.crimson : K.line, width: isNew ? 1.5 : 1),
          ),
          child: Row(children: [
            SupplierAvatar(_initials(e.buyerName), size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(e.buyerName.isEmpty ? tx('Buyer') : e.buyerName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15.5, fontWeight: isNew ? FontWeight.w800 : FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  _statusPill(e.status),
                ]),
                const SizedBox(height: 2),
                Text('${e.listingName} · ${_qty(e.quantity)} ${e.unit}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, color: isNew ? K.ink : K.muted, fontWeight: isNew ? FontWeight.w700 : FontWeight.w500)),
                Text(timeAgo(e.createdAt), style: T.tiny),
              ]),
            ),
            Icon(Icons.chevron_right, color: K.muted2),
          ]),
        ),
      ),
    );
  }
}

// =================================================================== detail
class SupplierEnquiryDetailScreen extends StatefulWidget {
  const SupplierEnquiryDetailScreen({super.key, required this.enquiryId});
  final String enquiryId;

  @override
  State<SupplierEnquiryDetailScreen> createState() => _SupplierEnquiryDetailScreenState();
}

class _SupplierEnquiryDetailScreenState extends State<SupplierEnquiryDetailScreen> {
  bool _markedOpened = false;

  void _markOpened(Enquiry e) {
    if (_markedOpened || e.status != EnquiryStatus.sent) return;
    _markedOpened = true;
    Db.instance.markEnquiryOpened(e.id).catchError((Object _) {});
  }

  Future<void> _close(Enquiry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tx('Close this enquiry?')),
        content: Text(tx('Use this when the deal is done or the buyer no longer needs it.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tx('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tx('Close enquiry'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Db.instance.closeEnquiry(e.id);
      if (mounted) context.toast(tx('Enquiry closed'));
    } catch (err) {
      if (mounted) context.toast(firestoreError(err), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Enquiry')),
      body: StreamBuilder<Enquiry?>(
        stream: Db.instance.enquiry(widget.enquiryId),
        builder: (context, snap) {
          if (snap.hasError) {
            return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(snap.error));
          }
          if (!snap.hasData) return const LoadingView();
          final e = snap.data;
          if (e == null) return MessageView(icon: Icons.search_off, title: tx('Enquiry not found'));
          WidgetsBinding.instance.addPostFrameCallback((_) => _markOpened(e));

          final received = e.createdAt == null ? '' : DateFormat('d MMM yyyy · h:mm a').format(e.createdAt!);
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Row(children: [
              Expanded(child: Text('Received $received', style: T.small)),
              _statusPill(e.status),
            ]),
            const SizedBox(height: 10),
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.listingName, style: T.h2),
                const SizedBox(height: 10),
                _Fact(tx('Quantity'), '${_qty(e.quantity)} ${e.unit}'),
                if ((e.neededBy ?? '').isNotEmpty) _Fact(tx('Needed by'), e.neededBy!),
              ]),
            ),
            if (e.message.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(tx('BUYER’S MESSAGE'), style: T.label),
              const SizedBox(height: 6),
              KCard(child: Text('“${e.message}”', style: TextStyle(fontSize: 15, height: 1.45, color: K.ink))),
            ],
            const SizedBox(height: 16),
            Text(tx('BUYER'), style: T.label),
            const SizedBox(height: 6),
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  SupplierAvatar(_initials(e.buyerName), size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.buyerName.isEmpty ? tx('Buyer') : e.buyerName, style: T.h3),
                      Text(
                        [
                          if (e.buyerPhone.isNotEmpty) '+977 ${e.buyerPhone}' else tx('Phone not shared'),
                          if (e.buyerEmail.isNotEmpty) e.buyerEmail,
                        ].join(' · '),
                        style: T.small,
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  if (e.buyerPhone.isNotEmpty) ...[
                    Expanded(
                      child: KButton(
                        label: tx('Call'),
                        icon: Icons.call_outlined,
                        height: 44,
                        style: KButtonStyle.outline,
                        onPressed: () => callSupplier(context, e.buyerName, e.buyerPhone),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (e.buyerEmail.isNotEmpty)
                    Expanded(
                      child: KButton(
                        label: tx('Email'),
                        icon: Icons.mail_outline,
                        height: 44,
                        style: KButtonStyle.outline,
                        onPressed: () => launchUrl(Uri(
                          scheme: 'mailto',
                          path: e.buyerEmail,
                          query: 'subject=${Uri.encodeComponent('Khoj enquiry: ${e.listingName}')}',
                        )),
                      ),
                    ),
                ]),
              ]),
            ),
            if (e.lastReply != null) ...[
              const SizedBox(height: 16),
              Text(tx('YOUR REPLY'), style: T.label),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.lastReply!, style: TextStyle(fontSize: 15, height: 1.4, color: K.ink)),
                  if (QuoteDetails(e).hasAny) ...[
                    const SizedBox(height: 10),
                    QuoteDetails(e),
                  ],
                  if (e.repliedAt != null) ...[
                    const SizedBox(height: 4),
                    Text('Sent ${timeAgo(e.repliedAt)}', style: T.tiny),
                  ],
                ]),
              ),
            ],
            if (e.accepted) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r14),
                child: Row(children: [
                  Icon(Icons.check_circle, color: K.green, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(tx('The buyer accepted your quote. Contact them to arrange delivery and payment.'),
                        style: TextStyle(color: K.green, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 16),
            EnquiryThread(enquiry: e, asSupplier: true, myName: e.supplierName),
            const SizedBox(height: 22),
            if (e.status != EnquiryStatus.closed) ...[
              KButton(
                label: e.lastReply == null ? tx('Reply / send quote') : tx('Send a new reply'),
                icon: Icons.reply,
                onPressed: () => context.push('/sp/enquiry/${e.id}/reply'),
              ),
              const SizedBox(height: 10),
              KButton(label: tx('Close enquiry'), style: KButtonStyle.outline, onPressed: () => _close(e)),
            ] else
              Text(tx('This enquiry is closed.'), style: T.small, textAlign: TextAlign.center),
          ]);
        },
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          SizedBox(width: 96, child: Text(label, style: T.small)),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
        ]),
      );
}

// =================================================================== reply
class SupplierReplyScreen extends StatefulWidget {
  const SupplierReplyScreen({super.key, required this.enquiryId});
  final String enquiryId;

  @override
  State<SupplierReplyScreen> createState() => _SupplierReplyScreenState();
}

class _SupplierReplyScreenState extends State<SupplierReplyScreen> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  final _price = TextEditingController();
  final _days = TextEditingController();
  final _transport = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _price.dispose();
    _days.dispose();
    _transport.dispose();
    super.dispose();
  }

  Future<void> _send(Enquiry e) async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    final price = double.tryParse(_price.text.replaceAll(',', '').trim());
    final days = int.tryParse(_days.text.trim());
    final transport = double.tryParse(_transport.text.replaceAll(',', '').trim());
    final text = _text.text.trim();
    setState(() => _busy = true);
    try {
      await Db.instance.replyToEnquiry(e.id,
          text: text, quotePrice: price, quoteDays: (days != null && days > 0) ? days : null, transportCost: transport);
      // The server tells the buyer.
      if (!mounted) return;
      context.toast('${tx('Reply sent to')} ${e.buyerName.isEmpty ? tx('the buyer') : e.buyerName}');
      context.pop();
    } catch (err) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = firestoreError(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Enquiry?>(
      stream: Db.instance.enquiry(widget.enquiryId),
      builder: (context, snap) {
        final e = snap.data;
        return Scaffold(
          backgroundColor: K.cream,
          appBar: KAppBar(
            title: e == null ? tx('Reply') : '${tx('Reply to')} ${e.buyerName.split(' ').first}',
            subtitle: e?.listingName,
          ),
          body: e == null
              ? const LoadingView()
              : Form(
                  key: _form,
                  child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
                    if (e.message.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r14),
                        child: Text('${e.buyerName}: “${e.message}”', style: T.small.copyWith(color: K.ink, fontSize: 14)),
                      ),
                    const SizedBox(height: 14),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: KField(
                          label: '${tx('Quoted price')} (NPR/${e.unit})',
                          controller: _price,
                          hint: tx('Optional'),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) return null;
                            final n = double.tryParse(v!.replaceAll(',', '').trim());
                            return (n == null || n <= 0) ? tx('Enter a number') : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: KField(
                          label: tx('Delivery in (days)'),
                          controller: _days,
                          hint: tx('Optional'),
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) return null;
                            final n = int.tryParse(v!.trim());
                            return (n == null || n < 0 || n > 365) ? tx('Enter a number') : null;
                          },
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    KField(
                      label: tx('Transport cost (NPR, 0 = free)'),
                      controller: _transport,
                      hint: tx('Optional'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) return null;
                        final n = double.tryParse(v!.replaceAll(',', '').trim());
                        return (n == null || n < 0) ? tx('Enter a number') : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    KField(
                      label: tx('Message'),
                      controller: _text,
                      hint: tx('Namaste! In stock. Price, delivery, transport cost, certificates…'),
                      maxLines: 6,
                      textInputAction: TextInputAction.newline,
                      validator: (v) => (v ?? '').trim().length < 5 ? tx('Write a short reply for the buyer.') : null,
                    ),
                    const SizedBox(height: 6),
                    Text(tx('The buyer sees this reply on their enquiry in the Khoj app.'), style: T.tiny),
                    if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                    const SizedBox(height: 18),
                    KButton(
                      label: _busy ? tx('Sending…') : (_price.text.trim().isEmpty ? tx('Send reply') : tx('Send quote')),
                      icon: Icons.send,
                      loading: _busy,
                      onPressed: () => _send(e),
                    ),
                  ]),
                ),
        );
      },
    );
  }
}
