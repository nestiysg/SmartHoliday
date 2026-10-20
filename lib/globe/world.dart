import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../trips/models.dart';

/// The countries of the travel globe (`assets/data/world.json`, made by tools/make_world.py from
/// the website's Natural Earth map). Each ring's points are kept as unit vectors, ready to turn.
class World {
  World(this.countries);
  final List<WorldCountry> countries;

  static World? _cached;

  static Future<World> load() async => _cached ??= parse(await rootBundle.loadString('assets/data/world.json'));

  static World parse(String json) {
    final data = jsonDecode(json) as Map;
    return World([
      for (final c in data['countries'] as List)
        WorldCountry((c as Map)['n'] as String, [for (final r in c['r'] as List) _ring((r as List).cast<num>())]),
    ]);
  }

  static Float32List _ring(List<num> lonLat) {
    final out = Float32List(lonLat.length ~/ 2 * 3);
    for (var i = 0, j = 0; i + 1 < lonLat.length; i += 2, j += 3) {
      final lo = lonLat[i] * math.pi / 180, la = lonLat[i + 1] * math.pi / 180;
      out[j] = math.cos(la) * math.cos(lo);
      out[j + 1] = math.cos(la) * math.sin(lo);
      out[j + 2] = math.sin(la);
    }
    return out;
  }

  /// The globe's name for a trip's country ("USA" → "United States of America"), as the website.
  String countryName(String n) {
    final k = n.trim().toLowerCase();
    if (k.isEmpty) return '';
    if (_alias[k] != null) return _alias[k]!;
    for (final c in countries) {
      if (c.name.toLowerCase() == k) return c.name;
    }
    return n;
  }
}

class WorldCountry {
  WorldCountry(this.name, this.rings);
  final String name;

  /// Each ring: x, y, z of every point on the unit sphere.
  final List<Float32List> rings;
}

// The same names as the website's assets/js/travel-map.js.
const _alias = {
  'united states': 'United States of America', 'usa': 'United States of America', 'us': 'United States of America',
  'uk': 'United Kingdom', 'great britain': 'United Kingdom', 'england': 'United Kingdom', 'scotland': 'United Kingdom', 'wales': 'United Kingdom',
  'czech republic': 'Czechia', 'bosnia and herzegovina': 'Bosnia and Herz.', 'dominican republic': 'Dominican Rep.',
  'democratic republic of the congo': 'Dem. Rep. Congo', 'dr congo': 'Dem. Rep. Congo', 'republic of the congo': 'Congo',
  'central african republic': 'Central African Rep.', 'north macedonia': 'Macedonia', 'eswatini': 'eSwatini',
  'ivory coast': "Côte d'Ivoire", "cote d'ivoire": "Côte d'Ivoire", 'equatorial guinea': 'Eq. Guinea', 'south sudan': 'S. Sudan',
  'solomon islands': 'Solomon Is.', 'western sahara': 'W. Sahara', 'korea': 'South Korea', 'republic of korea': 'South Korea',
  'turkiye': 'Turkey', 'türkiye': 'Turkey', 'burma': 'Myanmar', 'east timor': 'Timor-Leste', 'holland': 'Netherlands',
};

const _cityIcon = {
  'paris': '🗼', 'london': '🎡', 'new york': '🗽', 'rome': '🏛️', 'athens': '🏛️', 'venice': '🛶', 'amsterdam': '🌷', 'barcelona': '⛪',
  'dubai': '🏙️', 'kuala lumpur': '🏙️', 'agra': '🕌', 'cairo': '🐪', 'giza': '🐪', 'sydney': '🦘', 'bali': '🏝️', 'ubud': '🌾', 'kyoto': '⛩️',
  'tokyo': '🗻', 'osaka': '🏯', 'seoul': '🏯', 'beijing': '🐉', 'hong kong': '🌃', 'singapore': '🦁', 'zurich': '🏔️', 'interlaken': '🏔️',
  'reykjavik': '🌋', 'cappadocia': '🎈', 'istanbul': '🕌', 'rio de janeiro': '⛱️', 'cusco': '🦙', 'machu picchu': '🦙', 'las vegas': '🎰',
  'san francisco': '🌉', 'los angeles': '🎬', 'orlando': '🎢', 'hawaii': '🌺', 'honolulu': '🌺', 'maldives': '🏝️', 'male': '🏝️', 'kandy': '🐘', 'ella': '🚂',
};
const _countryIcon = {
  'France': '🗼', 'Japan': '⛩️', 'United States of America': '🗽', 'United Kingdom': '🎡', 'Italy': '🍕', 'Greece': '🏛️',
  'Egypt': '🐪', 'India': '🕌', 'China': '🐉', 'Australia': '🦘', 'New Zealand': '🥝', 'Indonesia': '🏝️', 'Thailand': '🛕', 'Maldives': '🏝️',
  'Sri Lanka': '🐘', 'Switzerland': '🏔️', 'Netherlands': '🌷', 'Spain': '💃', 'Portugal': '🐓', 'Germany': '🏰', 'Austria': '🎻', 'Brazil': '⚽',
  'Mexico': '🌵', 'Canada': '🍁', 'Singapore': '🦁', 'Malaysia': '🌴', 'South Korea': '🏯', 'Vietnam': '🛶', 'Turkey': '🎈',
  'United Arab Emirates': '🏙️', 'Saudi Arabia': '🐪', 'Peru': '🦙', 'Kenya': '🦒', 'Tanzania': '🦓', 'South Africa': '🦁', 'Morocco': '🐪',
  'Iceland': '🌋', 'Norway': '🌌', 'Finland': '🦌', 'Sweden': '🫎', 'Philippines': '🏝️', 'Cambodia': '🛕', 'Nepal': '🏔️', 'Argentina': '🥩',
  'Ireland': '☘️', 'Taiwan': '🧋', 'Russia': '🪆', 'Czechia': '🏰', 'Hungary': '🏰', 'Croatia': '⛵', 'Fiji': '🌺', 'Mauritius': '🏝️',
  'Bhutan': '🏔️', 'Jordan': '🐪', 'Qatar': '🏙️', 'Chile': '🗿', 'Cuba': '🚗', 'Jamaica': '🌴', 'Belgium': '🍫', 'Denmark': '🧜‍♀️', 'Poland': '🥟',
};

class GlobePlace {
  GlobePlace(this.name, this.country, this.lat, this.lng);
  final String name, country;
  final double lat, lng;
  bool visited = false;
  int trips = 0;
  bool badge = false;
  String icon = '📍';
}

class GlobeRoute {
  const GlobeRoute(this.fromLat, this.fromLng, this.toLat, this.toLng, this.visited);
  final double fromLat, fromLng, toLat, toLng;
  final bool visited;
}

class GlobeCountry {
  const GlobeCountry(this.name, this.visited, this.icon);
  final String name;
  final bool visited;
  final String icon;
}

/// The trips as the globe shows them: places, countries (visited or planned), homes and flight
/// routes (a port of `analyse()` in the website's travel-map.js).
class GlobeData {
  GlobeData._(this.places, this.countries, this.countryList, this.homes, this.routes, this.mapped, this.visited, this.distance);

  final List<GlobePlace> places;

  /// Country → visited (true) or planned (false).
  final Map<String, bool> countries;
  final List<GlobeCountry> countryList;
  final List<GlobePlace> homes;
  final List<GlobeRoute> routes;
  final int mapped, visited, distance;

  factory GlobeData.from(World world, List<TripSummary> trips) {
    final places = <String, GlobePlace>{}, countries = <String, bool>{}, homes = <String, GlobePlace>{};
    final routes = <GlobeRoute>[];
    var distance = 0.0, mapped = 0, visited = 0;
    for (final t in trips) {
      final ps = [
        for (final p in t.places)
          if (asNum(p['lat']) != null && asNum(p['lng']) != null) GlobePlace(asText(p['name']), asText(p['country']), asNum(p['lat'])!.toDouble(), asNum(p['lng'])!.toDouble()),
      ];
      if (ps.isEmpty) continue;
      mapped++;
      if (t.visited) visited++;
      for (final p in ps) {
        final key = '${p.name.toLowerCase()}|${p.lat.round()}|${p.lng.round()}';
        final pl = places.putIfAbsent(key, () => p);
        pl.trips++;
        if (t.visited) pl.visited = true;
        final c = world.countryName(p.country);
        if (c.isNotEmpty) countries[c] = (countries[c] ?? false) || t.visited;
      }
      final f = t.fromPlace;
      final hl = asNum(f['lat']), hg = asNum(f['lng']);
      if (hl != null && hg != null) {
        final home = GlobePlace(asText(f['name']), '', hl.toDouble(), hg.toDouble());
        homes[home.name.toLowerCase()] = home;
        routes.add(GlobeRoute(home.lat, home.lng, ps.first.lat, ps.first.lng, t.visited));
        distance += 2 * km(home.lat, home.lng, ps.first.lat, ps.first.lng);
      }
      for (var i = 1; i < ps.length; i++) {
        distance += km(ps[i - 1].lat, ps[i - 1].lng, ps[i].lat, ps[i].lng);
      }
    }
    // One landmark badge per country (its first city), a small dot for every other city.
    final list = places.values.toList()
      ..sort((x, y) {
        final v = (y.visited ? 1 : 0) - (x.visited ? 1 : 0);
        return v != 0 ? v : y.trips - x.trips;
      });
    final seen = <String>{};
    for (final p in list) {
      final c = world.countryName(p.country);
      p.badge = seen.add(c.isEmpty ? p.name : c);
      p.icon = _cityIcon[p.name.toLowerCase()] ?? _countryIcon[c] ?? '📍';
    }
    final countryList = [
      for (final e in countries.entries) GlobeCountry(e.key, e.value, list.where((p) => world.countryName(p.country) == e.key).firstOrNull?.icon ?? '📍'),
    ]..sort((a, b) => (b.visited ? 1 : 0) - (a.visited ? 1 : 0));
    return GlobeData._(list, countries, countryList, homes.values.toList(), routes, mapped, visited, distance.round());
  }

  int get countryCount => countryList.length;

  /// Where the globe first looks: the visited places, else all places, else home
  /// (longitude, latitude), as the website's `centre()`.
  (double, double) get centre {
    var pts = places.where((p) => p.visited).toList();
    if (pts.isEmpty) pts = places;
    if (pts.isEmpty) pts = homes;
    if (pts.isEmpty) return (100, 15);
    var x = 0.0, y = 0.0, z = 0.0;
    for (final p in pts) {
      final la = p.lat * math.pi / 180, lo = p.lng * math.pi / 180;
      x += math.cos(la) * math.cos(lo);
      y += math.cos(la) * math.sin(lo);
      z += math.sin(la);
    }
    final lng = math.atan2(y, x) * 180 / math.pi, lat = math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi;
    return (lng, lat.clamp(-35.0, 35.0) * 0.8);
  }
}

double km(double lat1, double lng1, double lat2, double lng2) {
  const r = math.pi / 180;
  final dLat = (lat2 - lat1) * r, dLng = (lng2 - lng1) * r;
  final x = math.pow(math.sin(dLat / 2), 2) + math.cos(lat1 * r) * math.cos(lat2 * r) * math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371 * math.asin(math.sqrt(x));
}
