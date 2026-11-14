import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/getthere/route_options.dart';

final _tokyo = Fares({
  'city': 'Tokyo',
  'country': 'Japan',
  'currency': 'JPY',
  'taxi': {'start': 500, 'perKm': 400, 'minimum': 500},
  'transit': {'single': 210, 'dayPass': 800},
  'rideApps': ['GO', 'Uber'],
});

void main() {
  test('a nearby place: walking first, no public transport for a few steps', () {
    final o = routeOptions(0.4, _tokyo);
    expect(o.map((x) => x.mode), [TravelMode.walk, TravelMode.taxi]);
    expect(o.first.free, isTrue);
    expect(suggestedMode(0.4), TravelMode.walk);
  });

  test('across town: walking, public transport and a taxi, with costs', () {
    final o = routeOptions(5, _tokyo); // 6.5 km by road
    expect(o.map((x) => x.mode), [TravelMode.walk, TravelMode.transit, TravelMode.taxi]);
    final walk = o[0], transit = o[1], taxi = o[2];
    expect(walk.minutes, 81);
    expect(walk.note, 'A long walk');
    expect(transit.costLow, 210);
    expect(transit.note, 'Day pass JPY 800');
    expect(taxi.costLow, closeTo(500 + 400 * 6.5, 0.01));
    expect(taxi.costHigh! / taxi.costLow!, closeTo(1.2, 0.001));
    expect(taxi.note, 'Or GO, Uber');
    expect(taxi.minutes < transit.minutes, isTrue);
    expect(suggestedMode(5), TravelMode.transit);
  });

  test('without the city’s fares there are still times, just no costs', () {
    final o = routeOptions(3, null);
    expect(o.length, 3);
    expect(o[1].costLow, isNull);
    expect(o[2].costLow, isNull);
  });

  test('a taxi never costs less than the minimum fare', () {
    final f = Fares({'currency': 'SGD', 'taxi': {'start': 4.8, 'perKm': 0.7, 'minimum': 10}});
    expect(routeOptions(0.5, f).last.costLow, 10);
  });

  test('fares read well in any currency', () {
    expect(fareRange('JPY', 3100, 3720), 'JPY 3,100–3,700');
    expect(fareRange('JPY', 210, 252), 'JPY 210–250');
    expect(fareRange('SGD', 2.1, 2.52), 'SGD 2.1–2.5');
    expect(fareRange('JPY', 210, 210), 'JPY 210');
    expect(minutesText(25), 'about 25 min');
    expect(minutesText(70), 'about 1 h 10 min');
    expect(distanceText(0.65), '650 m');
    expect(distanceText(4.24), '4.2 km');
  });

  test('Google Maps starts from where the phone is and goes to the place', () {
    final u = googleMapsDirections('Senso-ji, Tokyo, Japan', TravelMode.transit);
    expect(u.toString(), 'https://www.google.com/maps/dir/?api=1&destination=Senso-ji%2C+Tokyo%2C+Japan&travelmode=transit');
    expect(u.queryParameters.containsKey('origin'), isFalse, reason: 'the location stays on the phone');
  });
}
