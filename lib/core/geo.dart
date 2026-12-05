import 'dart:math' as math;

class GeoPoint2 {
  final double lat;
  final double lng;
  const GeoPoint2(this.lat, this.lng);

  static GeoPoint2? fromMap(Object? m) {
    if (m is Map) {
      final lat = m['lat'];
      final lng = m['lng'];
      if (lat is num && lng is num) return GeoPoint2(lat.toDouble(), lng.toDouble());
    }
    return null;
  }
}

/// Places a buyer can choose as their delivery location (no live GPS — out of scope).
class Place {
  final String name;
  final String nameNe;
  final String region;
  final GeoPoint2 point;
  const Place(this.name, this.nameNe, this.region, this.point);
}

const places = <Place>[
  Place('Kupondole, Lalitpur', 'कुपण्डोल, ललितपुर', 'Bagmati', GeoPoint2(27.6870, 85.3160)),
  Place('Kathmandu', 'काठमाडौं', 'Bagmati', GeoPoint2(27.7172, 85.3240)),
  Place('Lalitpur', 'ललितपुर', 'Bagmati', GeoPoint2(27.6644, 85.3188)),
  Place('Bhaktapur', 'भक्तपुर', 'Bagmati', GeoPoint2(27.6710, 85.4298)),
  Place('Baneshwor, Kathmandu', 'बानेश्वर, काठमाडौं', 'Bagmati', GeoPoint2(27.6915, 85.3420)),
  Place('Balaju, Kathmandu', 'बालाजु, काठमाडौं', 'Bagmati', GeoPoint2(27.7300, 85.3000)),
  Place('Kalimati, Kathmandu', 'कालीमाटी, काठमाडौं', 'Bagmati', GeoPoint2(27.6990, 85.2960)),
  Place('Pokhara', 'पोखरा', 'Gandaki', GeoPoint2(28.2096, 83.9856)),
  Place('Bharatpur, Chitwan', 'भरतपुर, चितवन', 'Bagmati', GeoPoint2(27.6766, 84.4300)),
  Place('Biratnagar', 'विराटनगर', 'Koshi', GeoPoint2(26.4525, 87.2718)),
  Place('Dharan', 'धरान', 'Koshi', GeoPoint2(26.8125, 87.2836)),
  Place('Birgunj', 'वीरगञ्ज', 'Madhesh', GeoPoint2(27.0104, 84.8777)),
  Place('Janakpur', 'जनकपुर', 'Madhesh', GeoPoint2(26.7288, 85.9263)),
  Place('Butwal', 'बुटवल', 'Lumbini', GeoPoint2(27.7006, 83.4483)),
  Place('Nepalgunj', 'नेपालगञ्ज', 'Lumbini', GeoPoint2(28.0500, 81.6167)),
  Place('Dhangadhi', 'धनगढी', 'Sudurpashchim', GeoPoint2(28.6833, 80.6000)),
];

Place? placeByName(String? name) {
  if (name == null) return null;
  for (final p in places) {
    if (p.name == name) return p;
  }
  return null;
}

/// Straight-line distance in km (haversine).
double distanceKm(GeoPoint2 a, GeoPoint2 b) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLng = rad(b.lng - a.lng);
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(h));
}

String formatKm(double km) => km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
