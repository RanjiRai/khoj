import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pager = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _finish(String route) async {
    await context.read<AppState>().setOnboardingSeen();
    if (mounted) context.go(route);
  }

  void _next() => _pager.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 16, 0),
            child: Row(children: [
              KBackButton(
                onPressed: () => _page == 0
                    ? context.go('/welcome')
                    : _pager.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
              ),
              Expanded(
                child: Row(children: [
                  for (var i = 0; i < 3; i++) ...[
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 5,
                        decoration: BoxDecoration(
                          color: i <= _page ? K.crimson : K.line2,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    if (i < 2) const SizedBox(width: 6),
                  ],
                ]),
              ),
              const SizedBox(width: 12),
              if (_page < 2)
                GestureDetector(
                  onTap: () => _finish('/login'),
                  child: Text(context.tr('skip'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: K.crimson)),
                )
              else
                const SizedBox(width: 34),
            ]),
          ),
          Expanded(
            child: PageView(
              controller: _pager,
              onPageChanged: (p) => setState(() => _page = p),
              children: [
                _Page(
                  kicker: context.tr('obKicker1'),
                  kickerBg: K.crimsonSoft,
                  kickerFg: K.crimson,
                  h1a: context.tr('ob1a'),
                  h1b: context.tr('ob1b'),
                  body: context.tr('ob1body'),
                  art: const _SearchArt(),
                ),
                _Page(
                  kicker: context.tr('obKicker2'),
                  kickerBg: K.ochreSoft,
                  kickerFg: K.ochreText,
                  h1a: context.tr('ob2a'),
                  h1b: context.tr('ob2b'),
                  body: context.tr('ob2body'),
                  art: const _TrustArt(),
                ),
                _Page(
                  kicker: context.tr('obKicker3'),
                  kickerBg: K.ink,
                  kickerFg: K.ochreLight,
                  h1a: context.tr('ob3a'),
                  h1b: context.tr('ob3b'),
                  body: context.tr('ob3body'),
                  art: const _EnquireArt(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
            child: _page < 2
                ? KButton(label: context.tr('next'), icon: Icons.arrow_forward, style: KButtonStyle.dark, onPressed: _next)
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr('howUse'), style: T.label),
                    const SizedBox(height: 8),
                    Row(children: [
                      _Choice(
                        bg: K.crimson,
                        icon: Icons.search,
                        title: context.tr('wantBuy'),
                        sub: context.tr('wantBuySub'),
                        onTap: () => _finish('/signup'),
                      ),
                      const SizedBox(width: 10),
                      _Choice(
                        bg: K.inkBg,
                        icon: Icons.storefront_outlined,
                        title: context.tr('wantSell'),
                        sub: context.tr('wantSellSub'),
                        onTap: () => _finish('/supplier-signup'),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Center(
                      child: GestureDetector(
                        onTap: () => _finish('/login'),
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${context.tr('haveAccount')} ', style: TextStyle(color: K.muted, fontSize: 15)),
                          TextSpan(
                            text: context.tr('logIn'),
                            style: TextStyle(
                                color: K.crimson, fontWeight: FontWeight.w700, fontSize: 15, decoration: TextDecoration.underline),
                          ),
                        ])),
                      ),
                    ),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.kicker,
    required this.kickerBg,
    required this.kickerFg,
    required this.h1a,
    required this.h1b,
    required this.body,
    required this.art,
  });

  final String kicker;
  final Color kickerBg;
  final Color kickerFg;
  final String h1a;
  final String h1b;
  final String body;
  final Widget art;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        children: [
          SizedBox(height: 330, child: art),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: kickerBg, borderRadius: BorderRadius.circular(13)),
                  child: Text(kicker,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: kickerFg)),
                ),
                const Spacer(),
                const LangPill(),
              ]),
              const SizedBox(height: 12),
              Text(h1a, style: T.h1.copyWith(fontSize: 30)),
              Text(h1b, style: T.h1.copyWith(fontSize: 30, color: K.crimson)),
              const SizedBox(height: 8),
              Text(body, style: T.body.copyWith(fontSize: 16)),
            ]),
          ),
        ],
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.bg, required this.icon, required this.title, required this.sub, required this.onTap});
  final Color bg;
  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: bg,
          borderRadius: K.r18,
          child: InkWell(
            borderRadius: K.r18,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: K.surface.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: K.white),
                ),
                const SizedBox(height: 8),
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: K.white, height: 1.1)),
                const SizedBox(height: 3),
                Text(sub, style: const TextStyle(fontSize: 12, color: Color(0xFFF1E3DA), height: 1.2)),
              ]),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------- illustrations
class _SearchArt extends StatelessWidget {
  const _SearchArt();

  @override
  Widget build(BuildContext context) {
    const cats = ['construction', 'electronics', 'plastics', 'textiles', 'machinery', 'chemicals', 'agriculture', 'packaging'];
    final names = context.isNepali
        ? ['निर्माण', 'इलेक्ट्रोनिक्स', 'प्लास्टिक', 'कपडा', 'मेसिनरी', 'रसायन', 'कृषि', 'प्याकेजिङ']
        : ['Construction', 'Electronics', 'Plastics', 'Textiles', 'Machinery', 'Chemicals', 'Agriculture', 'Packaging'];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: BorderRadius.circular(32)),
      child: Column(children: [
        Container(
          height: 56,
          padding: const EdgeInsets.fromLTRB(16, 0, 7, 0),
          decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, boxShadow: K.shadow(0.12)),
          child: Row(children: [
            Icon(Icons.search, color: K.ink),
            const SizedBox(width: 10),
            const Expanded(child: Text('TMT rod 12mm', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: K.crimson, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.mic_none, color: K.white),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: GridView.count(
            crossAxisCount: 4,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            childAspectRatio: 0.92,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < 8; i++)
                Container(
                  decoration: BoxDecoration(color: K.surface, borderRadius: K.r16),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    Expanded(child: AssetPhoto('categories/${cats[i]}', width: double.infinity, radius: 0)),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Text(names[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _TrustArt extends StatelessWidget {
  const _TrustArt();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: K.ochreSoft, borderRadius: BorderRadius.circular(32)),
        child: Stack(children: [
          Positioned(
            left: 40,
            right: 40,
            top: 40,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: K.surface, borderRadius: BorderRadius.circular(24), boxShadow: K.shadow(0.18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const AssetPhoto('materials/rebar', height: 120, width: double.infinity, radius: 16),
                const SizedBox(height: 10),
                const Text('TMT Steel Rod 12mm', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('NPR 98–105 /kg', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: K.crimson)),
                Divider(color: K.line, height: 16),
                Row(children: [
                  SupplierAvatar('HS', size: 30),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Himalayan Steels · Balaju', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  ),
                  Text('★ 4.6', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: K.ochre)),
                ]),
              ]),
            ),
          ),
          Positioned(left: 14, top: 150, child: _Tag(context.tr('inStock'), K.greenSoft, K.green, -0.1)),
          Positioned(right: 12, top: 22, child: _Tag(context.tr('updatedToday'), K.white, K.ink, 0.08)),
          Positioned(right: 16, bottom: 18, child: _Tag(context.tr('verifiedByKhoj'), K.green, K.white, -0.05)),
        ]),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.bg, this.fg, this.angle);
  final String text;
  final Color bg;
  final Color fg;
  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: angle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: bg, borderRadius: K.r14, boxShadow: K.shadow(0.15)),
          child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: fg)),
        ),
      );
}

class _EnquireArt extends StatelessWidget {
  const _EnquireArt();

  @override
  Widget build(BuildContext context) {
    Widget step(int state, String label, String time) {
      final dot = switch (state) {
        2 => Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: K.green, shape: BoxShape.circle),
            child: const Icon(Icons.check, size: 13, color: K.white)),
        1 => Container(width: 22, height: 22, decoration: BoxDecoration(color: K.ochre, shape: BoxShape.circle)),
        _ => Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: K.line2, width: 2))),
      };
      return SizedBox(
        height: 34,
        child: Row(children: [
          dot,
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: state == 0 ? K.muted2 : K.ink)),
          ),
          Text(time, style: T.tiny),
        ]),
      );
    }

    return Container(
      decoration: BoxDecoration(color: K.inkBg, borderRadius: BorderRadius.circular(32)),
      child: Stack(children: [
        Positioned(
          left: 24,
          right: 24,
          top: 30,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: K.surface, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('yourEnquiry').toUpperCase(), style: T.label.copyWith(fontSize: 11)),
              const Text('TMT Rod 12mm · 2,000 kg', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              step(2, context.tr('stSent'), '9:02'),
              step(2, context.tr('stOpened'), '9:40'),
              step(1, context.tr('stReplied'), '10:15'),
              step(0, context.tr('stClosed'), '—'),
            ]),
          ),
        ),
        Positioned(
          right: 18,
          bottom: 24,
          child: Transform.rotate(
            angle: -0.035,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: K.ochre, borderRadius: K.r16, boxShadow: K.shadow(0.35)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.notifications_none, size: 17, color: K.ink),
                const SizedBox(width: 6),
                Text(context.tr('newQuoteDemo'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: K.ink)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
