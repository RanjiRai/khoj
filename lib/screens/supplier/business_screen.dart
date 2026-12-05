import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/tx.dart';
import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import '../../widgets/extras_widgets.dart';
import '../auth/auth_header.dart' show ErrorBanner;
import '../buyer/profile_screen.dart' show confirmLogout;
import '../../widgets/reviews.dart';
import 'documents.dart';
import 'supplier_shell.dart';
import '../../widgets/supplier_media.dart';

const _supportEmail = 'support@khoj.com.np';

// =================================================================== Business tab
class SupplierBusinessScreen extends StatelessWidget {
  const SupplierBusinessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sid = mySupplierId(context);
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Business'), subtitle: tx('Profile and settings'), showBack: false),
      body: StreamBuilder<Supplier?>(
        stream: Db.instance.supplier(sid),
        builder: (context, snap) {
          if (snap.hasError) {
            return MessageView(icon: Icons.cloud_off, title: tx('Could not load'), message: firestoreError(snap.error));
          }
          if (!snap.hasData) return const LoadingView();
          final s = snap.data;
          if (s == null) return MessageView(icon: Icons.storefront_outlined, title: tx('Business profile not found'));

          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            // ---------- logo & cover photo
            BusinessPhotosCard(s),
            const SizedBox(height: 12),
            // ---------- profile card
            KCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  SupplierLogo(s, size: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.name, style: T.h2),
                      Text('${s.type}${s.place.isEmpty ? '' : ' · ${s.place}'}', style: T.small),
                      const SizedBox(height: 4),
                      VerifiedPill(verified: s.isVerified),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                _Line(Icons.person_outline, s.contactPerson.isEmpty ? '—' : s.contactPerson),
                _Line(Icons.phone_outlined, s.businessPhone.isEmpty ? '—' : '+977 ${s.businessPhone}'),
                _Line(Icons.mail_outline, s.email.isEmpty ? '—' : s.email),
                if (s.address.isNotEmpty) _Line(Icons.location_on_outlined, s.address),
                const SizedBox(height: 10),
                KButton(
                  label: tx('Edit business profile'),
                  icon: Icons.edit_outlined,
                  height: 46,
                  style: KButtonStyle.outline,
                  onPressed: () => context.push('/sp/profile/edit'),
                ),
              ]),
            ),
            const SizedBox(height: 18),

            // ---------- account
            _Group(tx('ACCOUNT')),
            _MenuCard(children: [
              _MenuItem(
                icon: s.isVerified ? Icons.verified_outlined : Icons.hourglass_top_rounded,
                title: tx('Verification status'),
                trailing: s.isVerified ? tx('Verified') : (s.verification == 'suspended' ? tx('On hold') : tx('Pending')),
                onTap: () => context.push('/sp/verification'),
              ),
              _MenuItem(
                icon: Icons.star_outline_rounded,
                title: context.tr('reviewsTitle'),
                trailing: s.reviews == 0 ? context.tr('noReviewsYet') : '★ ${s.rating.toStringAsFixed(1)} · ${s.reviews}',
                onTap: () => context.push('/sp/reviews'),
              ),
              _MenuItem(
                icon: Icons.description_outlined,
                title: tx('Documents'),
                trailing: hasRequiredDocs(s) ? '${s.documents.length} on file' : tx('Missing'),
                onTap: () => context.push('/sp/documents'),
              ),
              _MenuItem(
                icon: Icons.lock_outline,
                title: tx('Change password'),
                onTap: () => context.push('/account/password'),
              ),
            ]),
            const SizedBox(height: 18),

            // ---------- preferences
            _Group(tx('PREFERENCES')),
            _MenuCard(children: [
              _MenuItem(
                icon: Icons.dark_mode_outlined,
                title: tx('Theme'),
                trailing: themeLabel(context),
                onTap: () => showThemePicker(context),
              ),
              _MenuItem(
                icon: Icons.translate,
                title: 'Language · भाषा',
                trailing: app.isNepali ? 'नेपाली' : 'English',
                onTap: () => context.read<AppState>().setLang(app.isNepali ? 'en' : 'ne'),
              ),
              _MenuItem(
                icon: Icons.notifications_active_outlined,
                title: tx('Notification preferences'),
                trailing: app.mutedNotifGroups.isEmpty ? tx('All on') : '${app.mutedNotifGroups.length} ${tx('turned off')}',
                onTap: () => context.push('/settings/notifications'),
              ),
            ]),
            const SizedBox(height: 18),

            // ---------- help
            _Group(tx('HELP')),
            _MenuCard(children: [
              _MenuItem(
                icon: Icons.notifications_none,
                title: tx('Notifications'),
                onTap: () => context.push('/notifications'),
              ),
              _MenuItem(icon: Icons.help_outline, title: tx('Help & FAQ'), onTap: () => context.push('/info/help')),
              _MenuItem(icon: Icons.privacy_tip_outlined, title: tx('Privacy policy'), onTap: () => context.push('/info/privacy')),
              _MenuItem(icon: Icons.description_outlined, title: tx('Terms of use'), onTap: () => context.push('/info/terms')),
              _MenuItem(
                icon: Icons.support_agent,
                title: tx('Contact Khoj support'),
                trailing: _supportEmail,
                onTap: () => context.push('/support'),
              ),
            ]),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: K.blueSoft, borderRadius: K.r14),
              child: Text(
                tx('Your access: supplier accounts see only their own listings and enquiries. '
                'Only Khoj admins can change your verification status.'),
                style: TextStyle(fontSize: 13, height: 1.35, color: K.blue, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 20),
            KButton(label: context.tr('logOut'), icon: Icons.logout, style: KButtonStyle.outline, onPressed: () => confirmLogout(context)),
          ]);
        },
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Icon(icon, size: 18, color: K.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 14.5, color: K.ink))),
        ]),
      );
}

class _Group extends StatelessWidget {
  const _Group(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text(text, style: T.label));
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => KCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: K.line, indent: 52),
            children[i],
          ],
        ]),
      );
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.icon, required this.title, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        leading: Icon(icon, color: K.crimson),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (trailing != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(trailing!, style: T.small, overflow: TextOverflow.ellipsis),
            ),
          Icon(Icons.chevron_right, color: K.muted2),
        ]),
      );
}

// =================================================================== Edit profile
class SupplierEditProfileScreen extends StatefulWidget {
  const SupplierEditProfileScreen({super.key});

  @override
  State<SupplierEditProfileScreen> createState() => _SupplierEditProfileScreenState();
}

class _SupplierEditProfileScreenState extends State<SupplierEditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _about = TextEditingController();
  String _type = 'Wholesaler';
  Place? _city;
  final Set<String> _cats = {};

  Supplier? _s;
  bool _busy = false;
  String? _error;

  static const _categories = [
    ('construction', 'Construction'),
    ('electronics', 'Electronics'),
    ('plastics', 'Plastics'),
    ('textiles', 'Textiles'),
    ('machinery', 'Machinery'),
    ('chemicals', 'Chemicals'),
    ('agriculture', 'Agriculture'),
    ('packaging', 'Packaging'),
  ];

  @override
  void initState() {
    super.initState();
    final sid = mySupplierId(context, listen: false);
    Db.instance.supplier(sid).first.then((s) {
      if (!mounted || s == null) return;
      setState(() {
        _s = s;
        _name.text = s.name;
        _contact.text = s.contactPerson;
        _phone.text = s.businessPhone;
        _address.text = s.address.isNotEmpty ? s.address : s.area;
        _about.text = s.about;
        _type = const ['Manufacturer', 'Wholesaler', 'Retailer'].contains(s.type) ? s.type : 'Wholesaler';
        _cats.addAll(s.categories);
        // Match the saved city with the list (e.g. "Kathmandu" or "Kalimati, Kathmandu").
        _city = places.where((p) => p.name == s.city).firstOrNull ??
            places.where((p) => p.name.split(',').last.trim() == s.city).firstOrNull;
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _contact, _phone, _address, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final s = _s;
    if (s == null) return;
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_city == null) {
      setState(() => _error = tx('Choose your city.'));
      return;
    }
    if (_cats.isEmpty) {
      setState(() => _error = tx('Choose at least one category.'));
      return;
    }
    final changes = <String, Object?>{
      'name': _name.text.trim(),
      'initials': initialsOf(_name.text),
      'contactPerson': _contact.text.trim(),
      'businessPhone': _phone.text.replaceAll(RegExp(r'[^\d-]'), ''),
      'address': _address.text.trim(),
      'area': _address.text.trim().split(',').first.trim(),
      'city': _city!.name.split(',').last.trim(),
      'geo': {'lat': _city!.point.lat, 'lng': _city!.point.lng},
      'type': _type,
      'categories': _cats.toList(),
      'about': _about.text.trim(),
    };
    setState(() => _busy = true);
    try {
      await Db.instance.updateSupplierProfile(s, changes);
      if (!mounted) return;
      context.toast(tx('Profile saved — buyers see the new details now'));
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = firestoreError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget typeChip(String value) {
      final on = _type == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _type = value),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? K.selectSoft : K.surface,
              borderRadius: K.r12,
              border: Border.all(color: on ? K.crimson : K.line2, width: 1.5),
            ),
            child: Text(tx(value),
                style: TextStyle(fontSize: 13.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? K.crimsonDark : K.ink)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Business profile'), subtitle: tx('What buyers see on your supplier page')),
      body: _s == null
          ? const LoadingView()
          : Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _s!.isVerified ? K.greenSoft : K.ochreSoft,
                    borderRadius: K.r14,
                  ),
                  child: Text(
                    _s!.isVerified
                        ? tx('Verified by Khoj. Only Khoj admins can change this status.')
                        : tx('Verification pending. Only Khoj admins can change this status.'),
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700, color: _s!.isVerified ? K.green : K.ochreText),
                  ),
                ),
                const SizedBox(height: 14),
                KField(
                  label: tx('Business name'),
                  controller: _name,
                  icon: Icons.storefront_outlined,
                  validator: (v) => (v ?? '').trim().length < 3 ? tx('Enter your business name.') : null,
                ),
                const SizedBox(height: 12),
                KField(
                  label: tx('Contact person'),
                  controller: _contact,
                  icon: Icons.person_outline,
                  validator: (v) => (v ?? '').trim().length < 2 ? tx('Enter the contact person’s name.') : null,
                ),
                const SizedBox(height: 12),
                KField(
                  label: tx('Business phone'),
                  controller: _phone,
                  icon: Icons.phone_outlined,
                  prefixText: '+977 ',
                  keyboardType: TextInputType.phone,
                  validator: (v) {
                    final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    return RegExp(r'^9[678]\d{8}$').hasMatch(d) || RegExp(r'^0\d{7,9}$').hasMatch(d)
                        ? null
                        : tx('Enter a Nepal mobile (98XXXXXXXX) or landline (01-XXXXXXX).');
                  },
                ),
                const SizedBox(height: 4),
                Text(tx('Shown on your profile so buyers can call you.'), style: T.tiny),
                const SizedBox(height: 12),
                Text('Email: ${_s!.email}', style: T.small),
                const SizedBox(height: 14),
                Text(tx('Business type'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(children: [
                  typeChip('Manufacturer'),
                  const SizedBox(width: 8),
                  typeChip('Wholesaler'),
                  const SizedBox(width: 8),
                  typeChip('Retailer'),
                ]),
                const SizedBox(height: 14),
                KField(
                  label: tx('Shop / warehouse address'),
                  controller: _address,
                  icon: Icons.location_on_outlined,
                  validator: (v) => (v ?? '').trim().length < 3 ? tx('Enter your address.') : null,
                ),
                const SizedBox(height: 12),
                Text(tx('City'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<Place>(
                  initialValue: _city,
                  isExpanded: true,
                  decoration: kInput(hint: tx('Choose city'), icon: Icons.apartment_outlined),
                  items: [for (final p in places) DropdownMenuItem(value: p, child: Text(p.name, overflow: TextOverflow.ellipsis))],
                  onChanged: (p) => setState(() => _city = p),
                ),
                const SizedBox(height: 14),
                Text(tx('Main categories'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (id, label) in _categories)
                    FilterChip(
                      label: Text(tx(label)),
                      selected: _cats.contains(id),
                      checkmarkColor: K.crimson,
                      selectedColor: K.crimsonSoft,
                      backgroundColor: K.surface,
                      side: BorderSide(color: _cats.contains(id) ? K.crimson : K.line2),
                      onSelected: (on) => setState(() => on ? _cats.add(id) : _cats.remove(id)),
                    ),
                ]),
                const SizedBox(height: 14),
                KField(
                  label: tx('About your business'),
                  controller: _about,
                  hint: tx('What you sell, delivery areas, opening hours…'),
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                ),
                if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                const SizedBox(height: 18),
                KButton(label: _busy ? tx('Saving…') : tx('Save profile'), icon: Icons.check, loading: _busy, onPressed: _save),
                const SizedBox(height: 6),
                Text(tx('Name, phone and place are also updated on all your listings.'), style: T.tiny, textAlign: TextAlign.center),
              ]),
            ),
    );
  }
}

// =================================================================== Reviews
class SupplierReviewsScreen extends StatelessWidget {
  const SupplierReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sid = mySupplierId(context);
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('reviewsTitle')),
      body: StreamBuilder<Supplier?>(
        stream: Db.instance.supplier(sid),
        builder: (context, snap) {
          final s = snap.data;
          if (s == null) return const LoadingView();
          return ListView(padding: const EdgeInsets.only(top: 4, bottom: 24), children: [
            ReviewsSection(supplier: s, limit: 100),
          ]);
        },
      ),
    );
  }
}
