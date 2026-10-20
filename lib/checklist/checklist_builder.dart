import 'dart:convert';
import 'dart:math' as math;

import 'checklist_data.dart';

// The travel checklist, ported from the website's assets/js/travel-checklist.js (build()).
// Item keys must stay exactly the same as the website's, because the ticks are saved to the
// account under those keys and shown on both. Keep the two in step when the website changes;
// the knowledge tables come from tools/gen_checklist_data.js.

class ChecklistItem {
  const ChecklistItem({required this.key, required this.text, this.why = '', this.shop = '', this.customId});

  /// "category:item" slug, the same as the website's.
  final String key;
  final String text;
  final String why;

  /// What to search for in online stores ('' = nothing to buy).
  final String shop;

  /// Set for the traveller's own items.
  final String? customId;
}

class ChecklistGroup {
  ChecklistGroup(this.name, [List<ChecklistItem>? items]) : items = items ?? [];
  final String name;
  final List<ChecklistItem> items;
}

class Weather {
  Weather({this.lowC, this.highC, this.rain = '', this.snow = false, this.src = 'plan'});
  num? lowC, highC;
  String rain;
  bool snow;
  String src;

  num? get lo => lowC ?? highC;
  num? get hi => highC ?? lowC;
  String get band {
    final h = hi ?? 20;
    return h <= 10 ? 'cold' : h <= 18 ? 'cool' : h <= 26 ? 'warm' : 'hot';
  }

  String get range => '${lo != null ? '$lo–' : ''}$hi°C';
}

/// A store link for "Buy" (opens that store's own search).
class Store {
  const Store(this.name, this._url);
  final String name;
  final String Function(String q) _url;
  String url(String q) => _url(q);
}

class Checklist {
  Checklist({required this.groups, required this.facts, required this.who, required this.weather, required this.cls, required this.days, required this.home, required this.stores});
  final List<ChecklistGroup> groups;
  final List<String> facts;
  final String who;
  final Weather? weather;
  final String cls;
  final int days;
  final String home;
  final List<Store> stores;
}

/// Ticks and the traveller's own items, saved with the trip (`holiday.php?action=checklist`).
class ChecklistState {
  ChecklistState({Map<String, bool>? done, List<CustomItem>? custom, List<String>? removed})
    : done = done ?? {},
      custom = custom ?? [],
      removed = removed ?? [];
  final Map<String, bool> done;
  final List<CustomItem> custom;

  /// Keys of built-in items the traveller removed (shared with the website).
  final List<String> removed;

  factory ChecklistState.fromJson(Object? j) {
    if (j is! Map) return ChecklistState();
    final done = <String, bool>{};
    final d = j['done'];
    if (d is Map) {
      d.forEach((k, v) {
        if (v == true) done[k.toString()] = true;
      });
    }
    final custom = <CustomItem>[];
    final c = j['custom'];
    if (c is List) {
      for (final x in c.whereType<Map>()) {
        final item = (x['item'] ?? '').toString().trim();
        if (item.isNotEmpty) custom.add(CustomItem(cat: (x['cat'] ?? 'My items').toString(), item: item, id: (x['id'] ?? '').toString()));
      }
    }
    final removed = <String>[];
    final r = j['removed'];
    if (r is List) {
      for (final k in r.whereType<String>()) {
        if (k.isNotEmpty && !removed.contains(k)) removed.add(k);
      }
    }
    return ChecklistState(done: done, custom: custom, removed: removed);
  }

  Map<String, dynamic> toJson() => {'done': done, 'custom': [for (final c in custom) c.toJson()], 'removed': removed};

  ChecklistState copy() => ChecklistState(done: Map.of(done), custom: List.of(custom), removed: List.of(removed));
}

class CustomItem {
  const CustomItem({required this.cat, required this.item, required this.id});
  final String cat, item, id;
  Map<String, dynamic> toJson() => {'cat': cat, 'item': item, 'id': id};
}

const kChecklistOrder = [
  'Documents', 'Money', 'Electronics', 'Clothing', 'Toiletries', 'Health', 'Flight & comfort', 'Activities',
  'Local customs', 'Infant', 'Toddler', 'Children', 'Teens', 'Before you leave',
];

String slug(String s) {
  var out = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return out.length > 60 ? out.substring(0, 60) : out;
}

String countryKey(Object? raw) {
  final s = (raw ?? '').toString().toLowerCase().trim();
  if (s.isEmpty) return '';
  if (kAlias.containsKey(s)) return kAlias[s]!;
  if (kPower.containsKey(s) || kMoney.containsKey(s) || kSpecial.containsKey(s)) return s;
  if (kCity.containsKey(s)) return kCity[s]!;
  for (final c in kCity.keys) {
    if (s.contains(c)) return kCity[c]!;
  }
  return s;
}

String titleCase(String s) => s
    .replaceAllMapped(RegExp(r'\b\w'), (m) => m[0]!.toUpperCase())
    .replaceFirst('Of America', 'of America')
    .replaceFirst(RegExp(r'\bUae\b'), 'UAE');

/* ---------------- online shopping support ---------------- */

String _enc(String q) => Uri.encodeComponent(q);

/// Stores by the traveller's home country (at most three).
List<Store> storesFor(String home, {Map<String, String> amazonTags = const {}}) {
  final out = <Store>[];
  Store amz(String dom) => Store('Amazon', (q) => 'https://www.$dom/s?k=${_enc(q)}${amazonTags[dom] != null ? '&tag=${_enc(amazonTags[dom]!)}' : ''}');
  final sea = kSea[home];
  if (sea != null) {
    out.add(Store('Shopee', (q) => 'https://${sea[0]}/search?keyword=${_enc(q)}'));
    out.add(Store('Lazada', (q) => 'https://www.${sea[1]}/catalog/?q=${_enc(q)}'));
  }
  if (kAmazon[home] != null) out.add(amz(kAmazon[home]!));
  if (home == 'united states of america') {
    out.add(Store('Walmart', (q) => 'https://www.walmart.com/search?q=${_enc(q)}'));
    out.add(Store('Target', (q) => 'https://www.target.com/s?searchTerm=${_enc(q)}'));
  }
  if (home == 'united kingdom') out.add(Store('Argos', (q) => 'https://www.argos.co.uk/search/${_enc(q)}/'));
  if (home == 'india') out.add(Store('Flipkart', (q) => 'https://www.flipkart.com/search?q=${_enc(q)}'));
  if (home == 'japan') out.add(Store('Rakuten', (q) => 'https://search.rakuten.co.jp/search/mall/${_enc(q)}/'));
  if (home == 'united arab emirates' || home == 'saudi arabia') {
    out.add(Store('noon', (q) => 'https://www.noon.com/${home == 'saudi arabia' ? 'saudi-en' : 'uae-en'}/search/?q=${_enc(q)}'));
  }
  if (home == 'australia') out.add(Store('eBay', (q) => 'https://www.ebay.com.au/sch/i.html?_nkw=${_enc(q)}'));
  if (home == 'sri lanka') out.add(Store('Daraz', (q) => 'https://www.daraz.lk/catalog/?q=${_enc(q)}'));
  if (home == 'pakistan' || home == 'bangladesh' || home == 'nepal') {
    final tld = home == 'pakistan' ? 'pk' : home == 'bangladesh' ? 'com.bd' : 'com.np';
    out.add(Store('Daraz', (q) => 'https://www.daraz.$tld/catalog/?q=${_enc(q)}'));
  }
  if (out.length < 2) {
    if (kAmazon[home] == null) out.add(amz('amazon.com'));
    out.add(Store('Google Shopping', (q) => 'https://www.google.com/search?tbm=shop&q=${_enc(q)}'));
  }
  return out.take(3).toList();
}

RegExp _i(String p) => RegExp(p, caseSensitive: false);

// What to search for: a fixed query, null (nothing to buy) or a function of the match.
final List<(RegExp, Object?)> _shop = [
  (_i(r'^plug adapter for .*type ([A-O](?: \/ [A-O])*)'), (RegExpMatch m) => 'travel adapter type ${m[1]!.split(' / ')[0]}'),
  (_i(r'universal travel adapter'), 'universal travel adapter usb'), (_i(r'check your devices say 100'), 'travel voltage converter 110v 220v'),
  (_i(r'power bank'), 'power bank 10000mAh'), (_i(r'multi-socket|extension'), 'travel extension socket usb'), (_i(r'waterproof phone pouch'), 'waterproof phone pouch'),
  (_i(r'^phone and chargers'), 'usb c fast charger travel'), (_i(r'esim|pocket wi-fi'), null),
  (_i(r'winter coat|down or padded'), 'packable down jacket'), (_i(r'thermal base layers'), 'thermal base layer set'), (_i(r'jumpers? \/ fleeces|fleece'), 'fleece jacket'),
  (_i(r'gloves, beanie and scarf'), 'winter gloves beanie scarf set'), (_i(r'warm socks'), 'thermal socks'), (_i(r'hand warmers'), 'hand warmers'),
  (_i(r'waterproof boots'), 'waterproof snow boots'), (_i(r'waterproof gloves'), 'waterproof gloves'), (_i(r'umbrella|rain jacket'), 'compact travel umbrella'),
  (_i(r'light jacket or warm hoodie'), 'packable light jacket'), (_i(r'sun hat|cap and sunglasses'), 'sun hat'), (_i(r'sandals'), 'travel sandals'),
  (_i(r'breathable cotton|linen'), 'linen shirt quick dry'), (_i(r'walking shoes'), 'comfortable walking shoes'), (_i(r'smart outfit'), null),
  (_i(r'sunscreen spf|^sunscreen'), 'sunscreen spf 50'), (_i(r'reef-safe sunscreen'), 'reef safe sunscreen'), (_i(r'water bottle|electrolyte'), 'collapsible water bottle'),
  (_i(r'travel-size toiletries'), 'travel toiletry bottles set'), (_i(r'lip balm'), 'lip balm moisturiser'), (_i(r'first-aid kit'), 'travel first aid kit'),
  (_i(r'hand sanitiser'), 'hand sanitiser travel size'), (_i(r'insect repellent'), 'insect repellent'), (_i(r'motion-sickness'), 'motion sickness bands'),
  (_i(r'neck pillow'), 'travel neck pillow eye mask earplugs'), (_i(r'compression socks'), 'compression socks flight'), (_i(r'noise-cancelling'), 'noise cancelling headphones'),
  (_i(r'swimwear|quick-dry towel'), 'quick dry travel towel'), (_i(r'hiking shoes|daypack'), 'hiking daypack'), (_i(r'rain shell'), 'packable rain jacket'),
  (_i(r'ski wear|goggles'), 'ski goggles'), (_i(r'binoculars'), 'compact binoculars'), (_i(r'portable fan|poncho'), 'portable handheld fan'),
  (_i(r'coin purse'), 'coin purse'), (_i(r'small hand towel'), 'hand towel handkerchief'), (_i(r'picnic mat'), 'picnic mat waterproof'), (_i(r'sarong'), 'sarong'),
  (_i(r'scarf'), 'lightweight scarf'), (_i(r'covers shoulders and knees|modest'), 'lightweight long sleeve shirt'), (_i(r'rash guard|snorkel'), 'snorkel mask set'),
  (_i(r'dry bag'), 'dry bag'), (_i(r'^nappies'), 'diapers travel pack'), (_i(r'wipes, nappy cream|changing mat'), 'portable changing mat'),
  (_i(r'formula \/ baby food'), 'formula dispenser travel'), (_i(r'bottles, steriliser'), 'steriliser bags baby bottles'), (_i(r'baby carrier|sling'), 'baby carrier'),
  (_i(r'stroller blanket'), 'stroller blanket'), (_i(r'stroller'), 'lightweight travel stroller'), (_i(r'infant car seat'), 'infant car seat travel'),
  (_i(r'thermometer'), 'baby thermometer'), (_i(r'snowsuit'), 'baby snowsuit'), (_i(r'baby sun hat'), 'baby sun hat'), (_i(r'spill-proof cup'), 'spill proof cup'),
  (_i(r'pull-ups'), 'pull up diapers'), (_i(r'activity bag|stickers'), 'kids travel activity kit'), (_i(r'car seat'), 'travel car seat'),
  (_i(r'kids’ headphones|kids'' headphones'), 'kids headphones'), (_i(r'kids’ sunscreen'), 'kids sunscreen'), (_i(r'booster seat'), 'travel booster seat'),
  (_i(r'warm jacket, hat and gloves for each child'), 'kids winter jacket'), (_i(r'snacks'), null),
];
final _notBuyable = _i(r'^(check|book|request|declare|tell|download|arrange|share|lock|apply|leave|notify|set up|turn on|feed|plan|pack|save|keep|ask|bring your|a note)');

String shopFor(String cat, String text, [bool aiItem = false]) {
  // never link to medicines (see Terms 4.9)
  if (_i(r'medicin|tablet|\bpills?\b|paracetamol|ibuprofen|antibiotic|prescription|\bdrops\b|vaccin|malaria|antihistamine|inhaler').hasMatch(text) &&
      !_i(r'thermometer|bands?\b').hasMatch(text)) {
    return _i(r'thermometer').hasMatch(text) ? 'baby thermometer' : '';
  }
  if (RegExp(r'^(Documents|Before you leave|Money)$').hasMatch(cat) && !_i(r'coin purse|purse|wallet').hasMatch(text)) return '';
  for (final (re, q) in _shop) {
    final m = re.firstMatch(text);
    if (m != null) {
      if (q is String Function(RegExpMatch)) return q(m);
      return (q as String?) ?? '';
    }
  }
  if (aiItem &&
      !_notBuyable.hasMatch(text) &&
      !_i(r'\b(app|apps|ticket|tickets|pass|card|booking|reservation|labels?|visa|form|insurance|cash|fees?|permit|tour)\b').hasMatch(text) &&
      text.length <= 70) {
    return text.replaceAll(RegExp(r'\s*\([^)]*\)'), '').replaceFirst(_i(r'^(a|an|some|your)\s+'), '');
  }
  return '';
}

/* ---------------- weather ---------------- */

Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _maps(Object? v) => v is List ? [for (final x in v.whereType<Map>()) x.cast<String, dynamic>()] : const [];
List<String> _strings(Object? v) => v is List ? [for (final x in v) if (x != null) x.toString()] : const [];
num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');

/// AI weather when the plan has it; otherwise the "Weather" tip; otherwise a typical guess.
Weather? weatherFor(Map<String, dynamic> p) {
  final c = _map(p['climate']);
  if (c.isNotEmpty && (c['lowC'] != null || c['highC'] != null)) {
    return Weather(lowC: _num(c['lowC']), highC: _num(c['highC']), rain: (c['rain'] ?? '').toString(), snow: c['snow'] == true, src: 'plan');
  }
  final tips = _maps(p['tips']).where((t) => _i(r'weather|climate|season').hasMatch((t['title'] ?? '').toString()));
  if (tips.isNotEmpty) {
    final text = (tips.first['text'] ?? '').toString();
    final m = _i(r'(-?\d{1,2})\s*(?:°|º)?\s*C?\s*(?:–|-|to)\s*(-?\d{1,2})\s*°\s*C').firstMatch(text);
    if (m != null) {
      final a = int.parse(m[1]!), b = int.parse(m[2]!);
      return Weather(lowC: math.min(a, b), highC: math.max(a, b), rain: _i(r'rain|wet|monsoon|shower').hasMatch(text) ? 'medium' : '', snow: _i(r'snow').hasMatch(text), src: 'tip');
    }
  }
  final places = _maps(p['places']);
  final start = (_map(p['trip'])['startDate'] ?? '').toString();
  final month = start.length >= 7 ? int.tryParse(start.substring(5, 7)) ?? 0 : 0;
  if (places.isNotEmpty && month > 0) {
    final lat = _num(places.first['lat']) ?? 0;
    final a = lat.abs();
    final mm = lat < 0 ? ((month + 5) % 12) + 1 : month; // flip seasons south of the equator
    final season = (mm == 12 || mm <= 2) ? 'w' : (mm >= 6 && mm <= 8) ? 's' : 'm';
    final t = a < 23
        ? {'w': [22, 30], 'm': [24, 32], 's': [25, 32]}
        : a < 35
        ? {'w': [8, 17], 'm': [14, 24], 's': [24, 33]}
        : a < 50
        ? {'w': [-1, 7], 'm': [8, 18], 's': [17, 28]}
        : {'w': [-8, 1], 'm': [2, 11], 's': [11, 20]};
    return Weather(lowC: t[season]![0], highC: t[season]![1], rain: a < 23 ? 'medium' : '', snow: season == 'w' && a >= 40, src: 'typical');
  }
  return null;
}

double _hours(Object? d) {
  final m = _i(r'(\d+)\s*h(?:\s*(\d+))?').firstMatch((d ?? '').toString());
  return m == null ? 0 : int.parse(m[1]!) + (m[2] != null ? int.parse(m[2]!) / 60 : 0);
}

String _thousands(num n) {
  final s = n.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0 && s[i - 1] != '-') b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/* ---------------- build ---------------- */

Checklist buildChecklist(Map<String, dynamic> p, {Map<String, String> amazonTags = const {}}) {
  final t = _map(p['trip']);
  final groups = <String, ChecklistGroup>{};

  void add(String cat, String text, [String why = '', bool ai = false]) {
    final g = groups.putIfAbsent(cat, () => ChecklistGroup(cat));
    final key = '${slug(cat)}:${slug(text)}';
    if (g.items.any((x) => x.key == key)) return;
    g.items.add(ChecklistItem(key: key, text: text, why: why, shop: shopFor(cat, text, ai)));
  }

  // who is travelling
  final adults = ((_num(t['adults']) ?? 0) == 0 ? 1 : _num(t['adults'])!).toInt();
  final ages = _strings(t['childAges']);
  final nKids = math.max((_num(t['children']) ?? 0).toInt(), ages.length);
  while (ages.length < nKids) {
    ages.add('child');
  }
  final count = <String, int>{'infant': 0, 'toddler': 0, 'child': 0, 'teen': 0};
  for (final g in ages) {
    count[g] = (count[g] ?? 0) + 1;
  }
  final people = adults + nKids;
  final nights = (_num(t['nights']) ?? 0).toInt();
  final days = (_num(t['days']) ?? 0) > 0 ? _num(t['days'])!.toInt() : (nights > 0 ? nights + 1 : 5);
  final packDays = math.min(days, 7);
  final laundry = days > 7;

  // where
  final keys = <String>[
    for (final pl in _maps(p['places'])) countryKey(pl['country']),
    for (final v in _maps(p['visa'])) countryKey(v['country']),
    for (final d in _strings(t['destinations'])) countryKey(d),
  ];
  final seen = <String>{};
  final countries = keys
      .where((k) => k.isNotEmpty && seen.add(k))
      .where((k) => kPower.containsKey(k) || kMoney.containsKey(k) || kSpecial.containsKey(k) || !kCity.containsKey(k))
      .toList();
  final home = countryKey(_map(p['fromPlace'])['country'] ?? t['from'] ?? '');
  final homePower = kPower[home];
  final w = weatherFor(p);
  final cls = ((t['class'] ?? '').toString().isEmpty) ? 'Middle' : t['class'].toString();
  final longest = [0.0, for (final f in _maps(p['flights'])) _hours(f['duration'])].reduce(math.max);
  final text = jsonEncode([p['itinerary'] ?? [], p['transport'] ?? [], p['tips'] ?? [], p['extraDestinations'] ?? [], p['summary'] ?? '']).toLowerCase();
  bool has(String re) => RegExp(re).hasMatch(text);

  /* Documents */
  add('Documents', 'Passport for each traveller ($people)', 'Most countries want at least 6 months’ validity left');
  for (final v in _maps(p['visa'])) {
    final req = (v['requirement'] ?? '').toString();
    if (_i(r'visa[- ]free|not required|no visa').hasMatch(req)) continue;
    final proc = (v['processing'] ?? '').toString();
    add('Documents', '${req.isNotEmpty ? req : 'Visa / entry approval'} for ${v['country']}', '${proc.isNotEmpty ? 'Allow $proc. ' : ''}Apply on the official site only');
  }
  add('Documents', 'Flight tickets / e-tickets', 'Saved offline in your phone and emailed to yourself');
  add('Documents', 'Hotel booking confirmations', 'Immigration may ask where you are staying');
  add('Documents', 'Travel insurance policy and emergency number', nKids > 0 ? 'Make sure every child is covered' : 'Covers medical costs, delays and lost bags');
  add('Documents', 'Copies of passports and visas (photo + paper)', 'Kept apart from the originals');
  if (has(r'car rental|rent a car|self[- ]drive|road trip|driving')) add('Documents', 'Driving licence + International Driving Permit', 'Many countries need the IDP alongside your licence');
  if (nKids > 0) add('Documents', 'Children’s birth certificates (copies)', 'Helpful if names differ or one parent travels alone');
  if (nKids > 0 && adults == 1) add('Documents', 'Consent letter from the other parent', 'Often asked at borders when a child travels with one parent');

  /* Money */
  final cash = <String>[];
  for (final k in countries) {
    final m = kMoney[k];
    if (m != null && !cash.contains(m)) cash.add(m);
  }
  add('Money', 'Some local cash${cash.isNotEmpty ? ' (${cash.join(', ')})' : ''}', 'For taxis, markets and small shops');
  add('Money', 'Two payment cards kept in different bags', 'A back-up if one is lost or blocked');
  add('Money', 'Tell your bank you are travelling and check overseas fees', 'Avoids blocked cards');
  final budget = _map(p['budget']);
  if ((_num(budget['estimatedTotal']) ?? 0) != 0) {
    final cur = (p['currency'] ?? '').toString();
    final low = _num(budget['low']), high = _num(budget['high']);
    add(
      'Money',
      'Trip budget noted on your phone',
      (low != null && low != 0 && high != null && high != 0)
          ? 'Estimated total: $cur ${_thousands(low)} – ${_thousands(high)}'
          : 'Estimated total: $cur ${_thousands(_num(budget['estimatedTotal'])!)}',
    );
  }

  /* Electronics: plugs and voltage */
  final adapterTypes = <String>[];
  for (final k in countries) {
    final pw = kPower[k];
    if (pw == null) continue;
    final dest = pw.$1.split('');
    final fits = homePower != null && dest.any((x) => homePower.$1.contains(x));
    final name = titleCase(k);
    if (!fits) {
      add(
        'Electronics',
        'Plug adapter for $name: type ${dest.join(' / ')}',
        dest.map((x) => '$x = ${kPlug[x]}').join('; ') + (homePower != null ? '. Your plugs from home won’t fit' : ''),
      );
      adapterTypes.addAll(dest);
    } else {
      add('Electronics', 'No plug adapter needed for $name (type ${dest.join(' / ')})', 'Same plug as at home');
    }
    if (homePower != null && (homePower.$2 - pw.$2).abs() >= 60) {
      add(
        'Electronics',
        '$name is ${pw.$2} V (home is ${homePower.$2} V): check your devices say 100–240 V',
        'Phone and laptop chargers usually do. Hair dryers, straighteners and kettles may need a voltage converter or a dual-voltage model',
      );
    }
  }
  if (countries.length > 1 || adapterTypes.length > 2) add('Electronics', 'Universal travel adapter with USB ports', 'One adapter for every stop and several devices');
  add('Electronics', 'Phone and chargers (one cable per device)');
  add('Electronics', 'Power bank in your hand luggage', 'Airlines don’t allow power banks in checked bags');
  add('Electronics', 'eSIM, local SIM or pocket Wi-Fi', 'Maps, translation and ride apps on the go');
  add('Electronics', 'Offline maps and the translation app downloaded', 'Works without signal');
  if (people > 2) add('Electronics', 'Small multi-socket extension', 'Hotel rooms rarely have enough sockets');

  /* Clothing (quantities for the trip length) */
  final per = adults > 1 ? ' each' : '';
  add('Clothing', '$packDays tops / T-shirts$per', laundry ? 'Plan one laundry stop: the trip is $days days' : '');
  add('Clothing', '${packDays + 1} sets of underwear and socks$per');
  add('Clothing', '${(packDays / 3).ceil() + 1} trousers / shorts / skirts$per');
  add('Clothing', 'Sleepwear');
  add('Clothing', 'Comfortable walking shoes (worn in)', 'Expect 15,000+ steps on city days');
  if (cls == 'Luxury') add('Clothing', 'One smart outfit and shoes', 'For fine dining or hotel restaurants with a dress code');
  if (w != null) {
    final range = w.range;
    switch (w.band) {
      case 'cold':
        add('Clothing', 'Warm winter coat (down or padded)', 'Expected $range');
        add('Clothing', 'Thermal base layers (top and bottom)$per', 'Thin, warm and easy to layer');
        add('Clothing', '2 jumpers / fleeces$per');
        add('Clothing', 'Gloves, beanie and scarf$per');
        add('Clothing', 'Warm socks');
        add('Toiletries', 'Lip balm and rich moisturiser', 'Cold air dries skin');
      case 'cool':
        add('Clothing', 'Light jacket or warm hoodie$per', 'Expected $range, chilly mornings and evenings');
        add('Clothing', 'Long trousers and a jumper', 'Layers you can add and remove');
      case 'warm':
        add('Clothing', 'Light layer for evenings and air-conditioning', 'Expected $range');
      default:
        add('Clothing', 'Breathable cotton or linen clothes', 'Expected $range');
        add('Clothing', 'Sun hat or cap and sunglasses$per');
        add('Health', 'Sunscreen SPF 50', 'Hot and sunny');
        add('Health', 'Refillable water bottle and electrolyte sachets', 'Stay hydrated in the heat');
        add('Clothing', 'Sandals or breathable shoes');
    }
    if (w.lo != null && w.lo! <= 3) add('Clothing', 'Hand warmers', 'Nights near or below freezing');
    if (w.snow) {
      add('Clothing', 'Waterproof boots with good grip', 'Snow and icy pavements');
      add('Clothing', 'Waterproof gloves', 'For snow');
    }
    if (w.rain == 'high' || w.rain == 'medium') {
      add('Clothing', 'Compact umbrella or rain jacket', w.rain == 'high' ? 'Rainy season: showers are likely' : 'Some rain is likely');
      if (w.rain == 'high') add('Electronics', 'Waterproof phone pouch', 'Keeps your phone dry in heavy rain');
    }
  }

  /* Toiletries & health */
  add('Toiletries', 'Toothbrush, toothpaste and travel-size toiletries', 'Liquids in hand luggage: 100 ml bottles in a clear bag');
  add('Toiletries', 'Deodorant, razor, hairbrush');
  add('Health', 'Personal medicines + copy of prescriptions', 'Pack enough for the trip plus 2 days, in your hand luggage');
  add('Health', 'Small first-aid kit (plasters, pain relief, antiseptic)');
  add('Health', 'Hand sanitiser and face masks', 'Useful on flights and busy transport');
  final places = _maps(p['places']);
  final firstLat = places.isEmpty ? null : _num(places.first['lat']);
  if (w != null && (w.band == 'hot' || w.rain.isNotEmpty) && ((firstLat == null || firstLat == 0) ? 90 : firstLat.abs()) < 30) {
    add('Health', 'Insect repellent', 'Mosquitoes in warm, humid places');
  }
  if (has(r'boat|ferry|cruise|island hop|winding|mountain road')) add('Health', 'Motion-sickness tablets or bands', 'For boats and winding roads');

  /* Flight & comfort by class and flight time */
  if (cls == 'Budget') {
    add('Flight & comfort', 'Check your baggage allowance and weigh your bags', 'Low-cost airlines charge for extra kilos and cabin bags');
    add('Flight & comfort', 'Snacks and an empty water bottle', 'Food and drinks are often extra on board');
  }
  if (cls != 'Luxury' && longest >= 5) {
    add('Flight & comfort', 'Neck pillow, eye mask and earplugs', 'Your longest flight is about ${longest.round()} hours');
    add('Flight & comfort', 'Compression socks', 'Help circulation on long flights');
  }
  if (cls == 'Luxury') add('Flight & comfort', 'Lounge access / airline app with your booking', 'Business class amenity kits cover most comfort items');
  add('Flight & comfort', 'Change of clothes in your hand luggage', 'In case checked bags are delayed');
  if (longest >= 8) add('Flight & comfort', 'Noise-cancelling headphones', 'Long-haul flight');
  add('Flight & comfort', 'Pen for arrival forms', 'Some countries still use paper forms');

  /* Activities in the itinerary */
  if (has(r'beach|snorkel|swim|island|lagoon|pool|diving')) {
    add('Activities', 'Swimwear and a quick-dry towel', 'Beach / swimming in your plan');
    add('Activities', 'Reef-safe sunscreen and a beach bag');
  }
  if (has(r'hike|hiking|trek|trail|mountain|volcano|national park')) {
    add('Activities', 'Hiking shoes and a daypack', 'Walks and trails in your plan');
    add('Activities', 'Light rain shell and a refillable bottle');
  }
  if (has(r'ski|snowboard|snow park')) add('Activities', 'Ski wear, goggles and thermal socks', 'Snow activities in your plan');
  if (has(r'onsen|hot spring|spa')) add('Activities', 'Check onsen rules (many ask to cover tattoos)', 'Hot springs in your plan');
  if (has(r'temple|shrine|mosque|church|cathedral|pagoda')) add('Local customs', 'Outfit that covers shoulders and knees', 'For temples, shrines and churches in your plan');
  if (has(r'disney|universal|theme park|amusement')) {
    add('Activities', 'Theme-park app and tickets downloaded', 'Plan rides and queues');
    add('Activities', 'Portable fan or poncho (season)', 'Long queues outdoors');
  }
  if (has(r'safari|game drive|wildlife')) add('Activities', 'Binoculars and neutral-coloured clothes', 'Wildlife in your plan');
  if (has(r'night market|street food|market')) add('Money', 'Small notes and coins', 'Markets rarely take cards');

  /* Country specials + AI-researched items for this trip */
  for (final k in countries) {
    for (final s in kSpecial[k] ?? const <List<String>>[]) {
      add(s[0], s[1], '${s[2]} (${titleCase(k)})');
    }
  }
  for (final x in _maps(p['packing'])) {
    final c = (x['category'] ?? '').toString();
    final cat = _i(r'cloth|wear|dress').hasMatch(c)
        ? 'Clothing'
        : _i(r'doc|entry|visa').hasMatch(c)
        ? 'Documents'
        : _i(r'health|med').hasMatch(c)
        ? 'Health'
        : _i(r'elect|power|phone').hasMatch(c)
        ? 'Electronics'
        : _i(r'money|cash').hasMatch(c)
        ? 'Money'
        : _i(r'kid|child|baby|infant').hasMatch(c)
        ? (count['infant']! > 0 ? 'Infant' : 'Children')
        : 'Local customs';
    add(cat, (x['item'] ?? '').toString(), (x['why'] ?? '').toString(), true);
  }

  /* Each young traveller */
  final transfers = has(r'taxi|\bcar\b|\bcars\b|drive|transfer');
  if (count['infant']! > 0) {
    final n = count['infant']!;
    add('Infant', 'Nappies: about ${8 * math.min(days, 4) * n} for the first days (buy more there)', 'Roughly 8 a day per baby');
    add('Infant', 'Baby wipes, nappy cream and changing mat');
    add('Infant', 'Formula / baby food and snacks for the journey', 'Baby food and milk are allowed in hand luggage in reasonable amounts');
    add('Infant', 'Bottles, steriliser bags and a small bottle brush');
    add('Infant', 'Baby carrier or sling', 'Easier than a stroller on stairs and in crowds');
    add('Infant', days > 3 || _maps(p['itinerary']).length > 3 ? 'Light travel stroller (gate-check it)' : 'Compact stroller', 'Most airlines let you check it at the aircraft door');
    add('Infant', 'Request a bassinet seat and infant meal from the airline', 'Ask when booking or at least 48 hours before');
    add('Infant', 'Feed or give a dummy at take-off and landing', 'Helps with ear pressure');
    add('Infant', 'Baby paracetamol, thermometer and saline drops', 'Check doses with your doctor');
    add('Infant', 'Spare outfits in hand luggage (2–3)');
    if (transfers) add('Infant', 'Infant car seat (or book transfers with one)', 'Taxis abroad rarely have them');
    add('Infant', 'Outfits: about 2 a day (${math.min(days, 4) * 2 * n} for the first days)', 'Babies go through clothes fast');
    if (w != null && w.band == 'cold') {
      add('Infant', 'Snowsuit or warm all-in-one, hat and mittens', 'Babies lose heat fast');
    } else if (w != null && w.band == 'cool') {
      add('Infant', 'Warm layers, a hat and a stroller blanket', 'Mornings and evenings are chilly');
    }
    if (w != null && w.band == 'hot') add('Infant', 'Baby sun hat, sunscreen for babies and a stroller sunshade');
  }
  if (count['toddler']! > 0) {
    add('Toddler', '${packDays + 2} outfits per toddler (spares for spills)');
    add('Toddler', 'Favourite toy or comforter', 'Helps with sleep in new places');
    add('Toddler', 'Snacks and a spill-proof cup');
    add('Toddler', 'Stroller for long sightseeing days');
    add('Toddler', 'Nappies / pull-ups and wipes');
    add('Toddler', 'Small activity bag (stickers, books) for the flight');
    if (transfers) add('Toddler', 'Car seat (or book transfers with one)');
  }
  if (count['child']! > 0) {
    add('Children', '$packDays outfits per child + 1 spare', laundry ? 'Plan one laundry stop' : '');
    if (w != null && (w.band == 'cold' || w.band == 'cool')) add('Children', 'Warm jacket, hat and gloves for each child', 'Expected ${w.range}');
    add('Children', 'Tablet or books + kids’ headphones', 'For the flight and waits');
    add('Children', 'Child-friendly snacks and a water bottle');
    add('Children', 'Kids’ sunscreen and a hat');
    add('Children', 'A note with your phone number in their pocket', 'In case you get separated');
    if (transfers) add('Children', 'Booster seat if you rent a car');
  }
  if (count['teen']! > 0) {
    add('Teens', '$packDays outfits per teen + 1 spare');
    add('Teens', 'Their own charger and power bank');
    add('Teens', 'Student ID (discounts at museums and transport)');
    add('Teens', 'Downloaded music, games and offline entertainment');
  }

  /* Before you leave */
  add('Before you leave', 'Check in online and save boarding passes');
  add('Before you leave', 'Arrange airport transfer or parking');
  add('Before you leave', 'Share your plan with family or a friend');
  add('Before you leave', 'Turn on roaming or install your eSIM');
  add('Before you leave', 'Lock up, empty the bins, unplug appliances');
  if (laundry) add('Before you leave', 'Book a hotel with a washing machine (or find a laundry)', 'Pack for 7 days and wash once');

  final facts = <String>[];
  if (w != null) facts.add('${w.range}${w.snow ? ' · snow' : w.rain == 'high' ? ' · rainy' : ''}${w.src == 'typical' ? ' (typical)' : ''}');
  final uniqueTypes = <String>[];
  for (final x in adapterTypes) {
    if (!uniqueTypes.contains(x)) uniqueTypes.add(x);
  }
  if (uniqueTypes.isNotEmpty) facts.add('Type ${uniqueTypes.join(' / ')}');
  for (final k in countries) {
    final pw = kPower[k];
    if (pw != null && homePower != null && (homePower.$2 - pw.$2).abs() >= 60) facts.add('${pw.$2} V in ${titleCase(k)}');
  }
  if (count['infant']! > 0) facts.add('${count['infant']} infant${count['infant']! > 1 ? 's' : ''}');
  if (longest >= 5) facts.add('~${longest.round()} h flight');
  final who = '$adults adult${adults > 1 ? 's' : ''}${nKids > 0 ? ', $nKids child${nKids > 1 ? 'ren' : ''}' : ''}';
  final order = groups.keys.toList()..sort((a, b) => kChecklistOrder.indexOf(a).compareTo(kChecklistOrder.indexOf(b)));
  return Checklist(
    groups: [for (final k in order) groups[k]!],
    facts: facts,
    who: who,
    weather: w,
    cls: cls,
    days: days,
    home: home,
    stores: storesFor(home, amazonTags: amazonTags),
  );
}

/// The built groups plus the traveller's own items (keys `my:<id>`), as on the website.
/// The checklist's groups without the items the traveller removed, plus their own items
/// (as `groupsNow()` in the website's travel-checklist.js).
List<ChecklistGroup> groupsWithCustom(Checklist c, ChecklistState st) {
  final gone = st.removed.toSet();
  final gs = [
    for (final g in c.groups)
      if (g.items.any((it) => !gone.contains(it.key))) ChecklistGroup(g.name, [for (final it in g.items) if (!gone.contains(it.key)) it]),
  ];
  for (final x in st.custom) {
    var g = gs.where((g) => g.name == x.cat).firstOrNull;
    if (g == null) {
      g = ChecklistGroup(x.cat);
      gs.add(g);
    }
    g.items.add(ChecklistItem(key: 'my:${x.id}', text: x.item, customId: x.id, shop: shopFor(x.cat, x.item, true)));
  }
  return gs;
}

/// How many of this checklist's built-in items the traveller removed.
int removedCount(Checklist c, ChecklistState st) {
  final gone = st.removed.toSet();
  return c.groups.fold(0, (n, g) => n + g.items.where((it) => gone.contains(it.key)).length);
}
