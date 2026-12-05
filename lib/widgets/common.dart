import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../models/models.dart';

extension Tr on BuildContext {
  /// Translate inside build() — rebuilds when the language changes.
  String tr(String key) => watch<AppState>().t(key);

  /// Translate inside callbacks (no rebuild subscription).
  String trNow(String key) => read<AppState>().t(key);

  bool get isNepali => watch<AppState>().isNepali;

  void toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: error ? K.error : K.ink,
        behavior: SnackBarBehavior.floating,
      ));
  }
}

final _npr = NumberFormat.decimalPattern('en_IN');
String npr(num v) => 'NPR ${_npr.format(v)}';

String priceText(Listing l) {
  if (l.priceOnRequest) return 'Request a quote';
  final lo = l.price!;
  final hi = l.priceMax;
  if (hi == null || hi == lo) return '${npr(lo)} /${l.unit}';
  return 'NPR ${_npr.format(lo)}–${_npr.format(hi)} /${l.unit}';
}

String timeAgo(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  if (diff.inDays == 1) return 'yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return DateFormat('d MMM').format(d);
}

String updatedLabel(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inHours < 24 && DateTime.now().day == d.day) return 'today';
  if (diff.inDays <= 1) return 'yesterday';
  return '${diff.inDays} days ago';
}

// ---------------------------------------------------------------- brand
class KhojLogo extends StatelessWidget {
  const KhojLogo({super.key, this.size = 44, this.radius});
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius ?? size * 0.3),
        child: Image.asset('assets/images/logo.png', width: size, height: size, fit: BoxFit.cover),
      );
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 30, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(text: 'Khoj ', style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color ?? K.ink, height: 1)),
        TextSpan(
            text: 'खोज',
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: K.ochreLight, height: 1)),
      ]));
}

// ---------------------------------------------------------------- buttons
class KButton extends StatelessWidget {
  const KButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.loading = false,
    this.style = KButtonStyle.primary,
    this.height = 54,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leading;
  final bool loading;
  final KButtonStyle style;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (style) {
      KButtonStyle.primary => (K.crimson, K.white, K.crimson),
      KButtonStyle.dark => (K.inkBg, K.white, K.inkBg),
      KButtonStyle.outline => (K.surface, K.ink, K.ink),
      KButtonStyle.soft => (K.crimsonSoft, K.crimson, K.crimsonSoft),
    };
    final disabled = onPressed == null || loading;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
        else if (leading != null)
          leading!
        else if (icon != null)
          Icon(icon, size: 19, color: fg),
        if (loading || leading != null || icon != null) const SizedBox(width: 9),
        Flexible(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
        ),
      ],
    );
    return Opacity(
      opacity: disabled && !loading ? 0.5 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: K.r18,
          side: BorderSide(color: border, width: style == KButtonStyle.outline ? 1.5 : 0),
        ),
        child: InkWell(
          borderRadius: K.r18,
          onTap: disabled ? null : onPressed,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}

enum KButtonStyle { primary, dark, outline, soft }

// ---------------------------------------------------------------- inputs
InputDecoration kInput({String? hint, IconData? icon, Widget? suffix, String? prefixText}) {
  OutlineInputBorder b(Color c, [double w = 1.5]) =>
      OutlineInputBorder(borderRadius: K.r14, borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: K.muted2, fontSize: 16),
    prefixIcon: icon == null ? null : Icon(icon, size: 20, color: K.muted2),
    prefixText: prefixText,
    suffixIcon: suffix,
    filled: true,
    fillColor: K.surface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: b(K.line2),
    focusedBorder: b(K.crimson, 2),
    errorBorder: b(K.error),
    focusedErrorBorder: b(K.error, 2),
    errorStyle: TextStyle(color: K.error, fontWeight: FontWeight.w600, fontSize: 13),
    errorMaxLines: 2,
  );
}

class KField extends StatefulWidget {
  const KField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.icon,
    this.keyboardType,
    this.password = false,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.maxLines = 1,
    this.prefixText,
    this.autofillHints,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool password;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final int maxLines;
  final String? prefixText;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;

  @override
  State<KField> createState() => _KFieldState();
}

class _KFieldState extends State<KField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
        const SizedBox(height: 5),
        TextFormField(
          controller: widget.controller,
          keyboardType: widget.keyboardType,
          obscureText: widget.password && _hidden,
          validator: widget.validator,
          textInputAction: widget.textInputAction,
          maxLines: widget.password ? 1 : widget.maxLines,
          autofillHints: widget.autofillHints,
          onFieldSubmitted: widget.onSubmitted,
          style: TextStyle(fontSize: 16, color: K.ink),
          decoration: kInput(
            hint: widget.hint,
            icon: widget.icon,
            prefixText: widget.prefixText,
            suffix: widget.password
                ? IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        color: K.muted, size: 20),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

String? validateEmail(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Enter your email address.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Enter a valid email address.';
  return null;
}

String? validatePassword(String? v) {
  if ((v ?? '').isEmpty) return 'Please enter your password.';
  return null;
}

String? validateNewPassword(String? v) {
  if ((v ?? '').length < 8) return 'Use at least 8 characters.';
  return null;
}

String? validateNepalPhone(String? v) {
  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return 'Enter your mobile number.';
  if (!RegExp(r'^9[78]\d{8}$').hasMatch(digits)) return 'Enter a 10-digit number starting with 97 or 98.';
  return null;
}

// ---------------------------------------------------------------- switches
class RoleSwitch extends StatelessWidget {
  const RoleSwitch({super.key, required this.value, required this.onChanged, required this.label});
  final Role value;
  final ValueChanged<Role> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    Widget seg(Role r, String text, IconData icon) {
      final on = r == value;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: GestureDetector(
            onTap: () => onChanged(r),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 42,
              decoration: BoxDecoration(
                color: on ? K.white : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: on ? K.shadow(0.12) : null,
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 17, color: on ? (r == Role.buyer ? K.crimson : K.ink) : K.muted),
                const SizedBox(width: 7),
                Text(text,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        color: on ? (r == Role.buyer ? K.crimson : K.ink) : K.muted)),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label.toUpperCase(), style: T.label),
      const SizedBox(height: 5),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r14),
        child: Row(children: [
          seg(Role.buyer, context.tr('buyer'), Icons.person_outline),
          const SizedBox(width: 4),
          seg(Role.supplier, context.tr('supplier'), Icons.storefront_outlined),
        ]),
      ),
    ]);
  }
}

class LangPill extends StatelessWidget {
  const LangPill({super.key, this.onDark = false});
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Widget seg(String code, String text) {
      final on = app.lang == code;
      return GestureDetector(
        onTap: () => app.setLang(code),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? K.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(text,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: on ? K.crimson : (onDark ? K.white : K.muted))),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: onDark ? Colors.black.withValues(alpha: 0.22) : K.chipBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('en', 'EN'), seg('ne', 'ने')]),
    );
  }
}

// ---------------------------------------------------------------- badges & labels
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, Color? bg, Color? fg, this.icon})
      : _bg = bg,
        _fg = fg;
  final String text;
  final Color? _bg;
  final Color? _fg;
  final IconData? icon;

  Color get bg => _bg ?? K.crimsonSoft;
  Color get fg => _fg ?? K.crimson;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
        ]),
      );
}

class VerifiedPill extends StatelessWidget {
  const VerifiedPill({super.key, required this.verified});
  final bool verified;

  @override
  Widget build(BuildContext context) => verified
      ? Pill(context.tr('verified'), bg: K.greenSoft, fg: K.green, icon: Icons.verified_outlined)
      : Pill(context.tr('pending'), bg: K.ochreSoft, fg: K.ochreText, icon: Icons.schedule);
}

class StockLabel extends StatelessWidget {
  const StockLabel(this.stock, {super.key, this.updated});
  final Stock stock;
  final DateTime? updated;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (stock) {
      Stock.inStock => (context.tr('inStock'), K.green),
      Stock.low => (context.tr('lowStock'), K.ochre),
      Stock.out => (context.tr('outOfStock'), K.error),
    };
    return Text.rich(TextSpan(children: [
      TextSpan(text: '● $text', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
      if (updated != null)
        TextSpan(text: ' · ${updatedLabel(updated)}', style: TextStyle(fontSize: 12, color: K.muted)),
    ]));
  }
}

class PriceLabel extends StatelessWidget {
  const PriceLabel(this.listing, {super.key, this.size = 16});
  final Listing listing;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        listing.priceOnRequest ? context.tr('requestQuote') : priceText(listing),
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          color: listing.priceOnRequest ? K.blue : K.crimson,
        ),
      );
}

/// Supplier logo placeholder: initials in a soft tinted square (companies upload their own logo later).
class SupplierAvatar extends StatelessWidget {
  const SupplierAvatar(this.initials, {super.key, this.size = 48});
  final String initials;
  final double size;

  static List<(Color, Color)> get _palette => [
        (K.crimsonSoft, K.crimson),
        (K.ochreSoft, K.ochreText),
        (K.blueSoft, K.blue),
        (K.greenSoft, K.green),
        (K.chipBg, K.ink),
      ];

  @override
  Widget build(BuildContext context) {
    final i = initials.codeUnits.fold<int>(0, (a, b) => a + b) % _palette.length;
    final (bg, fg) = _palette[i];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Text(initials,
          style: TextStyle(fontSize: size * 0.34, fontWeight: FontWeight.w800, color: fg, letterSpacing: 0.3)),
    );
  }
}

class AssetPhoto extends StatelessWidget {
  const AssetPhoto(this.imageKey, {super.key, this.width, this.height, this.radius = 14, this.fit = BoxFit.cover});
  final String imageKey;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          assetFor(imageKey),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => Container(
            width: width,
            height: height,
            color: K.chipBg,
            alignment: Alignment.center,
            child: Icon(Icons.inventory_2_outlined, color: K.muted2),
          ),
        ),
      );
}

// ---------------------------------------------------------------- layout helpers
class KCard extends StatelessWidget {
  const KCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap, this.margin});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        decoration: BoxDecoration(
          color: K.surface,
          borderRadius: K.r18,
          border: Border.all(color: K.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: K.r18,
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.padding});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding ?? const EdgeInsets.fromLTRB(20, 20, 20, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(title, style: T.h2)),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.crimson)),
            ),
        ]),
      );
}

class KBackButton extends StatelessWidget {
  const KBackButton({super.key, this.color, this.onPressed});
  final Color? color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: context.tr('back'),
        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: color ?? K.ink),
        onPressed: onPressed ?? () => goBack(context),
      );
}

/// Back that never gets stuck: goes to the previous page, or — if this page was
/// opened directly — to the start page of the current area (buyer Home / supplier Dashboard).
void goBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  String path = '';
  try {
    path = GoRouterState.of(context).uri.path;
  } catch (_) {}
  context.go(path.startsWith('/sp') ? '/sp/home' : '/home');
}

class KAppBar extends StatelessWidget implements PreferredSizeWidget {
  const KAppBar({super.key, required this.title, this.subtitle, this.actions, this.showBack = true});
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: K.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: showBack ? const KBackButton() : null,
        titleSpacing: showBack ? 0 : 20,
        toolbarHeight: 64,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: T.h2, overflow: TextOverflow.ellipsis),
          if (subtitle != null) Text(subtitle!, style: T.small, overflow: TextOverflow.ellipsis),
        ]),
        actions: actions,
      );
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator(color: K.crimson)));
}

class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, this.message, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: K.crimsonSoft, shape: BoxShape.circle),
              child: Icon(icon, color: K.crimson, size: 32),
            ),
            const SizedBox(height: 14),
            Text(title, style: T.h3.copyWith(fontSize: 18), textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, style: T.body, textAlign: TextAlign.center),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              KButton(label: action!, onPressed: onAction, expand: false, style: KButtonStyle.dark, height: 48),
            ],
          ]),
        ),
      );
}

/// Friendly message for Firestore errors (e.g. missing rules or index).
/// A message to show for an error from the Khoj server (the name is kept from the Firestore days).
String firestoreError(Object? e) {
  if (e is ApiException) return e.message; // the server already wrote a friendly message
  final s = '$e';
  if (s.contains('SocketException') || s.contains('ClientException') || s.contains('XMLHttpRequest') || s.contains('Connection refused')) {
    return Api.serverDownMessage;
  }
  return 'Something went wrong: $s';
}
