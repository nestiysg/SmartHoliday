// Trips and Travel Bags as the website's API sends them (`holiday.php`, `bag.php`).
// Every object keeps the JSON it came from, so the app can store it on the phone as it is
// and keep anything the website adds later.

Map<String, dynamic> asMap(Object? v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<Map<String, dynamic>> asMaps(Object? v) => v is List ? [for (final x in v.whereType<Map>()) x.cast<String, dynamic>()] : <Map<String, dynamic>>[];
List<String> asStrings(Object? v) => v is List ? [for (final x in v) if (x != null && '$x'.isNotEmpty) '$x'] : <String>[];
num? asNum(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');
String asText(Object? v) => v == null ? '' : '$v';

/// A trip in "My trips" (`holiday.php?action=list`).
class TripSummary {
  TripSummary(this.json);
  final Map<String, dynamic> json;

  int get id => (json['id'] as num).toInt();
  String get title => asText(json['title']);
  bool get visited => json['visited'] == true;
  DateTime get createdAt => DateTime.fromMillisecondsSinceEpoch(asNum(json['createdAt'])?.toInt() ?? 0);
  Map<String, dynamic> get summary => asMap(json['summary']);
  Map<String, dynamic> get inputs => asMap(json['inputs']);
  String get currency => asText(summary['currency']);
  num? get total => asNum(summary['total']);
  int? get days => asNum(summary['days'])?.toInt();
  List<String> get destinations => asStrings(summary['destinations']);
  String get startDate => asText(summary['startDate']).isNotEmpty ? asText(summary['startDate']) : asText(inputs['startDate']);
  int get bagItems => asNum(json['bagItems'])?.toInt() ?? 0;
  List<Map<String, dynamic>> get places => asMaps(summary['places']);
  Map<String, dynamic> get fromPlace => asMap(summary['fromPlace']);

  /// The start date, or null if the trip has none.
  DateTime? get start => DateTime.tryParse(startDate);
}

/// One trip with its plan (`holiday.php?action=get`).
class Trip {
  Trip(this.json);
  final Map<String, dynamic> json;

  int get id => (json['id'] as num).toInt();
  String get title => asText(json['title']);
  bool get visited => json['visited'] == true;
  Map<String, dynamic> get inputs => asMap(json['inputs']);
  PlanView get plan => PlanView(asMap(json['plan']));
  Object? get checklist => json['checklist'];

  /// The same trip as a "My trips" row (for trips kept on the phone).
  TripSummary toSummary({int bagItems = 0}) {
    final p = plan;
    return TripSummary({
      'id': id,
      'title': title,
      'createdAt': json['createdAt'],
      'visited': visited,
      'inputs': inputs,
      'bagItems': bagItems,
      'summary': {
        'currency': p.currency,
        'total': p.budget['estimatedTotal'],
        'days': p.trip['days'],
        'destinations': p.trip['destinations'] ?? [],
        'startDate': p.trip['startDate'] ?? '',
        'places': p.json['places'] ?? [],
        'fromPlace': p.json['fromPlace'],
      },
    });
  }
}

/// Typed reading of a Smart Holiday plan (the JSON the website's planner saves).
class PlanView {
  PlanView(this.json);
  final Map<String, dynamic> json;

  String get title => asText(json['title']);
  String get summary => asText(json['summary']);
  String get currency => asText(json['currency']);
  Map<String, dynamic> get trip => asMap(json['trip']);
  Map<String, dynamic> get budget => asMap(json['budget']);
  List<Map<String, dynamic>> get flights => asMaps(json['flights']);
  List<Map<String, dynamic>> get hotels => asMaps(json['hotels']);
  List<Map<String, dynamic>> get itinerary => asMaps(json['itinerary']);
  List<Map<String, dynamic>> get extraDestinations => asMaps(json['extraDestinations']);
  Map<String, dynamic> get food => asMap(json['food']);
  List<Map<String, dynamic>> get transport => asMaps(json['transport']);
  List<Map<String, dynamic>> get visa => asMaps(json['visa']);
  List<Map<String, dynamic>> get costs => asMaps(json['costs']);
  List<Map<String, dynamic>> get tips => asMaps(json['tips']);
  List<Map<String, dynamic>> get options => asMaps(json['options']);
  List<String> get assumptions => asStrings(json['assumptions']);

  /// When the planner searched the prices (the estimates are as of then).
  DateTime? get generatedAt => DateTime.tryParse(asText(json['generatedAt']))?.toLocal();

  /// The website's sample plan (no real search behind it).
  bool get example => json['example'] == true;

  /// The plan was removed after 6 months (Google Search rules) but the trip kept its Travel Bag.
  bool get removed => json['planRemoved'] != null;

  /// Flights and hotels were removed after 6 months.
  bool get groundedRemoved => json['groundedRemoved'] != null;
}

class BagGroup {
  BagGroup(this.json);
  final Map<String, dynamic> json;
  int get id => (json['id'] as num).toInt();
  String get name => asText(json['name']);
}

enum BagKind { file, link, text }

class BagItem {
  BagItem(this.json);
  final Map<String, dynamic> json;

  int get id => (json['id'] as num).toInt();
  int get groupId => (json['groupId'] as num).toInt();
  BagKind get kind => switch (json['kind']) {
    'link' => BagKind.link,
    'text' => BagKind.text,
    _ => BagKind.file,
  };
  String get name => asText(json['name']);
  String get mime => asText(json['mime']);
  String get fileName => asText(json['fileName']);
  String get url => asText(json['url']);
  String get text => asText(json['text']);
  int get size => asNum(json['size'])?.toInt() ?? 0;
  DateTime get updatedAt => DateTime.fromMillisecondsSinceEpoch(asNum(json['updatedAt'])?.toInt() ?? 0);
  bool get isPdf => mime == 'application/pdf';
  bool get isImage => mime.startsWith('image/');

  /// On the phone: the downloaded copy (a path inside the trip's offline folder).
  String? get localFile => json['localFile'] as String?;

  /// Added on the phone while offline and not uploaded yet (it has a temporary negative id).
  bool get pending => id < 0;

  /// The words searched by the Travel Bag's search box.
  String get searchText => '$name $fileName $url $text'.toLowerCase();
}

/// A trip's Travel Bag (`bag.php?action=get`).
class Bag {
  Bag(this.json);
  final Map<String, dynamic> json;

  List<BagGroup> get groups => [for (final g in asMaps(json['groups'])) BagGroup(g)];
  List<BagItem> get items => [for (final i in asMaps(json['items'])) BagItem(i)];
  Map<String, dynamic> get storage => asMap(json['storage']);
  int get usedBytes => asNum(storage['usedBytes'])?.toInt() ?? 0;
  int? get limitBytes => asNum(storage['limitBytes'])?.toInt();
  int get maxFileBytes => asNum(json['maxFileBytes'])?.toInt() ?? 10 * 1024 * 1024;

  List<BagItem> itemsIn(int groupId) => items.where((i) => i.groupId == groupId).toList();
}

/// "3.4 MB", "820 KB".
String formatBytes(int n) {
  if (n >= 1024 * 1024) {
    final mb = n / (1024 * 1024);
    return '${mb >= 10 ? mb.round() : (mb * 10).round() / 10} MB';
  }
  if (n >= 1024) return '${(n / 1024).round()} KB';
  return '$n B';
}

/* ---------------- links to live prices (search pages, as on the website) ---------------- */

/// Google Flights search for this flight, as the website's `flightLink()`.
String flightLink(Map<String, dynamic> f, PlanView p) {
  final from = asText(f['fromCode']).isNotEmpty ? asText(f['fromCode']) : asText(p.trip['from']);
  final dests = asStrings(p.trip['destinations']);
  final to = asText(f['toCode']).isNotEmpty ? asText(f['toCode']) : (dests.isEmpty ? '' : dests.first);
  final date = asText(f['date']).isNotEmpty ? asText(f['date']) : asText(p.trip['startDate']);
  final end = asText(p.trip['endDate']);
  final cabin = asText(f['cabin']);
  final q = 'Flights from $from to $to${date.isNotEmpty ? ' on $date' : ''}${end.isNotEmpty ? ' returning $end' : ''}'
      '${RegExp('business|first|premium', caseSensitive: false).hasMatch(cabin) ? ' $cabin' : ''}';
  return 'https://www.google.com/travel/flights?q=${Uri.encodeComponent(q)}&hl=en&curr=${Uri.encodeComponent(p.currency.isEmpty ? 'USD' : p.currency)}';
}

/// Google Hotels page for this hotel, as the website's `hotelLink()` (the dates are picked there).
String hotelLink(Map<String, dynamic> h, PlanView p) =>
    'https://www.google.com/travel/search?q=${Uri.encodeComponent('${asText(h['name'])}, ${asText(h['city'])}')}&hl=en&curr=${Uri.encodeComponent(p.currency.isEmpty ? 'USD' : p.currency)}';

/* ---------------- price ranges (as the website's holiday_band) ---------------- */

/// The widest range shown: the high end is at most 20% above the low end.
const kRangeMax = 1.2;

/// Low and high for a price, never more than 20% apart, as the website's `holiday_band()` and
/// `holiday_nice_band()`: the plan's own range when it is that narrow and includes the typical
/// price, otherwise 5% below to 14% above the typical price; rounded to tidy steps.
(num, num) priceBand(num typ, [num? low, num? high]) {
  final (num l, num h) = low != null && high != null && low > 0 && low <= typ && high >= typ && high <= low * kRangeMax ? (low, high) : (typ * 0.95, typ * 1.14);
  num nice(num v, {bool up = false}) {
    final step = v < 100 ? 5 : (v < 1000 ? 10 : (v < 10000 ? 50 : 100));
    return (up ? (v / step).ceil() : (v / step).floor()) * step;
  }

  final lo = nice(l);
  var hi = nice(h, up: true);
  if (hi > lo * kRangeMax) hi = nice(lo * kRangeMax);
  if (hi < lo) hi = lo;
  return (lo, hi);
}

/* ---------------- a day's own details (website 88) ---------------- */

/// Where the traveller stays at the end of a day: a hotel, home, or another place.
class DayStay {
  const DayStay(this.name, {this.address = '', this.kind = 'hotel'});
  final String name, address;

  /// 'hotel', 'home' or 'other'.
  final String kind;

  static DayStay? of(Map<String, dynamic> day) {
    final s = asMap(day['stay']);
    final name = asText(s['name']);
    return name.isEmpty ? null : DayStay(name, address: asText(s['address']), kind: asText(s['kind']).isEmpty ? 'other' : asText(s['kind']));
  }

  Map<String, dynamic> toJson() => {'name': name, 'address': address, 'kind': kind};
}

/// The Travel Bag documents linked to a day (tickets, bookings), by item id.
List<int> dayDocs(Map<String, dynamic> day) => [
  for (final x in (day['docs'] is List ? day['docs'] as List : const [])) ?asNum(x)?.toInt(),
];

/* ---------------- today's exchange rates (website 89) ---------------- */

/// The traveller's home currency against the currencies of the trip's countries.
class TripFx {
  TripFx(this.json);
  final Map<String, dynamic> json;
  String get base => asText(json['base']);
  List<({String currency, String country, double rate})> get rates => [
    for (final r in asMaps(json['rates']))
      if (asNum(r['rate']) case final v? when v > 0) (currency: asText(r['currency']), country: asText(r['country']), rate: v.toDouble()),
  ];
  DateTime? get updatedAt => asNum(json['updatedAt']) == null ? null : DateTime.fromMillisecondsSinceEpoch(asNum(json['updatedAt'])!.toInt() * 1000);
  String get source => asText(json['source']);
  String get sourceUrl => asText(json['sourceUrl']);
}

/* ---------------- "Nestiy's shot" (website 89) ---------------- */

/// A popular photo spot of a day and how people take their best-loved photo there. [image] is an
/// original Nestiy picture drawn for the guide (no one's photo is used); null shows Nestiy's art.
class ShotSpot {
  ShotSpot(this.json);
  final Map<String, dynamic> json;
  String get name => asText(json['name']);
  String get place => asText(json['place']);
  String get why => asText(json['why']);
  String get bestTime => asText(json['bestTime']);
  String get standWhere => asText(json['standWhere']);
  String get angle => asText(json['angle']);
  String get pose => asText(json['pose']);
  String get tip => asText(json['tip']);
  String get search => asText(json['search']).isNotEmpty ? asText(json['search']) : '$name photo';
  String get nestiyPose => asText(json['nestiyPose']);
  String? get image => asText(json['image']).startsWith('https://') ? asText(json['image']) : null;
}

List<ShotSpot> dayShots(Map<String, dynamic> day) => [for (final s in asMaps(asMap(day['shots'])['spots'])) ShotSpot(s)];
