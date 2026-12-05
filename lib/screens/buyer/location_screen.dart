import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

/// "Where do you need materials delivered?"
/// Use the phone's location (GPS) or pick a city. Distances and "nearest first" use this.
class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key, this.fromSettings = false});
  final bool fromSettings;

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

enum _GpsProblem { serviceOff, denied, deniedForever, failed }

class _LocationScreenState extends State<LocationScreen> {
  final _q = TextEditingController();
  Place? _selected;
  bool _fromGps = false;
  bool _locating = false;
  _GpsProblem? _problem;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _selected = app.place;
    _fromGps = app.usingGps;
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _problem = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _problem = _GpsProblem.serviceOff);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) {
        setState(() => _problem = _GpsProblem.deniedForever);
        return;
      }
      if (perm == LocationPermission.denied) {
        setState(() => _problem = _GpsProblem.denied);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      var label = context.mounted ? context.trNow('currentLocation') : 'Current location';
      // Turn coordinates into an area name (not available on web).
      if (!kIsWeb) {
        try {
          final marks = await Geocoding().placemarkFromCoordinates(pos.latitude, pos.longitude);
          if (marks.isNotEmpty) {
            final m = marks.first;
            final parts = <String>[
              for (final v in [m.subLocality, m.locality, m.subAdministrativeArea])
                if (v != null && v.trim().isNotEmpty) v.trim(),
            ];
            final unique = <String>[];
            for (final p in parts) {
              if (!unique.contains(p)) unique.add(p);
            }
            if (unique.isNotEmpty) label = unique.take(2).join(', ');
          }
        } catch (_) {
          // keep "Current location"
        }
      }
      if (!mounted) return;
      setState(() {
        _selected = Place(label, label, 'GPS', GeoPoint2(pos.latitude, pos.longitude));
        _fromGps = true;
      });
    } catch (_) {
      if (mounted) setState(() => _problem = _GpsProblem.failed);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    final p = _selected;
    if (p == null) return;
    final app = context.read<AppState>();
    if (_fromGps) {
      await app.setGpsPlace(lat: p.point.lat, lng: p.point.lng, label: p.name);
    } else {
      await app.setPlace(p);
    }
    if (!mounted) return;
    await context.read<AuthController>().updateProfile({
      'city': p.name,
      'geo': {'lat': p.point.lat, 'lng': p.point.lng},
    });
    if (!mounted) return;
    if (widget.fromSettings && context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  Widget _gpsCard() {
    final on = _fromGps && _selected != null;
    final (String title, String sub) = on
        ? (_selected!.name, context.tr('gpsFound'))
        : (context.tr('useMyLocation'), context.tr('useMyLocationSub'));
    return Material(
      color: on ? K.selectSoft : K.surface,
      shape: RoundedRectangleBorder(borderRadius: K.r18, side: BorderSide(color: on ? K.crimson : K.line2, width: on ? 2 : 1.5)),
      child: InkWell(
        borderRadius: K.r18,
        onTap: _locating ? null : _useMyLocation,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: K.crimson, borderRadius: BorderRadius.circular(14)),
              child: _locating
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: K.white),
                    )
                  : const Icon(Icons.my_location, color: K.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_locating ? context.tr('locating') : title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text(sub, style: T.small),
              ]),
            ),
            if (on) Icon(Icons.check_circle, color: K.crimson) else Icon(Icons.chevron_right, color: K.muted2),
          ]),
        ),
      ),
    );
  }

  Widget _problemBox() {
    final p = _problem!;
    final text = switch (p) {
      _GpsProblem.serviceOff => context.tr('gpsOff'),
      _GpsProblem.denied => context.tr('gpsDenied'),
      _GpsProblem.deniedForever => context.tr('gpsDeniedForever'),
      _GpsProblem.failed => context.tr('gpsFailed'),
    };
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
      child: Row(children: [
        Icon(Icons.location_off_outlined, color: K.ochreText, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: K.ochreText, fontSize: 13, fontWeight: FontWeight.w600))),
        if (p == _GpsProblem.serviceOff || p == _GpsProblem.deniedForever)
          TextButton(
            onPressed: () => p == _GpsProblem.serviceOff ? Geolocator.openLocationSettings() : Geolocator.openAppSettings(),
            child: Text(context.tr('openSettings'), style: TextStyle(color: K.crimson, fontWeight: FontWeight.w800)),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ne = context.isNepali;
    final q = _q.text.trim().toLowerCase();
    final results = places
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.nameNe.contains(q) || p.region.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: context.tr('chooseLocation'), subtitle: context.tr('locationSub'), showBack: widget.fromSettings),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _gpsCard(),
              if (_problem != null) _problemBox(),
              const SizedBox(height: 16),
              Text(context.tr('orChooseCity').toUpperCase(), style: T.label),
              const SizedBox(height: 8),
              TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                decoration: kInput(hint: context.tr('searchCity'), icon: Icons.search),
              ),
              const SizedBox(height: 10),
            ]),
          ),
        ),
        if (results.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: MessageView(icon: Icons.location_off_outlined, title: context.tr('noPlace'), message: context.tr('noPlaceSub')),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (_, i) {
                final p = results[i];
                final on = !_fromGps && _selected?.name == p.name;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: on ? K.selectSoft : K.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: K.r16,
                      side: BorderSide(color: on ? K.crimson : K.line, width: on ? 2 : 1),
                    ),
                    child: ListTile(
                      shape: const RoundedRectangleBorder(borderRadius: K.r16),
                      leading: Icon(on ? Icons.location_on : Icons.location_on_outlined, color: on ? K.crimson : K.muted),
                      title: Text(ne ? p.nameNe : p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${p.region} Province', style: T.small),
                      trailing: on ? Icon(Icons.check_circle, color: K.crimson) : null,
                      onTap: () => setState(() {
                        _selected = p;
                        _fromGps = false;
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: KButton(
            label: _selected == null
                ? context.tr('chooseAPlace')
                : '${context.tr('useThisLocation')} · ${_fromGps ? _selected!.name : (ne ? _selected!.nameNe : _selected!.name)}',
            onPressed: _selected == null ? null : _save,
          ),
        ),
      ),
    );
  }
}
