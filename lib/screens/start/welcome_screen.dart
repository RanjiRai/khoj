import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

const _collage = [
  'construction', 'electronics', 'plastics', 'textiles',
  'machinery', 'chemicals', 'agriculture', 'packaging',
];

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: K.cream,
      body: Column(children: [
        _Hero(),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 22, 24, 12), children: [
            Text(context.tr('welcomeH1a'), style: T.h1),
            Text(context.tr('welcomeH1b'), style: T.h1.copyWith(color: K.crimson)),
            const SizedBox(height: 6),
            Text(context.tr('welcomeSub'), style: T.body.copyWith(color: K.muted)),
            const SizedBox(height: 16),
            Row(children: [
              _Prop(icon: Icons.verified_user_outlined, bg: K.greenSoft, fg: K.green, text: context.tr('propVerified')),
              const SizedBox(width: 8),
              _Prop(icon: Icons.place_outlined, bg: K.ochreSoft, fg: K.ochreText, text: context.tr('propNear')),
              const SizedBox(width: 8),
              _Prop(icon: Icons.payments_outlined, bg: K.crimsonSoft, fg: K.crimson, text: context.tr('propNpr')),
            ]),
            const SizedBox(height: 18),
            Text('CHOOSE YOUR LANGUAGE · भाषा छान्नुहोस्', style: T.label),
            const SizedBox(height: 8),
            Row(children: [
              _LangCard(title: 'English', sub: 'Continue in English', on: !app.isNepali, onTap: () => app.setLang('en')),
              const SizedBox(width: 10),
              _LangCard(title: 'नेपाली', sub: 'नेपालीमा जारी राख्नुहोस्', on: app.isNepali, onTap: () => app.setLang('ne')),
            ]),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
            child: Column(children: [
              KButton(
                label: context.tr('getStarted'),
                icon: Icons.arrow_forward,
                style: KButtonStyle.dark,
                onPressed: () => context.go('/onboarding'),
              ),
              const SizedBox(height: 10),
              _HaveAccount(onTap: () async {
                await context.read<AppState>().setOnboardingSeen();
                if (context.mounted) context.go('/login');
              }),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    Widget col(List<String> imgs, double dy) => Transform.translate(
          offset: Offset(0, dy),
          child: Column(
            children: [
              for (final i in imgs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AssetPhoto('categories/$i', width: 118, height: 150, radius: 22),
                ),
            ],
          ),
        );
    return SizedBox(
      height: 330 + top,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: K.crimson),
          OverflowBox(
            maxWidth: 560,
            maxHeight: 700,
            child: Transform.rotate(
              angle: -0.16,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                col(_collage.sublist(0, 3), -40),
                const SizedBox(width: 12),
                col(_collage.sublist(3, 6), -110),
                const SizedBox(width: 12),
                col([..._collage.sublist(6, 8), _collage[0]], -20),
                const SizedBox(width: 12),
                col(_collage.sublist(1, 4), -90),
              ]),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x407E0D20), Color(0x8CA3122A), K.crimson],
                stops: [0, 0.45, 0.88],
              ),
            ),
          ),
          Positioned(top: top + 12, left: 18, child: const LangPill(onDark: true)),
          Positioned(
            top: top + 50,
            right: 18,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
              decoration: BoxDecoration(color: K.surface.withValues(alpha: 0.95), borderRadius: K.r16, boxShadow: K.shadow(0.3)),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: K.greenSoft, borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.verified_user_outlined, size: 17, color: K.green),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('chipVerified'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  Text(context.tr('chipChecked'), style: TextStyle(fontSize: 11, color: K.muted)),
                ]),
              ]),
            ),
          ),
          Positioned(
            left: 24,
            bottom: 24,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const KhojLogo(size: 46, radius: 15),
                const SizedBox(width: 10),
                const Wordmark(size: 32, color: K.white),
              ]),
              const SizedBox(height: 6),
              Text(context.tr('tagline'),
                  style: const TextStyle(color: Color(0xFFF6E3E3), fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Prop extends StatelessWidget {
  const _Prop({required this.icon, required this.bg, required this.fg, required this.text});
  final IconData icon;
  final Color bg;
  final Color fg;
  final String text;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 11),
          decoration: BoxDecoration(color: K.surface, borderRadius: K.r16, border: Border.all(color: K.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 16, color: fg),
            ),
            const SizedBox(height: 6),
            Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.2)),
          ]),
        ),
      );
}

class _LangCard extends StatelessWidget {
  const _LangCard({required this.title, required this.sub, required this.on, required this.onTap});
  final String title;
  final String sub;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: on ? K.selectSoft : K.surface,
              borderRadius: K.r18,
              border: Border.all(color: on ? K.crimson : K.line2, width: 2),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(sub, style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (on) Icon(Icons.check_circle, color: K.crimson, size: 22),
            ]),
          ),
        ),
      );
}

class _HaveAccount extends StatelessWidget {
  const _HaveAccount({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(context.tr('haveAccount'), style: TextStyle(fontSize: 15, color: K.muted)),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: onTap,
          child: Text(context.tr('logIn'),
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: K.crimson, decoration: TextDecoration.underline)),
        ),
      ]);
}
