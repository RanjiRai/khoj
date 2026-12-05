import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/extras_db.dart' show NotifPrefs;
import 'geo.dart';
import 'strings.dart';

/// App-wide preferences kept on the device: language, onboarding, chosen location,
/// recent searches.
class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    Strings.lang = lang;
    NotifPrefs.muted = mutedNotifGroups.toSet();
  }
  final SharedPreferences _prefs;

  static Future<AppState> load() async => AppState(await SharedPreferences.getInstance());

  String get lang => _prefs.getString('lang') ?? 'en';
  bool get isNepali => lang == 'ne';
  Future<void> setLang(String v) async {
    await _prefs.setString('lang', v);
    Strings.lang = v;
    notifyListeners();
  }

  /// Theme setting: 'system' (follow the phone), 'light' or 'dark'.
  String get themeMode => _prefs.getString('themeMode') ?? 'system';
  Future<void> setThemeMode(String v) async {
    await _prefs.setString('themeMode', v);
    notifyListeners();
  }

  /// Translate a key in the current language.
  String t(String key) => Strings.of(lang, key);

  bool get onboardingSeen => _prefs.getBool('onboardingSeen') ?? false;
  Future<void> setOnboardingSeen() async {
    await _prefs.setBool('onboardingSeen', true);
    notifyListeners();
  }

  /// The buyer's location: either their phone's GPS position or a chosen city.
  Place? get place {
    final lat = _prefs.getDouble('gpsLat');
    final lng = _prefs.getDouble('gpsLng');
    if (lat != null && lng != null) {
      final label = _prefs.getString('gpsLabel') ?? 'Current location';
      return Place(label, label, 'GPS', GeoPoint2(lat, lng));
    }
    return placeByName(_prefs.getString('place'));
  }

  /// True when the location came from the phone's GPS.
  bool get usingGps => _prefs.getDouble('gpsLat') != null;

  Future<void> setPlace(Place p) async {
    await _prefs.remove('gpsLat');
    await _prefs.remove('gpsLng');
    await _prefs.remove('gpsLabel');
    await _prefs.setString('place', p.name);
    notifyListeners();
  }

  Future<void> setGpsPlace({required double lat, required double lng, required String label}) async {
    await _prefs.setDouble('gpsLat', lat);
    await _prefs.setDouble('gpsLng', lng);
    await _prefs.setString('gpsLabel', label);
    notifyListeners();
  }

  String placeLabel() {
    final p = place;
    if (p == null) return t('chooseLocation');
    return isNepali ? p.nameNe : p.name;
  }

  List<String> get recentSearches => _prefs.getStringList('recentSearches') ?? const [];
  Future<void> addRecentSearch(String q) async {
    final v = q.trim();
    if (v.isEmpty) return;
    final list = [v, ...recentSearches.where((e) => e.toLowerCase() != v.toLowerCase())].take(8).toList();
    await _prefs.setStringList('recentSearches', list);
    notifyListeners();
  }

  Future<void> clearRecentSearches() async {
    await _prefs.remove('recentSearches');
    notifyListeners();
  }

  // ---------------------------------------------------------------- recently viewed
  /// Listing ids the buyer opened, newest first, saved on this phone ("id|millis").
  List<(String, DateTime)> get recentViews => (_prefs.getStringList('recentViews') ?? const [])
      .map((e) {
        final parts = e.split('|');
        final ms = parts.length > 1 ? int.tryParse(parts[1]) : null;
        return (parts.first, ms == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(ms));
      })
      .toList();

  Future<void> addRecentView(String listingId) async {
    final now = recentViews;
    if (now.isNotEmpty && now.first.$1 == listingId) return; // already on top: nothing to do
    final list = [
      '$listingId|${DateTime.now().millisecondsSinceEpoch}',
      ...now.where((e) => e.$1 != listingId).map((e) => '${e.$1}|${e.$2.millisecondsSinceEpoch}'),
    ].take(30).toList();
    await _prefs.setStringList('recentViews', list);
    notifyListeners();
  }

  Future<void> removeRecentView(String listingId) async {
    final list = recentViews.where((e) => e.$1 != listingId).map((e) => '${e.$1}|${e.$2.millisecondsSinceEpoch}').toList();
    await _prefs.setStringList('recentViews', list);
    notifyListeners();
  }

  Future<void> clearRecentViews() async {
    await _prefs.remove('recentViews');
    notifyListeners();
  }

  // ---------------------------------------------------------------- notification preferences
  /// Notification groups switched off on this phone: enquiries · reviews · account.
  List<String> get mutedNotifGroups => _prefs.getStringList('mutedNotifGroups') ?? const [];
  bool notifGroupOn(String group) => !mutedNotifGroups.contains(group);
  Future<void> setNotifGroup(String group, bool on) async {
    final set = mutedNotifGroups.toSet();
    on ? set.remove(group) : set.add(group);
    await _prefs.setStringList('mutedNotifGroups', set.toList());
    NotifPrefs.muted = set;
    notifyListeners();
  }
}
