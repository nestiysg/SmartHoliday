import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/festival/festival.dart';

// Sample public holidays as calendar.php?action=holidays sends them (Nager.Date names).
const _sg2026 = [
  {'date': '2026-01-01', 'name': "New Year's Day"},
  {'date': '2026-02-17', 'name': 'Chinese New Year'},
  {'date': '2026-03-21', 'name': 'Hari Raya Puasa'},
  {'date': '2026-04-03', 'name': 'Good Friday'},
  {'date': '2026-05-31', 'name': 'Vesak Day'},
  {'date': '2026-08-09', 'name': 'National Day'},
  {'date': '2026-11-08', 'name': 'Deepavali'},
  {'date': '2026-12-25', 'name': 'Christmas Day'},
];

void main() {
  String? on(String day) => pickFestival([for (final h in _sg2026) Map<String, dynamic>.of(h)], day);

  test('each festival shows in its window before the day, as on the website', () {
    expect(on('2026-11-01'), 'deepavali'); // 7 days before
    expect(on('2026-10-31'), isNull);
    expect(on('2026-11-08'), 'deepavali');
    expect(on('2026-11-09'), isNull);
    expect(on('2026-08-01'), 'flag');
    expect(on('2026-12-01'), 'christmas');
    expect(on('2026-12-26'), 'christmas'); // and the day after
    expect(on('2026-02-10'), 'chinese-new-year');
    expect(on('2026-03-16'), 'hari-raya');
  });

  test('Easter follows Good Friday; Mid-Autumn and Holi follow related holidays', () {
    expect(easterSunday(2026), '2026-04-05');
    expect(easterSunday(2027), '2027-03-28');
    expect(on('2026-04-02'), 'good-friday');
    expect(on('2026-04-05'), 'easter');
    expect(on('2026-09-20'), 'mid-autumn'); // where Lunar New Year is a holiday
    expect(pickFestival([{'date': '2026-11-08', 'name': 'Diwali'}], '2026-03-02'), 'holi');
    expect(pickFestival([{'date': '2026-11-26', 'name': 'Thanksgiving Day'}], '2026-09-20'), isNull);
  });

  test('the earliest festival wins when windows overlap; local names count too', () {
    expect(pickFestival([
      {'date': '2026-11-10', 'name': 'Independence Day'},
      {'date': '2026-11-08', 'name': 'Diwali'},
    ], '2026-11-05'), 'deepavali');
    expect(pickFestival([{'date': '2027-01-01', 'name': "New Year's Day"}], '2026-12-31'), 'fireworks');
    expect(pickFestival([{'date': '2026-11-08', 'name': 'Festival of Lights', 'local': 'Deepavali'}], '2026-11-05'), 'deepavali');
    for (final l in festivalLooks.values) {
      expect(l.asset, 'assets/nestiy/festival/${l.key}.webp');
    }
  });
}
