import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../trips/models.dart';
import 'holiday_api.dart';

/// Today's exchange rates for a trip (website 89): fetched when online, kept on the phone so the
/// last rates still show without internet. Never throws: no rates simply shows nothing.
class FxService {
  FxService(this.holiday);
  final HolidayApi holiday;

  static String _key(int tripId) => 'nestiy-fx:$tripId';

  /// The rates kept on the phone (instant), or null.
  Future<TripFx?> kept(int tripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final m = (jsonDecode(prefs.getString(_key(tripId)) ?? 'null') as Map?)?.cast<String, dynamic>();
      return m == null ? null : TripFx(m);
    } catch (_) {
      return null;
    }
  }

  /// Today's rates from the website, or the kept ones when that fails.
  Future<TripFx?> today(int tripId) async {
    try {
      final fx = await holiday.fx(tripId);
      if (fx.rates.isEmpty) return fx;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(tripId), jsonEncode(fx.json));
      return fx;
    } catch (_) {
      return kept(tripId);
    }
  }
}
