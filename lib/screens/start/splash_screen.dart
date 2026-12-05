import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    final auth = context.read<AuthController>();
    // Wait (max ~6 s) for Firebase to restore any saved session.
    for (var i = 0; i < 60 && (!auth.ready || auth.loadingProfile); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    final app = context.read<AppState>();
    if (!app.onboardingSeen) {
      context.go('/welcome');
    } else {
      context.go(homeRouteFor(auth, app));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.crimson,
      body: Stack(children: [
        Positioned(
          left: -80,
          top: -80,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFBC3048))),
          ),
        ),
        Positioned(
          right: -60,
          bottom: 80,
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFBC3048))),
          ),
        ),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 12))],
              ),
              child: const KhojLogo(size: 116, radius: 34),
            ),
            const SizedBox(height: 24),
            const Wordmark(size: 40, color: K.white),
            const SizedBox(height: 8),
            Text(context.tr('tagline'), style: const TextStyle(color: Color(0xFFF6D9DD), fontSize: 15)),
            const Text('नेपालको सामग्री बजार', style: TextStyle(color: Color(0xFFF6D9DD), fontSize: 13)),
          ]),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 48,
          child: Center(
            child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: K.white)),
          ),
        ),
      ]),
    );
  }
}
