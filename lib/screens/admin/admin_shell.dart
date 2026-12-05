import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../services/admin_db.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

/// Admin portal colours (from the admin design).
class KA {
  KA._();
  static const page = Color(0xFFF5F0EA); // content background
  static const side = Color(0xFF2A1E17); // side menu
  static const sideText = Color(0xFFD9CBBE);
  static const sideMuted = Color(0xFFBFAE9F);
  static const sideLine = Color(0xFF47362C);
  static const gold = Color(0xFFF2C27A);
  static const rowLine = Color(0xFFF3EBE1);
  static const searchBg = Color(0xFFF5F0EA);
  static const greySoft = Color(0xFFEDE7E1);
}

/// Admin menu: (path, label, icon). Order follows the design.
const adminMenu = [
  ('/admin', 'Dashboard', Icons.home_outlined),
  ('/admin/users', 'Users', Icons.people_outline),
  ('/admin/suppliers', 'Suppliers', Icons.storefront_outlined),
  ('/admin/listings', 'Materials', Icons.inventory_2_outlined),
  ('/admin/categories', 'Categories', Icons.grid_view_outlined),
  ('/admin/enquiries', 'Enquiries', Icons.chat_bubble_outline),
  ('/admin/reports', 'Reports', Icons.bar_chart_rounded),
  ('/admin/settings', 'Settings', Icons.settings_outlined),
];

/// Desktop layout: dark side menu + page. On narrow windows the menu moves into a drawer.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final menu = _SideMenu(location: location);
    return Scaffold(
      backgroundColor: KA.page,
      drawer: wide ? null : Drawer(backgroundColor: KA.side, child: menu),
      appBar: wide
          ? null
          : AppBar(
              backgroundColor: KA.side,
              foregroundColor: K.white,
              title: const _Brand(small: true),
            ),
      body: Row(children: [
        if (wide) SizedBox(width: 240, child: ColoredBox(color: KA.side, child: menu)),
        Expanded(child: child),
      ]),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: small ? 30 : 38,
          height: small ? 30 : 38,
          decoration: BoxDecoration(color: const Color(0xFFF5F3E8), borderRadius: BorderRadius.circular(12)),
          clipBehavior: Clip.antiAlias,
          child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text.rich(TextSpan(
            style: TextStyle(color: K.white, fontSize: small ? 17 : 20, fontWeight: FontWeight.w800, height: 1),
            children: const [TextSpan(text: 'Khoj '), TextSpan(text: 'Admin', style: TextStyle(color: KA.gold))],
          )),
          if (!small) const Text('Marketplace operations', style: TextStyle(color: KA.sideMuted, fontSize: 12)),
        ]),
      ]);
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.location});
  final String location;

  bool _active(String path) =>
      path == '/admin' ? location == '/admin' : (location == path || location.startsWith('$path/'));

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final name = auth.profile?.name ?? 'Admin';
    final initials = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(6, 0, 6, 22), child: _Brand()),
          for (final (path, label, icon) in adminMenu)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: _active(path) ? K.crimson : Colors.transparent,
                borderRadius: K.r12,
                child: InkWell(
                  borderRadius: K.r12,
                  onTap: () {
                    Scaffold.maybeOf(context)?.closeDrawer();
                    context.go(path);
                  },
                  child: SizedBox(
                    height: 44,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(children: [
                        Icon(icon, size: 20, color: _active(path) ? K.white : KA.sideText),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(label,
                              style: TextStyle(
                                color: _active(path) ? K.white : KA.sideText,
                                fontSize: 15,
                                fontWeight: _active(path) ? FontWeight.w800 : FontWeight.w600,
                              )),
                        ),
                        if (path == '/admin/enquiries') const _NewEnquiriesBadge(),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: KA.sideLine))),
            child: Row(children: [
              Expanded(
                child: Material(
                  color: _active('/admin/profile') ? KA.sideLine : Colors.transparent,
                  borderRadius: K.r12,
                  child: InkWell(
                    borderRadius: K.r12,
                    onTap: () {
                      Scaffold.maybeOf(context)?.closeDrawer();
                      context.go('/admin/profile');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: KA.gold,
                child: Text(initials.isEmpty ? 'A' : initials,
                    style: TextStyle(color: K.ink, fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name,
                      style: const TextStyle(color: K.white, fontWeight: FontWeight.w800, fontSize: 14),
                      overflow: TextOverflow.ellipsis),
                  const Text('Administrator · My profile', style: TextStyle(color: KA.sideMuted, fontSize: 12)),
                ]),
              ),
                      ]),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Log out',
                icon: const Icon(Icons.logout, color: KA.sideText, size: 20),
                onPressed: () => context.read<AuthController>().signOut(),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Gold badge with the number of new (unopened) enquiries.
class _NewEnquiriesBadge extends StatelessWidget {
  const _NewEnquiriesBadge();

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: AdminDb.instance.newEnquiryCount(),
        builder: (context, snap) {
          final n = snap.data ?? 0;
          if (n == 0) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: K.ochre, borderRadius: BorderRadius.circular(10)),
            child: Text('$n', style: const TextStyle(color: K.white, fontSize: 12, fontWeight: FontWeight.w800)),
          );
        },
      );
}

/// A page: white top bar (breadcrumb + title + actions), then scrolling content on beige.
class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.crumb,
    required this.title,
    required this.children,
    this.actions = const [],
  });
  final String crumb;
  final String title;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 14),
          decoration: BoxDecoration(color: K.surface, border: Border(bottom: BorderSide(color: K.line))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('KHOJ ADMIN / $crumb'.toUpperCase(), style: T.label.copyWith(fontSize: 11.5)),
                const SizedBox(height: 2),
                Text(title, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: K.ink, height: 1.15)),
              ]),
            ),
            for (final a in actions) Padding(padding: const EdgeInsets.only(left: 10), child: a),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(28, 22, 28, 40),
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1240),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ),
            ],
          ),
        ),
      ]);
}

/// White card with an optional heading (+ sub-heading) and trailing widget.
class AdminPanel extends StatelessWidget {
  const AdminPanel({
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, border: Border.all(color: K.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title!, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: K.ink)),
                  if (subtitle != null) Text(subtitle!, style: T.small),
                ]),
              ),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 12),
          ],
          child,
        ]),
      );
}

/// A table column: heading and how much width it takes.
class AdminCol {
  const AdminCol(this.label, {this.flex = 2, this.width, this.alignEnd = false});
  final String label;
  final int flex;
  final double? width;
  final bool alignEnd;
}

/// Bordered table like the design: uppercase headings, light row lines.
class AdminTable extends StatelessWidget {
  const AdminTable({super.key, required this.columns, required this.rows, this.onTap, this.empty = 'Nothing here yet.'});
  final List<AdminCol> columns;
  final List<List<Widget>> rows;
  final void Function(int index)? onTap;
  final String empty;

  Widget _cell(AdminCol c, Widget child) {
    final w = Align(alignment: c.alignEnd ? Alignment.centerRight : Alignment.centerLeft, child: child);
    return c.width != null ? SizedBox(width: c.width, child: w) : Expanded(flex: c.flex, child: w);
  }

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: K.surface, borderRadius: K.r18, border: Border.all(color: K.line)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(children: [
              for (final c in columns) _cell(c, Text(c.label.toUpperCase(), style: T.label.copyWith(fontSize: 11.5))),
            ]),
          ),
          if (rows.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: KA.rowLine))),
              child: Text(empty, style: T.body),
            ),
          for (var i = 0; i < rows.length; i++)
            InkWell(
              onTap: onTap == null ? null : () => onTap!(i),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: KA.rowLine))),
                child: Row(children: [
                  for (var j = 0; j < columns.length; j++) _cell(columns[j], rows[i][j]),
                ]),
              ),
            ),
        ]),
      );
}

/// Kinds of status tags used across the portal.
enum TagKind { green, gold, crimson, red, grey, blue }

class AdminTag extends StatelessWidget {
  const AdminTag(this.text, this.kind, {super.key, this.icon});
  final String text;
  final TagKind kind;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      TagKind.green => (K.greenSoft, K.green),
      TagKind.gold => (K.ochreSoft, K.ochreText),
      TagKind.crimson => (K.crimsonSoft, K.crimson),
      TagKind.red => (K.errorSoft, K.error),
      TagKind.grey => (KA.greySoft, K.ink),
      TagKind.blue => (K.blueSoft, K.blue),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

/// Verified / Pending / Suspended tag for suppliers.
class VerificationPill extends StatelessWidget {
  const VerificationPill(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) => switch (status) {
        'verified' => const AdminTag('Verified by Khoj', TagKind.green, icon: Icons.verified_outlined),
        'suspended' => const AdminTag('Suspended', TagKind.red, icon: Icons.block),
        _ => const AdminTag('Verification pending', TagKind.gold, icon: Icons.schedule),
      };
}

/// Crimson underlined "View →" link used in tables.
class AdminLink extends StatelessWidget {
  const AdminLink(this.text, {super.key, this.onTap});
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Text(text,
            style: TextStyle(
              color: K.crimson,
              fontWeight: FontWeight.w800,
              decoration: TextDecoration.underline,
              decorationColor: K.crimson,
            )),
      );
}

/// Primary (crimson) and outlined buttons in the admin style.
class AdminButton extends StatelessWidget {
  const AdminButton(this.label, {super.key, this.icon, this.onPressed, this.outlined = false, this.color});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool outlined;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final bg = outlined ? K.white : (color ?? K.crimson);
    final fg = outlined ? K.ink : K.white;
    return SizedBox(
      height: 42,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18, color: fg),
        label: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 14.5)),
        style: TextButton.styleFrom(
          backgroundColor: onPressed == null ? KA.greySoft : bg,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: K.r12,
            side: outlined ? BorderSide(color: K.line2, width: 1.5) : BorderSide.none,
          ),
        ),
      ),
    );
  }
}

/// Search box with the beige fill used in the design.
class AdminSearch extends StatelessWidget {
  const AdminSearch({super.key, required this.hint, required this.onChanged, this.width = 320});
  final String hint;
  final ValueChanged<String> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: 44,
        child: TextField(
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(Icons.search, size: 20, color: K.muted),
            filled: true,
            fillColor: K.surface,
            contentPadding: EdgeInsets.zero,
            enabledBorder: OutlineInputBorder(borderRadius: K.r12, borderSide: BorderSide(color: K.line)),
            focusedBorder: OutlineInputBorder(borderRadius: K.r12, borderSide: BorderSide(color: K.crimson, width: 1.5)),
          ),
        ),
      );
}

/// Ink-coloured filter chips (All · Pending · …).
class AdminFilterChips extends StatelessWidget {
  const AdminFilterChips({super.key, required this.options, required this.value, required this.onChanged});
  final List<(String, String)> options; // (value, label with count)
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (v, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: value == v,
            showCheckmark: false,
            selectedColor: K.ink,
            backgroundColor: K.surface,
            side: BorderSide(color: value == v ? K.ink : K.line2),
            labelStyle: TextStyle(fontWeight: FontWeight.w700, color: value == v ? K.white : K.ink),
            onSelected: (_) => onChanged(v),
          ),
      ]);
}

/// Placeholder for admin pages built in a later step.
class AdminSoon extends StatelessWidget {
  const AdminSoon({super.key, required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => AdminPage(
        crumb: title,
        title: title,
        children: [
          AdminPanel(child: MessageView(icon: Icons.construction_outlined, title: 'Coming in the next step', message: message)),
        ],
      );
}
