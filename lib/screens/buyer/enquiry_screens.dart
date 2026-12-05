import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/reviews.dart';
import '../../widgets/listing_image.dart';
import 'listing_screen.dart' show callSupplier;
import '../../core/tx.dart';
import '../../services/account_db.dart';
import '../../widgets/enquiry_thread.dart';

// ======================================================================= form
class EnquiryFormScreen extends StatefulWidget {
  const EnquiryFormScreen({super.key, required this.listingId});
  final String listingId;

  @override
  State<EnquiryFormScreen> createState() => _EnquiryFormScreenState();
}

class _EnquiryFormScreenState extends State<EnquiryFormScreen> {
  final _form = GlobalKey<FormState>();
  final _qty = TextEditingController();
  final _msg = TextEditingController();
  String _needBy = 'thisWeek';
  bool _sharePhone = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    _msg.dispose();
    super.dispose();
  }

  void _addQuick(String text) {
    final cur = _msg.text.trim();
    _msg.text = cur.isEmpty ? text : '$cur $text';
    _msg.selection = TextSelection.collapsed(offset: _msg.text.length);
    setState(() {});
  }

  Future<void> _send(Listing l) async {
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) {
      setState(() => _error = context.trNow('fixHighlighted'));
      return;
    }
    final buyer = context.read<AuthController>().profile;
    if (buyer == null) {
      setState(() => _error = context.trNow('signInAgain'));
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await Db.instance.createEnquiry(
        buyer: buyer,
        listing: l,
        quantity: double.parse(_qty.text.replaceAll(',', '').trim()),
        unit: l.unit,
        message: _msg.text,
        sharePhone: _sharePhone,
        neededBy: _needBy,
      );
      if (!mounted) return;
      context.pushReplacement('/enquiry-sent/$id');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = firestoreError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Listing?>(
      stream: Db.instance.listing(widget.listingId),
      builder: (context, snap) {
        final l = snap.data;
        if (l == null) {
          return Scaffold(
            appBar: KAppBar(title: context.tr('sendEnquiry')),
            body: snap.hasError
                ? MessageView(icon: Icons.error_outline, title: context.tr('listingUnavailable'))
                : const LoadingView(),
          );
        }
        Widget needChip(String key) {
          final on = _needBy == key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(context.tr(key)),
              selected: on,
              selectedColor: K.crimsonSoft,
              onSelected: (_) => setState(() => _needBy = key),
            ),
          );
        }

        return Scaffold(
          backgroundColor: K.cream,
          appBar: KAppBar(title: context.tr('sendEnquiry'), subtitle: context.tr('enquirySub')),
          body: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              KCard(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  ListingImage(l, width: 56, height: 56, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text(l.supplierName, style: T.small),
                      PriceLabel(l, size: 14),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: KField(
                    label: context.tr('quantity'),
                    controller: _qty,
                    hint: '2000',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '').trim());
                      if (n == null || n <= 0) return context.trNow('qtyError');
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('unit'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Container(
                    height: 50,
                    width: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r14),
                    child: Text(l.unit, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ]),
              ]),
              if (l.minOrder.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${context.tr('minOrder')}: ${l.minOrder}', style: T.tiny),
                ),
              const SizedBox(height: 14),
              Text(context.tr('neededBy'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(children: [needChip('thisWeek'), needChip('thisMonth'), needChip('flexible')]),
              const SizedBox(height: 14),
              KField(
                label: context.tr('message'),
                controller: _msg,
                hint: context.tr('messageHint'),
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                keyboardType: TextInputType.multiline,
                validator: (v) => (v ?? '').trim().length < 10 ? context.trNow('messageError') : null,
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final q in [context.tr('qDelivery'), context.tr('qBestPrice'), context.tr('qCertificate')])
                  ActionChip(
                    label: Text('+ $q', style: const TextStyle(fontSize: 13)),
                    backgroundColor: K.surface,
                    side: BorderSide(color: K.line2),
                    onPressed: () => _addQuick(q),
                  ),
              ]),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: K.crimson,
                value: _sharePhone,
                onChanged: (v) => setState(() => _sharePhone = v),
                title: Text(context.tr('sharePhone'), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(context.tr('sharePhoneSub'), style: T.tiny),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r14),
                  child: Text(_error!, style: TextStyle(color: K.error, fontWeight: FontWeight.w700)),
                ),
              ],
              const SizedBox(height: 14),
              KButton(label: context.tr('sendEnquiry'), icon: Icons.send_outlined, loading: _busy, onPressed: () => _send(l)),
              const SizedBox(height: 8),
              Text(context.tr('enquiryFree'), textAlign: TextAlign.center, style: T.tiny),
            ]),
          ),
        );
      },
    );
  }
}

// ======================================================================= sent
class EnquirySentScreen extends StatelessWidget {
  const EnquirySentScreen({super.key, required this.enquiryId});
  final String enquiryId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: StreamBuilder<Enquiry?>(
          stream: Db.instance.enquiry(enquiryId),
          builder: (context, snap) {
            final e = snap.data;
            return ListView(padding: const EdgeInsets.fromLTRB(24, 40, 24, 24), children: [
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(color: K.green, shape: BoxShape.circle),
                  child: const Icon(Icons.check, color: K.white, size: 46),
                ),
              ),
              const SizedBox(height: 20),
              Text(context.tr('enquirySent'), textAlign: TextAlign.center, style: T.h1),
              const SizedBox(height: 6),
              Text(
                e == null
                    ? context.tr('enquirySentSub')
                    : '${e.supplierName} ${context.tr('willSeeIt')}',
                textAlign: TextAlign.center,
                style: T.body,
              ),
              const SizedBox(height: 22),
              if (e != null)
                KCard(
                  child: Row(children: [
                    AssetPhoto(e.listingImage, width: 52, height: 52, radius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.listingName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        Text('${NumberFormat.decimalPattern('en_IN').format(e.quantity)} ${e.unit} · ${e.supplierName}', style: T.small),
                      ]),
                    ),
                  ]),
                ),
              const SizedBox(height: 18),
              Text(context.tr('whatNext'), style: T.h3),
              const SizedBox(height: 8),
              _nextStep(Icons.mark_email_unread_outlined, context.tr('next1')),
              _nextStep(Icons.reply_outlined, context.tr('next2')),
              _nextStep(Icons.notifications_none, context.tr('next3')),
              const SizedBox(height: 22),
              KButton(label: context.tr('trackEnquiry'), style: KButtonStyle.dark, onPressed: () => context.pushReplacement('/enquiry/$enquiryId')),
              const SizedBox(height: 10),
              KButton(label: context.tr('backToHome'), style: KButtonStyle.outline, onPressed: () => context.go('/home')),
            ]);
          },
        ),
      ),
    );
  }

  Widget _nextStep(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: K.blueSoft, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: K.blue, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: T.body)),
        ]),
      );
}

// ======================================================================= list
Pill statusPill(BuildContext context, EnquiryStatus s) => switch (s) {
      EnquiryStatus.sent => Pill(context.tr('stSent'), bg: K.blueSoft, fg: K.blue),
      EnquiryStatus.opened => Pill(context.tr('stOpened'), bg: K.ochreSoft, fg: K.ochreText),
      EnquiryStatus.replied => Pill(context.tr('stReplied'), bg: K.greenSoft, fg: K.green),
      EnquiryStatus.closed => Pill(context.tr('stClosed'), bg: K.chipBg, fg: K.muted),
    };

class MyEnquiriesScreen extends StatefulWidget {
  const MyEnquiriesScreen({super.key});

  @override
  State<MyEnquiriesScreen> createState() => _MyEnquiriesScreenState();
}

class _MyEnquiriesScreenState extends State<MyEnquiriesScreen> {
  String _tab = 'all';

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthController>().user?.uid;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('myEnquiries'), subtitle: context.tr('myEnquiriesSub'), showBack: false),
      body: uid == null
          ? const LoadingView()
          : StreamBuilder<List<Enquiry>>(
              stream: Db.instance.myEnquiries(uid),
              builder: (context, snap) {
                if (snap.hasError) return MessageView(icon: Icons.error_outline, title: firestoreError(snap.error));
                final all = snap.data;
                if (all == null) return const LoadingView();
                if (all.isEmpty) {
                  return MessageView(
                    icon: Icons.chat_bubble_outline,
                    title: context.tr('noEnquiries'),
                    message: context.tr('noEnquiriesSub'),
                    action: context.tr('findMaterials'),
                    onAction: () => context.go('/home'),
                  );
                }
                final list = all.where((e) => switch (_tab) {
                      'active' => e.status == EnquiryStatus.sent || e.status == EnquiryStatus.opened,
                      'replied' => e.status == EnquiryStatus.replied,
                      'closed' => e.status == EnquiryStatus.closed,
                      _ => true,
                    }).toList();
                Widget tab(String key, String label) {
                  final on = _tab == key;
                  final n = key == 'all'
                      ? all.length
                      : all.where((e) => switch (key) {
                            'active' => e.status == EnquiryStatus.sent || e.status == EnquiryStatus.opened,
                            'replied' => e.status == EnquiryStatus.replied,
                            _ => e.status == EnquiryStatus.closed,
                          }).length;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$label ($n)'),
                      selected: on,
                      selectedColor: K.inkBg,
                      labelStyle: TextStyle(color: on ? K.white : K.ink, fontWeight: FontWeight.w700),
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _tab = key),
                    ),
                  );
                }

                return ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                  SizedBox(
                    height: 50,
                    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                      tab('all', context.tr('all')),
                      tab('active', context.tr('active')),
                      tab('replied', context.tr('stReplied')),
                      tab('closed', context.tr('stClosed')),
                    ]),
                  ),
                  if (list.isEmpty)
                    Padding(padding: const EdgeInsets.all(30), child: Text(context.tr('nothingHere'), textAlign: TextAlign.center)),
                  for (final e in list)
                    KCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      padding: const EdgeInsets.all(12),
                      onTap: () => context.push('/enquiry/${e.id}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          AssetPhoto(e.listingImage, width: 48, height: 48, radius: 12),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(e.listingName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                              Text('${e.supplierName} · ${NumberFormat.decimalPattern('en_IN').format(e.quantity)} ${e.unit}',
                                  style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            statusPill(context, e.status),
                            const SizedBox(height: 4),
                            Text(timeAgo(e.updatedAt ?? e.createdAt), style: T.tiny),
                          ]),
                        ]),
                        if (e.lastReply != null && e.status == EnquiryStatus.replied) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r12),
                            child: Text('“${e.lastReply}”',
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: K.green, fontSize: 13)),
                          ),
                        ],
                      ]),
                    ),
                ]);
              },
            ),
    );
  }
}

// ======================================================================= detail
class EnquiryDetailScreen extends StatelessWidget {
  const EnquiryDetailScreen({super.key, required this.enquiryId});
  final String enquiryId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Enquiry?>(
      stream: Db.instance.enquiry(enquiryId),
      builder: (context, snap) {
        final e = snap.data;
        if (e == null) {
          return Scaffold(
            appBar: KAppBar(title: context.tr('enquiry')),
            body: snap.hasError
                ? MessageView(icon: Icons.lock_outline, title: context.tr('enquiryNoAccess'))
                : const LoadingView(),
          );
        }
        final fmt = DateFormat('d MMM, h:mm a');
        final steps = [
          (context.tr('stSent'), e.createdAt, true),
          (context.tr('stOpened'), e.openedAt, e.status != EnquiryStatus.sent),
          (context.tr('stReplied'), e.repliedAt, e.status == EnquiryStatus.replied || (e.status == EnquiryStatus.closed && e.repliedAt != null)),
          (context.tr('stClosed'), e.status == EnquiryStatus.closed ? e.updatedAt : null, e.status == EnquiryStatus.closed),
        ];
        return Scaffold(
          backgroundColor: K.cream,
          appBar: KAppBar(title: context.tr('enquiry'), subtitle: e.supplierName),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            KCard(
              child: Row(children: [
                AssetPhoto(e.listingImage, width: 56, height: 56, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.listingName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text('${NumberFormat.decimalPattern('en_IN').format(e.quantity)} ${e.unit}', style: T.small),
                  ]),
                ),
                statusPill(context, e.status),
              ]),
            ),
            const SizedBox(height: 12),
            KCard(
              child: Column(children: [
                for (var i = 0; i < steps.length; i++)
                  Row(children: [
                    Column(children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: steps[i].$3 ? K.green : K.white,
                          shape: BoxShape.circle,
                          border: steps[i].$3 ? null : Border.all(color: K.line2, width: 2),
                        ),
                        child: steps[i].$3 ? const Icon(Icons.check, size: 14, color: K.white) : null,
                      ),
                      if (i < steps.length - 1)
                        Container(width: 2, height: 22, color: steps[i + 1].$3 ? K.green : K.line2),
                    ]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Text(steps[i].$1,
                            style: TextStyle(fontWeight: FontWeight.w700, color: steps[i].$3 ? K.ink : K.muted2)),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Text(steps[i].$2 == null ? '—' : fmt.format(steps[i].$2!), style: T.tiny),
                    ),
                  ]),
              ]),
            ),
            if (e.lastReply != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.reply, color: K.green, size: 18),
                    const SizedBox(width: 6),
                    Text('${e.supplierName} ${context.tr('replied')}',
                        style: TextStyle(color: K.green, fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 6),
                  Text(e.lastReply!, style: TextStyle(fontSize: 15, color: K.ink, height: 1.4)),
                  if (QuoteDetails(e).hasAny) ...[
                    const SizedBox(height: 10),
                    QuoteDetails(e),
                  ],
                ]),
              ),
              if (e.status == EnquiryStatus.replied) ...[
                const SizedBox(height: 10),
                KButton(
                  label: tx('Accept quote & close'),
                  icon: Icons.check_circle_outline,
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: Text(tx('Accept this quote?')),
                        content: Text(tx('The supplier is told you accepted. The enquiry is closed and you arrange payment and delivery with them directly.')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(context.trNow('cancel'))),
                          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tx('Accept'))),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    try {
                      await AccountDb.instance.acceptQuote(e);
                      if (context.mounted) context.toast(tx('Quote accepted. The supplier has been told.'));
                    } catch (err) {
                      if (context.mounted) context.toast(firestoreError(err), error: true);
                    }
                  },
                ),
              ],
              if (e.accepted) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r14),
                  child: Row(children: [
                    Icon(Icons.check_circle, color: K.green, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(tx('You accepted this quote. Contact the supplier to arrange delivery.'),
                          style: TextStyle(color: K.green, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ],
            ],
            const SizedBox(height: 12),
            EnquiryThread(enquiry: e, asSupplier: false, myName: e.buyerName),
            if (e.status == EnquiryStatus.replied || e.status == EnquiryStatus.closed) ...[
              const SizedBox(height: 12),
              RateSupplierCard(enquiry: e),
            ],
            const SizedBox(height: 12),
            Text(context.tr('yourMessage'), style: T.h3),
            const SizedBox(height: 6),
            KCard(child: Text(e.message, style: T.body)),
            const SizedBox(height: 18),
            StreamBuilder<Supplier?>(
              stream: Db.instance.supplier(e.supplierId),
              builder: (context, ss) => KButton(
                label: context.tr('callSupplier'),
                icon: Icons.call_outlined,
                style: KButtonStyle.outline,
                onPressed: ss.data == null ? null : () => callSupplier(context, ss.data!.name, ss.data!.businessPhone),
              ),
            ),
            const SizedBox(height: 10),
            KButton(
              label: context.tr('viewMaterial'),
              style: KButtonStyle.soft,
              onPressed: () => context.push('/listing/${e.listingId}'),
            ),
            if (e.status != EnquiryStatus.closed) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: Text(context.trNow('closeEnquiryQ')),
                      content: Text(context.trNow('closeEnquirySub')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(context.trNow('cancel'))),
                        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(context.trNow('closeEnquiry'))),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await Db.instance.closeEnquiry(e.id);
                    if (context.mounted) context.toast(context.trNow('enquiryClosed'));
                  }
                },
                child: Text(context.tr('closeEnquiry'), style: TextStyle(color: K.error, fontWeight: FontWeight.w700)),
              ),
            ],
          ]),
        );
      },
    );
  }
}
