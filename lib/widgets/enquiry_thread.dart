import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../core/tx.dart';
import '../models/models.dart';
import '../services/account_db.dart';
import 'common.dart';

/// The quote card: price, delivery time and transport cost from the supplier.
class QuoteDetails extends StatelessWidget {
  const QuoteDetails(this.e, {super.key});
  final Enquiry e;

  bool get hasAny => e.quotePrice != null || e.quoteDays != null || e.transportCost != null;

  @override
  Widget build(BuildContext context) {
    if (!hasAny) return const SizedBox.shrink();
    Widget cell(String label, String value, {bool red = false}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: K.cream, borderRadius: K.r12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: T.tiny),
              Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: red ? K.crimson : K.ink)),
            ]),
          ),
        );
    final days = e.quoteDays;
    return Row(children: [
      cell(tx('Price'), e.quotePrice == null ? '—' : '${npr(e.quotePrice!)}/${e.unit}', red: true),
      const SizedBox(width: 8),
      cell(tx('Delivery'), days == null ? '—' : '$days ${days == 1 ? tx('day') : tx('days')}'),
      const SizedBox(width: 8),
      cell(tx('Transport'), e.transportCost == null ? '—' : (e.transportCost == 0 ? tx('Free') : npr(e.transportCost!))),
    ]);
  }
}

/// Conversation between buyer and supplier on one enquiry, with a box to write a new message.
class EnquiryThread extends StatefulWidget {
  const EnquiryThread({super.key, required this.enquiry, required this.asSupplier, required this.myName});
  final Enquiry enquiry;
  final bool asSupplier;
  final String myName;

  @override
  State<EnquiryThread> createState() => _EnquiryThreadState();
}

class _EnquiryThreadState extends State<EnquiryThread> {
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.length < 2) return;
    setState(() => _busy = true);
    try {
      await AccountDb.instance.sendMessage(widget.enquiry, fromSupplier: widget.asSupplier, senderName: widget.myName, text: t);
      _text.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      if (mounted) context.toast(firestoreError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.enquiry;
    final closed = e.status == EnquiryStatus.closed;
    final fmt = DateFormat('d MMM, h:mm a');
    return StreamBuilder<List<EnquiryMessage>>(
      stream: AccountDb.instance.messages(e.id),
      builder: (context, snap) {
        final list = snap.data ?? const <EnquiryMessage>[];
        if (closed && list.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tx('CONVERSATION'), style: T.label),
          const SizedBox(height: 6),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                widget.asSupplier
                    ? tx('Messages with the buyer appear here.')
                    : tx('Have a question about the quote? Write to the supplier here.'),
                style: T.small,
              ),
            ),
          for (final m in list)
            Align(
              alignment: m.fromSupplier == widget.asSupplier ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: m.fromSupplier == widget.asSupplier ? K.crimsonSoft : K.surface,
                  borderRadius: K.r14,
                  border: Border.all(color: K.line),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    m.fromSupplier == widget.asSupplier
                        ? tx('You')
                        : (m.senderName.isEmpty ? (m.fromSupplier ? e.supplierName : e.buyerName) : m.senderName),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: K.muted),
                  ),
                  Text(m.text, style: TextStyle(fontSize: 15, height: 1.35, color: K.ink)),
                  if (m.createdAt != null) Text(fmt.format(m.createdAt!), style: T.tiny),
                ]),
              ),
            ),
          if (!closed)
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textInputAction: TextInputAction.newline,
                  decoration: kInput(hint: widget.asSupplier ? tx('Message the buyer…') : tx('Message the supplier…')).copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 52,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _send,
                  style: FilledButton.styleFrom(
                    backgroundColor: K.crimson,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: K.r14),
                  ),
                  child: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: K.white))
                      : Icon(Icons.send, color: K.white, semanticLabel: tx('Send')),
                ),
              ),
            ]),
        ]);
      },
    );
  }
}
