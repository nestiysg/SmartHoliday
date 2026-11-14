import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../trips/models.dart';

/// The usual taxi and public transport fares in a city, in its own currency (the website's
/// `holiday.php?action=fares`, website 85).
class Fares {
  Fares(this.json);
  final Map<String, dynamic> json;

  String get city => asText(json['city']);
  String get country => asText(json['country']);
  String get currency => asText(json['currency']);
  Map<String, dynamic> get _taxi => asMap(json['taxi']);
  Map<String, dynamic> get _transit => asMap(json['transit']);
  double get taxiStart => asNum(_taxi['start'])?.toDouble() ?? 0;
  double get taxiPerKm => asNum(_taxi['perKm'])?.toDouble() ?? 0;
  double get taxiMinimum => asNum(_taxi['minimum'])?.toDouble() ?? 0;
  String get taxiNote => asText(_taxi['note']);
  double get transitSingle => asNum(_transit['single'])?.toDouble() ?? 0;
  double get transitDayPass => asNum(_transit['dayPass'])?.toDouble() ?? 0;
  String get transitNote => asText(_transit['note']);
  List<String> get rideApps => asStrings(json['rideApps']);
  bool get hasTaxi => taxiStart > 0 || taxiPerKm > 0;
}

enum TravelMode {
  walk('Walk', 'walking'),
  transit('Public transport', 'transit'),
  taxi('Taxi', 'driving');

  const TravelMode(this.label, this.googleMode);
  final String label;

  /// Google Maps' `travelmode` for directions.
  final String googleMode;
}

/// One way to get there: about how long it takes and what it costs (null: not known).
class RouteOption {
  const RouteOption(this.mode, {required this.minutes, this.costLow, this.costHigh, this.currency = '', this.note = ''});
  final TravelMode mode;
  final int minutes;
  final double? costLow, costHigh;
  final String currency;
  final String note;
  bool get free => mode == TravelMode.walk;
}

/// Roads and paths are longer than a straight line: about 1.3 times in cities.
double roadKm(double straightKm) => math.max(0.05, straightKm * 1.3);

/// Walking, public transport and a taxi from a place [straightKm] away (as the crow flies), with
/// estimated times and, when the city's [fares] are known, costs.
List<RouteOption> routeOptions(double straightKm, Fares? fares) {
  final km = roadKm(straightKm);
  final cur = fares?.currency ?? '';
  final walkMin = (km / 4.8 * 60).round();
  final options = <RouteOption>[
    RouteOption(TravelMode.walk, minutes: math.max(1, walkMin), note: walkMin > 60 ? 'A long walk' : ''),
  ];
  if (km >= 0.8) {
    final single = fares?.transitSingle ?? 0;
    // longer journeys often need a change or a longer-distance fare
    final rides = km > 15 ? 2 : 1;
    options.add(
      RouteOption(
        TravelMode.transit,
        minutes: (10 + km / 22 * 60).round(),
        costLow: single > 0 ? single * rides : null,
        costHigh: single > 0 ? single * rides * 1.2 : null,
        currency: cur,
        note: [
          if (rides > 1) 'May need a change',
          if ((fares?.transitDayPass ?? 0) > 0) 'Day pass ${fareText(cur, fares!.transitDayPass)}',
        ].join(' · '),
      ),
    );
  }
  final taxi = fares != null && fares.hasTaxi ? math.max(fares.taxiMinimum, fares.taxiStart + fares.taxiPerKm * km) : null;
  options.add(
    RouteOption(
      TravelMode.taxi,
      minutes: math.max(3, (4 + km / 24 * 60).round()),
      costLow: taxi,
      costHigh: taxi == null ? null : taxi * 1.2, // traffic and surcharges
      currency: cur,
      note: fares != null && fares.rideApps.isNotEmpty ? 'Or ${fares.rideApps.join(', ')}' : '',
    ),
  );
  return options;
}

/// The way to suggest first: walk when it's close, otherwise public transport.
TravelMode suggestedMode(double straightKm) => roadKm(straightKm) <= 1.5 ? TravelMode.walk : TravelMode.transit;

/// Google Maps directions to [destination] (a place name with its city and country). With no
/// starting point Google Maps starts from where the phone is, so the location stays on the phone.
Uri googleMapsDirections(String destination, TravelMode mode) => Uri.https('www.google.com', '/maps/dir/', {
  'api': '1',
  'destination': destination,
  'travelmode': mode.googleMode,
});

final _whole = NumberFormat.decimalPattern();
final _one = NumberFormat('#,##0.0');

/// A fare in its currency: small amounts keep a decimal (SGD 2.1), bigger ones are whole.
String fareText(String currency, double v) {
  final n = v < 10 && v != v.roundToDouble() ? _one.format(v) : _whole.format(v.round());
  return currency.isEmpty ? n : '$currency $n';
}

/// A cost range such as "JPY 2,300–2,800", rounded to tidy steps and at most 20% wide.
String fareRange(String currency, double low, double high) {
  double step(double v) => v < 10 ? 0.1 : (v < 100 ? 1 : (v < 1000 ? 10 : (v < 10000 ? 50 : 100)));
  final lo = (low / step(low)).floor() * step(low);
  var hi = (high / step(high)).ceil() * step(high);
  if (hi > lo * kRangeMax) hi = (lo * kRangeMax / step(lo)).floor() * step(lo);
  if ((hi - lo).abs() < step(lo) / 2) return fareText(currency, lo);
  final a = fareText('', lo), b = fareText('', hi);
  return currency.isEmpty ? '$a–$b' : '$currency $a–$b';
}

/// "about 25 min" / "about 1 h 10 min".
String minutesText(int m) => m < 60 ? 'about $m min' : 'about ${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} min'}';

/// "650 m" / "4.2 km".
String distanceText(double km) => km < 1 ? '${(km * 1000 / 10).round() * 10} m' : '${km < 10 ? _one.format(km) : _whole.format(km.round())} km';
