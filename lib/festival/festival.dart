import 'dart:convert';
import 'dart:ui';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';

/// A festival look: Nestiy dressed for the festival, and its greeting.
class FestivalLook {
  const FestivalLook(this.key, this.greeting, this.match, this.before);
  final String key;
  final String greeting;

  /// Holiday names (in any country's wording) that bring this look.
  final RegExp match;

  /// Days before the festival that the look shows.
  final int before;

  String get asset => 'assets/nestiy/festival/$key.webp';
}

// The same looks, names and windows as the website's assets/js/nestiy-seasons.js.
final festivalLooks = {
  for (final l in [
    FestivalLook('christmas', 'Merry Christmas! 🎄', RegExp(r'christmas', caseSensitive: false), 24),
    FestivalLook('chinese-new-year', 'Happy Lunar New Year! 🧧', RegExp(r'chinese new year|lunar new year|spring festival|t[eế]t|seollal', caseSensitive: false), 10),
    FestivalLook('hari-raya', 'Selamat Hari Raya! 🌙', RegExp(r'hari raya|eid al-fitr|eid ul-fitr|idul fitri|lebaran|eid al-adha|idul adha', caseSensitive: false), 7),
    FestivalLook('deepavali', 'Happy Deepavali! 🪔', RegExp(r'deepavali|diwali', caseSensitive: false), 7),
    FestivalLook('vesak', 'Happy Vesak Day! 🪷', RegExp(r'vesak|wesak|buddha', caseSensitive: false), 5),
    FestivalLook('mid-autumn', 'Happy Mid-Autumn Festival! 🥮', RegExp(r'mid-autumn|mid autumn|moon festival|chuseok', caseSensitive: false), 7),
    FestivalLook('good-friday', 'Wishing you a peaceful Good Friday 🤍', RegExp(r'good friday', caseSensitive: false), 1),
    FestivalLook('easter', 'Happy Easter! 🐣', RegExp(r'easter', caseSensitive: false), 1),
    FestivalLook('holi', 'Happy Holi! 🎨', RegExp(r'\bholi\b', caseSensitive: false), 3),
    FestivalLook('thanksgiving', 'Happy Thanksgiving! 🥧', RegExp(r'thanksgiving', caseSensitive: false), 5),
    FestivalLook('fireworks', 'Happy New Year! 🎆', RegExp(r"new year'?s day|^new year$", caseSensitive: false), 1),
    FestivalLook('flag', 'Happy National Day! 🎉', RegExp(r'national day|independence day', caseSensitive: false), 8),
  ])
    l.key: l,
};

// Festivals that are not public holidays in most places: known dates, shown where a related
// holiday is on the calendar (e.g. Mid-Autumn where Lunar New Year is a holiday).
const _extra = {
  'mid-autumn': ('chinese-new-year', ['2026-09-25', '2027-09-15', '2028-10-03', '2029-09-22', '2030-09-12']),
  'holi': ('deepavali', ['2026-03-04', '2027-03-22', '2028-03-11', '2029-03-01', '2030-03-20']),
};

String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _addDays(String date, int n) {
  final d = DateTime.parse(date);
  return ymd(DateTime(d.year, d.month, d.day + n));
}

/// Easter Sunday of [y] (Anonymous Gregorian computus).
String easterSunday(int y) {
  final a = y % 19, b = y ~/ 100, c = y % 100, d = b ~/ 4, e = b % 4, f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30, i = c ~/ 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31, day = ((h + l - 7 * m + 114) % 31) + 1;
  return '$y-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

/// The look for [today] ("2026-11-05") from a country's public holidays
/// (`calendar.php?action=holidays`: `[{date, name, local}]`), or null.
String? pickFestival(List<Map<String, dynamic>> holidays, String today) {
  final events = <(String, String)>[];
  final has = <String>{};
  for (final h in holidays) {
    for (final l in festivalLooks.values) {
      if (!l.match.hasMatch('${h['name'] ?? ''}') && !l.match.hasMatch('${h['local'] ?? ''}')) continue;
      events.add((l.key, '${h['date']}'));
      has.add(l.key);
      break;
    }
  }
  final y = int.parse(today.substring(0, 4));
  if (has.contains('good-friday') || has.contains('easter')) events.add(('easter', easterSunday(y)));
  _extra.forEach((look, e) {
    if (has.contains(e.$1)) events.addAll([for (final d in e.$2) (look, d)]);
  });
  (String, String)? best;
  for (final (look, date) in events) {
    if (DateTime.tryParse(date) == null) continue;
    final from = _addDays(date, -festivalLooks[look]!.before), to = _addDays(date, look == 'christmas' ? 1 : 0);
    if (today.compareTo(from) >= 0 && today.compareTo(to) <= 0 && (best == null || date.compareTo(best.$2) < 0)) best = (look, date);
  }
  return best?.$1;
}

/// Around a festival of the person's country, Nestiy on Explore dresses for it and says hello,
/// as on the website's home page. The country is the account's, else the phone's region, else
/// Singapore. Preview a look with `--dart-define=NESTIY_LOOK=deepavali`.
class FestivalService extends GetxService {
  FestivalService(this.api, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final ApiClient api;
  final DateTime Function() _clock;

  /// Today's look, or null.
  final look = Rxn<FestivalLook>();

  static const _forced = String.fromEnvironment('NESTIY_LOOK');

  Future<void> load(String? accountCountry) async {
    if (_forced.isNotEmpty) {
      look.value = festivalLooks[_forced];
      return;
    }
    var country = (accountCountry?.isNotEmpty == true ? accountCountry! : PlatformDispatcher.instance.locale.countryCode ?? 'SG').toUpperCase();
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(country)) country = 'SG';
    final today = ymd(_clock());
    final y = _clock().year;
    // late December looks ahead to New Year's Day
    final list = [...await _holidays(country, y), if (today.substring(5).compareTo('12-20') >= 0) ...await _holidays(country, y + 1)];
    look.value = festivalLooks[pickFestival(list, today)];
  }

  /// A country's public holidays, kept on the phone for a week.
  Future<List<Map<String, dynamic>>> _holidays(String country, int year) async {
    final key = 'nestiy-hol-$country-$year';
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final cached = jsonDecode(prefs.getString(key) ?? 'null');
      if (cached is Map && (cached['at'] as num? ?? 0) > _clock().millisecondsSinceEpoch - 7 * 86400000) {
        return [for (final h in cached['list'] as List) (h as Map).cast<String, dynamic>()];
      }
    } catch (_) {
      // an unreadable cache is fetched again
    }
    try {
      final r = await api.get('calendar', 'holidays', query: {'country': country, 'year': '$year'});
      final list = [for (final h in (r['holidays'] as List? ?? const [])) if (h is Map) h.cast<String, dynamic>()];
      await prefs?.setString(key, jsonEncode({'at': _clock().millisecondsSinceEpoch, 'list': list}));
      return list;
    } catch (_) {
      return const [];
    }
  }
}
