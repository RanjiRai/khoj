import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Crimson header used on Log in (compact, so error states still fit).
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, required this.subtitle, this.onBack});
  final String title;
  final String subtitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        height: 172 + top,
        color: K.crimson,
        child: Stack(children: [
          Positioned(
            right: -40,
            top: -40,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFBC3048))),
            ),
          ),
          Positioned(
            right: 10,
            top: 10,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFBC3048))),
            ),
          ),
          Positioned(top: top + 4, left: 4, child: KBackButton(color: K.white, onPressed: onBack)),
          Positioned(
            left: 24,
            right: 24,
            bottom: 20,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const KhojLogo(size: 40, radius: 12),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontSize: 28, height: 1, fontWeight: FontWeight.w800, color: K.white)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(fontSize: 15, color: Color(0xFFF6D9DD))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: K.errorSoft, borderRadius: K.r14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, color: K.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: TextStyle(color: K.error, fontWeight: FontWeight.w700, fontSize: 14)),
          ),
        ]),
      );
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Divider(color: K.line2)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(context.tr('or'), style: TextStyle(color: K.muted2, fontSize: 13)),
        ),
        Expanded(child: Divider(color: K.line2)),
      ]);
}

class GoogleBadge extends StatelessWidget {
  const GoogleBadge({super.key});

  /// Google's official "G" mark, downloaded from Google's branding page
  /// (developers.google.com/identity/branding-guidelines) and saved as
  /// assets/images/google_g.png. Until that file is added, a plain "G" is shown.
  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/google_g.png',
        width: 22,
        height: 22,
        fit: BoxFit.contain,
        semanticLabel: 'Google',
        errorBuilder: (_, __, ___) => Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: K.surface, shape: BoxShape.circle, border: Border.all(color: K.line2, width: 1.5)),
          child: Text('G', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: K.ink, height: 1)),
        ),
      );
}
