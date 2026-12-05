import 'package:flutter_test/flutter_test.dart';
import 'package:khoj/core/geo.dart';
import 'package:khoj/core/strings.dart';

void main() {
  test('English and Nepali text are available', () {
    expect(Strings.of('en', 'logIn'), 'Log in');
    expect(Strings.of('ne', 'logIn'), 'लग इन');
    expect(Strings.of('ne', 'priceIndicative'), Strings.of('en', 'priceIndicative')); // falls back to English
  });

  test('distance between Kupondole and Balaju is about 5 km', () {
    final kupondole = placeByName('Kupondole, Lalitpur')!.point;
    final balaju = placeByName('Balaju, Kathmandu')!.point;
    final km = distanceKm(kupondole, balaju);
    expect(km, greaterThan(4));
    expect(km, lessThan(7));
  });
}
