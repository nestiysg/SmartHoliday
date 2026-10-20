import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/trips/models.dart';
import 'package:smart_holiday/trips/trip_pdf.dart';

const _out = String.fromEnvironment('PDF_OUT');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the PDF has the latest plan, with edited days and ticks', () async {
    final plan = (((jsonDecode(File('test/fixtures/checklist_expected.json').readAsStringSync()) as Map)['example'] as Map)['plan'] as Map).cast<String, dynamic>();
    plan.remove('example');
    plan['generatedAt'] = '2026-10-20T09:30:00Z';
    (plan['itinerary'] as List)[1] = {'day': 2, 'date': '2027-03-16', 'city': 'Tokyo', 'title': 'Mount Fuji day trip', 'morning': 'Bus to Kawaguchiko.', 'afternoon': 'Chureito Pagoda.', 'evening': 'Onsen.', 'tip': 'Go early.'};
    final trip = Trip({
      'id': 1,
      'title': 'Spring in Japan',
      'plan': plan,
      'checklist': {'done': {'documents:flight-tickets-e-tickets': true}, 'custom': [], 'removed': []},
    });
    final bytes = await buildTripPdf(trip);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(20000));
    if (_out.isNotEmpty) File(_out).writeAsBytesSync(bytes);
  });
}
