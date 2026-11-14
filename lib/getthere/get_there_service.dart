import 'dart:convert';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import 'route_options.dart';

/// A place on the map, with its city and country when known.
class Spot {
  const Spot(this.lat, this.lng, {this.city = '', this.country = ''});
  final double lat, lng;
  final String city, country;
}

/// Why the phone's location isn't available.
enum Whereabouts { ok, off, denied, deniedForever, unknown }

/// What "Get there" needs from the phone: where it is, and where a place is. The location stays
/// on the phone: it is used only to work out distances.
abstract class GetThereDevice {
  /// Where the phone is now (asks for permission the first time).
  Future<(Spot?, Whereabouts)> here();

  /// Finds a place by name ("Senso-ji, Tokyo, Japan").
  Future<Spot?> find(String query);

  /// The city and country at a point.
  Future<Spot> describe(double lat, double lng);

  /// Opens the phone's settings for this app (location turned off for it).
  Future<void> openSettings();
}

class PhoneGetThere implements GetThereDevice {
  final _geo = Geocoding();

  @override
  Future<(Spot?, Whereabouts)> here() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return (null, Whereabouts.off);
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.deniedForever) return (null, Whereabouts.deniedForever);
      if (p == LocationPermission.denied || p == LocationPermission.unableToDetermine) return (null, Whereabouts.denied);
      final last = await Geolocator.getLastKnownPosition();
      final fresh = last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 2);
      final pos = fresh
          ? last
          : await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
      return (Spot(pos.latitude, pos.longitude), Whereabouts.ok);
    } catch (_) {
      return (null, Whereabouts.unknown);
    }
  }

  @override
  Future<Spot?> find(String query) async {
    try {
      final found = await _geo.locationFromAddress(query);
      if (found.isEmpty) return null;
      final at = await describe(found.first.latitude, found.first.longitude);
      return at;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Spot> describe(double lat, double lng) async {
    try {
      final p = (await _geo.placemarkFromCoordinates(lat, lng)).firstOrNull;
      return Spot(lat, lng, city: p?.locality ?? p?.subAdministrativeArea ?? p?.administrativeArea ?? '', country: p?.country ?? '');
    } catch (_) {
      return Spot(lat, lng);
    }
  }

  @override
  Future<void> openSettings() => Geolocator.openAppSettings();
}

/// The usual fares in a city, from the website (website 85), kept on the phone for 30 days so
/// they also work offline while travelling.
class FaresService {
  FaresService(this.api);
  final ApiClient api;

  static const _keep = Duration(days: 30);

  static String _key(String city, String country) => 'nestiy-fares:${city.trim().toLowerCase()}|${country.trim().toLowerCase()}';

  /// The fares, or null when they can't be found (offline and never looked up, or an older
  /// website). Never throws: "Get there" works without them, just without costs.
  Future<Fares?> fares(String city, String country) async {
    if (city.trim().isEmpty && country.trim().isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final key = _key(city, country);
    Map<String, dynamic>? kept;
    try {
      kept = (jsonDecode(prefs.getString(key) ?? 'null') as Map?)?.cast<String, dynamic>();
    } catch (_) {}
    final savedAt = DateTime.fromMillisecondsSinceEpoch((kept?['savedAt'] as num?)?.toInt() ?? 0);
    if (kept != null && DateTime.now().difference(savedAt) < _keep) return Fares((kept['fares'] as Map).cast<String, dynamic>());
    try {
      final res = await api.post('holiday', 'fares', {'city': city, 'country': country}, const Duration(seconds: 75));
      final f = (res['fares'] as Map).cast<String, dynamic>();
      await prefs.setString(key, jsonEncode({'savedAt': DateTime.now().millisecondsSinceEpoch, 'fares': f}));
      return Fares(f);
    } catch (_) {
      return kept != null ? Fares((kept['fares'] as Map).cast<String, dynamic>()) : null;
    }
  }
}
