import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/extras_db.dart';
import 'common.dart';

/// ★★★★☆
class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.size = 16});
  final num rating;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i ? Icons.star_rounded : (rating >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: K.ochre,
          ),
      ]);
}

/// One review: stars, text, buyer first name, material, time.
class ReviewTile extends StatelessWidget {
  const ReviewTile(this.r, {super.key, this.trailing});
  final Review r;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final first = r.buyerName.trim().split(' ').first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: K.chipBg,
          child: Text(first.isEmpty ? 'B' : first[0].toUpperCase(), style: TextStyle(color: K.ink, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Stars(r.rating, size: 15),
              const SizedBox(width: 8),
              Flexible(
                child: Text('${first.isEmpty ? context.tr('buyer') : first} · ${timeAgo(r.updatedAt)}',
                    style: T.tiny, overflow: TextOverflow.ellipsis),
              ),
            ]),
            if (r.text.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(r.text, style: T.body.copyWith(fontSize: 14.5)),
            ],
            if (r.listingName.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text('${context.tr('reviewFor')} ${r.listingName}', style: T.tiny),
            ],
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Reviews card for a supplier: average + latest reviews.
class ReviewsSection extends StatelessWidget {
  const ReviewsSection({super.key, required this.supplier, this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 16), this.limit = 10});
  final Supplier supplier;
  final EdgeInsets margin;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final s = supplier;
    return KCard(
      margin: margin,
      child: StreamBuilder<List<Review>>(
        stream: ExtrasDb.instance.reviewsOf(s.id, limit: limit),
        builder: (context, snap) {
          final list = snap.data ?? const <Review>[];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(s.reviews == 0 ? '–' : s.rating.toStringAsFixed(1),
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: K.ink, height: 1)),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Stars(s.rating, size: 18),
                Text(
                  s.reviews == 0 ? context.tr('noReviewsYet') : '${s.reviews} ${context.tr('reviews')}',
                  style: T.small,
                ),
              ]),
            ]),
            if (s.reviews == 0) ...[
              const SizedBox(height: 8),
              Text(context.tr('reviewsHowTo'), style: T.small),
            ],
            if (snap.hasError) Text(firestoreError(snap.error), style: TextStyle(color: K.error)),
            for (var i = 0; i < list.length; i++) ...[
              if (i > 0) Divider(height: 1, color: K.line),
              ReviewTile(list[i]),
            ],
          ]);
        },
      ),
    );
  }
}

/// Buyer: "Rate this supplier" — shown on a replied / closed enquiry.
class RateSupplierCard extends StatelessWidget {
  const RateSupplierCard({super.key, required this.enquiry});
  final Enquiry enquiry;

  @override
  Widget build(BuildContext context) => StreamBuilder<Review?>(
        stream: ExtrasDb.instance.myReview(enquiry.supplierId),
        builder: (context, snap) {
          final mine = snap.data;
          return Material(
            color: K.ochreSoft,
            borderRadius: K.r16,
            child: InkWell(
              borderRadius: K.r16,
              onTap: () => showReviewSheet(context, enquiry: enquiry, existing: mine),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Icon(Icons.star_rounded, color: K.ochre, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        mine == null ? '${context.tr('rateSupplier')} ${enquiry.supplierName}' : context.tr('yourReview'),
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: K.ochreText),
                      ),
                      const SizedBox(height: 2),
                      mine == null
                          ? Text(context.tr('rateSupplierSub'), style: TextStyle(fontSize: 13, color: K.ochreText))
                          : Row(children: [
                              Stars(mine.rating, size: 16),
                              const SizedBox(width: 6),
                              Text(context.tr('tapToEdit'), style: TextStyle(fontSize: 13, color: K.ochreText)),
                            ]),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: K.ochreText),
                ]),
              ),
            ),
          );
        },
      );
}

Future<void> showReviewSheet(BuildContext context, {required Enquiry enquiry, Review? existing}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _ReviewSheet(enquiry: enquiry, existing: existing),
      ),
    );

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.enquiry, this.existing});
  final Enquiry enquiry;
  final Review? existing;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late int _rating = widget.existing?.rating ?? 0;
  late final _text = TextEditingController(text: widget.existing?.text ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_rating == 0) {
      context.toast(context.trNow('chooseStars'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final me = context.read<AuthController>().profile;
      await ExtrasDb.instance.saveReview(
        supplierId: widget.enquiry.supplierId,
        enquiryId: widget.enquiry.id,
        listingName: widget.enquiry.listingName,
        buyerName: me?.name ?? widget.enquiry.buyerName,
        rating: _rating,
        text: _text.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      context.toast(context.trNow('reviewThanks'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['', 'rate1', 'rate2', 'rate3', 'rate4', 'rate5'];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${context.tr('rateSupplier')} ${widget.enquiry.supplierName}', style: T.h2),
          Text(widget.enquiry.listingName, style: T.small),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 42,
                onPressed: () => setState(() => _rating = i),
                icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: K.ochre),
              ),
          ]),
          Center(child: Text(_rating == 0 ? ' ' : context.tr(labels[_rating]), style: T.h3)),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            maxLines: 4,
            maxLength: 500,
            decoration: kInput(hint: context.tr('reviewHint')),
          ),
          const SizedBox(height: 6),
          Text(context.tr('reviewPublic'), style: T.tiny),
          const SizedBox(height: 14),
          KButton(
            label: _busy ? context.tr('sending') : context.tr(widget.existing == null ? 'postReview' : 'updateReview'),
            loading: _busy,
            onPressed: _save,
          ),
        ]),
      ),
    );
  }
}
