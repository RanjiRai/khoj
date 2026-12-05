import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/tx.dart';
import '../../services/account_db.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../auth/auth_header.dart' show ErrorBanner;
import 'account_screens.dart' show khojCities;

const addressLabels = ['Home', 'Site', 'Office', 'Other'];

IconData _labelIcon(String l) => switch (l) {
      'Home' => Icons.home_outlined,
      'Site' => Icons.construction_outlined,
      'Office' => Icons.business_outlined,
      _ => Icons.place_outlined,
    };

// =================================================================== Saved addresses
class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});

  Future<void> _delete(BuildContext context, Address a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tx('Delete this address?')),
        content: Text('${tx(a.label)} · ${a.line}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tx('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(tx('Delete'), style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AccountDb.instance.deleteAddress(a.id);
      if (context.mounted) context.toast(tx('Address deleted'));
    } catch (e) {
      if (context.mounted) context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Saved addresses'), subtitle: tx('Sites and offices you order for')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/account/addresses/new'),
        backgroundColor: K.crimson,
        foregroundColor: K.white,
        icon: const Icon(Icons.add),
        label: Text(tx('Add address'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: StreamBuilder<List<Address>>(
        stream: AccountDb.instance.addresses(),
        builder: (context, snap) {
          if (snap.hasError) return MessageView(icon: Icons.error_outline, title: firestoreError(snap.error));
          final list = snap.data;
          if (list == null) return const LoadingView();
          if (list.isEmpty) {
            return MessageView(
              icon: Icons.home_work_outlined,
              title: tx('No saved addresses yet'),
              message: tx('Save your home, site or office so suppliers know where to deliver.'),
              action: tx('Add address'),
              onAction: () => context.push('/account/addresses/new'),
            );
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
            for (final a in list)
              KCard(
                margin: const EdgeInsets.only(bottom: 10),
                onTap: () => context.push('/account/addresses/${a.id}', extra: a),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: K.crimsonSoft, borderRadius: K.r12),
                    child: Icon(_labelIcon(a.label), color: K.crimson),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(tx(a.label), style: T.h3),
                        if (a.isDefault) ...[
                          const SizedBox(width: 8),
                          Pill(tx('Default'), bg: K.greenSoft, fg: K.green),
                        ],
                      ]),
                      Text(a.line, style: T.body),
                      if (a.landmark.isNotEmpty) Text(a.landmark, style: T.small),
                      if (a.name.isNotEmpty || a.phone.isNotEmpty)
                        Text([a.name, if (a.phone.isNotEmpty) '+977 ${a.phone}'].where((e) => e.isNotEmpty).join(' · '),
                            style: T.tiny),
                    ]),
                  ),
                  IconButton(
                    tooltip: tx('Delete'),
                    icon: Icon(Icons.delete_outline, color: K.error),
                    onPressed: () => _delete(context, a),
                  ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

// =================================================================== Add / edit address
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, this.address});
  final Address? address;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.address?.name ?? '');
  late final _phone = TextEditingController(text: widget.address?.phone ?? '');
  late final _area = TextEditingController(text: widget.address?.area ?? '');
  late final _landmark = TextEditingController(text: widget.address?.landmark ?? '');
  late String _label = widget.address?.label ?? 'Site';
  late String? _city = khojCities.contains(widget.address?.city) ? widget.address!.city : null;
  late bool _isDefault = widget.address?.isDefault ?? false;
  bool _busy = false;
  String? _error;
  String? _cityError;

  @override
  void initState() {
    super.initState();
    if (widget.address == null) {
      final p = context.read<AuthController>().profile;
      _name.text = p?.name ?? '';
      _phone.text = p?.phone ?? '';
      if (khojCities.contains(p?.city)) _city = p!.city;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _area.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _error = null;
      _cityError = _city == null ? tx('Choose your city.') : null;
    });
    final ok = _form.currentState?.validate() ?? false;
    if (!ok || _cityError != null) return;
    setState(() => _busy = true);
    try {
      await AccountDb.instance.saveAddress(
        id: widget.address?.id,
        label: _label,
        name: _name.text,
        phone: _phone.text.replaceAll(RegExp(r'[^0-9]'), ''),
        area: _area.text,
        city: _city!,
        landmark: _landmark.text,
        isDefault: _isDefault,
      );
      if (!mounted) return;
      context.toast(tx('Address saved'));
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
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: widget.address == null ? tx('Add address') : tx('Edit address')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
          Text(tx('Save as'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final l in addressLabels)
              ChoiceChip(
                avatar: Icon(_labelIcon(l), size: 18, color: _label == l ? K.crimson : K.muted),
                label: Text(tx(l)),
                selected: _label == l,
                selectedColor: K.crimsonSoft,
                labelStyle: TextStyle(color: _label == l ? K.crimson : K.ink, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _label = l),
              ),
          ]),
          const SizedBox(height: 14),
          Text(tx('City'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: K.ink)),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            initialValue: _city,
            isExpanded: true,
            decoration: kInput(hint: tx('Choose city'), icon: Icons.apartment_outlined),
            items: [for (final c in khojCities) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() {
              _city = v;
              _cityError = null;
            }),
          ),
          if (_cityError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(_cityError!, style: TextStyle(color: K.error, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 12),
          KField(
            label: tx('Area / tole / street'),
            controller: _area,
            icon: Icons.location_on_outlined,
            hint: tx('e.g. Balkhu, ward 14'),
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.length < 3) return tx('Enter the area or street.');
              if (t.length > 120) return tx('Keep it shorter.');
              return null;
            },
          ),
          const SizedBox(height: 12),
          KField(
            label: tx('Landmark (optional)'),
            controller: _landmark,
            icon: Icons.signpost_outlined,
            hint: tx('e.g. Opposite the petrol pump'),
            validator: (v) => (v ?? '').length > 200 ? tx('Keep it shorter.') : null,
          ),
          const SizedBox(height: 12),
          KField(
            label: tx('Contact person'),
            controller: _name,
            icon: Icons.person_outline,
            validator: (v) => (v ?? '').trim().length < 2 ? tx('Enter the contact person’s name.') : null,
          ),
          const SizedBox(height: 12),
          KField(
            label: tx('Phone'),
            controller: _phone,
            icon: Icons.phone_outlined,
            prefixText: '+977 ',
            keyboardType: TextInputType.phone,
            validator: (v) {
              final d = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
              final ok = RegExp(r'^9[78]\d{8}$').hasMatch(d) || RegExp(r'^0\d{6,9}$').hasMatch(d);
              return ok ? null : tx('Enter a Nepal mobile (98XXXXXXXX) or landline (01-XXXXXXX).');
            },
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _isDefault,
            activeThumbColor: K.crimson,
            onChanged: (v) => setState(() => _isDefault = v),
            title: Text(tx('Use as my default address'), style: TextStyle(fontWeight: FontWeight.w700, color: K.ink)),
          ),
          if (_error != null) ...[const SizedBox(height: 8), ErrorBanner(_error!)],
          const SizedBox(height: 16),
          KButton(label: _busy ? tx('Saving…') : tx('Save address'), loading: _busy, onPressed: _save),
        ]),
      ),
    );
  }
}
