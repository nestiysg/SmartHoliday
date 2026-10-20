import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../checklist/checklist_builder.dart';
import 'models.dart';

// The designed PDF of a trip plan, as the website's "Download PDF" (assets/js/holiday-pdf.js): the
// same sections, colours and terms. It is made from the trip as it is now, so renamed days and
// days rewritten with "Update trip" are in it, and so are the checklist's ticks. Every card is
// kept whole: one that doesn't fit moves to the next page.

const _forest = PdfColor.fromInt(0xFF23285A);
const _primary = PdfColor.fromInt(0xFFC2504A);
const _lime = PdfColor.fromInt(0xFFFFCB8E);
const _mint = PdfColor.fromInt(0xFFECEEFF);
const _mint50 = PdfColor.fromInt(0xFFF7F7FF);
const _ok = PdfColor.fromInt(0xFF1E8A6A);
const _line = PdfColor.fromInt(0xFFDFE3F5);
const _ink = PdfColor.fromInt(0xFF1E2040);
const _muted = PdfColor.fromInt(0xFF5E6489);
const _gold = PdfColor.fromInt(0xFFE0A23E);
const _goldBg = PdfColor.fromInt(0xFFFBF1DD);
const _red = PdfColor.fromInt(0xFFDD5A4C);
const _redBg = PdfColor.fromInt(0xFFFBEAE7);
const _sky = PdfColor.fromInt(0xFF2F6DB0);
const _skyBg = PdfColor.fromInt(0xFFE6F0FA);

final _whole = NumberFormat.decimalPattern();

/// Keeps what the embedded font can draw (as the website's `clean()`): arrows become dashes,
/// emoji and other symbols go.
String _clean(String s) => s.replaceAll('→', '–').replaceAll(RegExp(r'[\u2190-\u2BFF\uFE0F]|[\u{1F000}-\u{1FFFF}]', unicode: true), '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// The trip's plan as a PDF file.
Future<Uint8List> buildTripPdf(Trip trip) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Nunito-700.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Nunito-900.ttf'));
  final p = trip.plan;
  final cur = p.currency;
  String money(num? n) => n == null ? '' : '${cur.isEmpty ? '' : '$cur '}${_whole.format(n.round())}';
  String rng(num? lo, num? hi) => lo == null || hi == null || lo <= 0 || hi <= 0 ? '' : (lo.round() == hi.round() ? money(lo) : '${money(lo)} – ${_whole.format(hi.round())}');
  String date(Object? d, [String f = 'd MMM y']) {
    final t = DateTime.tryParse(asText(d));
    return t == null ? '' : DateFormat(f).format(t);
  }

  final t = p.trip, bud = p.budget;
  final doc = pw.Document(title: p.title.isEmpty ? trip.title : p.title, author: 'Nestiy Smart Holiday', creator: 'Nestiy Smart Holiday');
  final theme = pw.ThemeData.withFont(base: regular, bold: bold).copyWith(defaultTextStyle: pw.TextStyle(font: regular, fontBold: bold, fontSize: 9.5, color: _ink, lineSpacing: 1.5));

  pw.TextStyle st(double size, {bool b = false, PdfColor color = _ink}) => pw.TextStyle(fontSize: size, font: b ? bold : regular, color: color);
  pw.Widget txt(String s, double size, {bool b = false, PdfColor color = _ink, double top = 0}) =>
      _clean(s).isEmpty ? pw.SizedBox() : pw.Padding(padding: pw.EdgeInsets.only(top: top), child: pw.Text(_clean(s), style: st(size, b: b, color: color)));

  final headings = <pw.Widget>{};
  pw.Widget heading(String title, PdfColor color) {
    final w = _heading(title, color, st);
    headings.add(w);
    return w;
  }

  pw.Widget sub(String title) => pw.Padding(padding: const pw.EdgeInsets.only(top: 4, bottom: 5), child: pw.Text(title.toUpperCase(), style: st(9, b: true, color: _primary)));
  pw.Widget card(List<pw.Widget> rows, {PdfColor bg = _mint50, PdfColor border = _line, PdfColor? accent}) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 8),
    decoration: pw.BoxDecoration(color: bg, border: pw.Border.all(color: border, width: 0.6), borderRadius: pw.BorderRadius.circular(7)),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (accent != null) pw.Container(width: 3, height: 30, margin: const pw.EdgeInsets.only(left: 6, top: 10), decoration: pw.BoxDecoration(color: accent, borderRadius: pw.BorderRadius.circular(2))),
        pw.Expanded(child: pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: rows))),
      ],
    ),
  );
  pw.Widget labelled(String label, String text) => text.trim().isEmpty
      ? pw.SizedBox()
      : pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2.5),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(width: 62, child: pw.Text(label, style: st(9.3, b: true, color: _forest))),
              pw.Expanded(child: pw.Text(_clean(text), style: st(9.3))),
            ],
          ),
        );
  pw.Widget pair(List<pw.Widget> a, List<pw.Widget>? b, {PdfColor bg = _mint50}) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(child: card(a, bg: bg, border: bg == _mint50 ? _line : bg)),
      pw.SizedBox(width: 8),
      pw.Expanded(child: b == null ? pw.SizedBox() : card(b, bg: bg, border: bg == _mint50 ? _line : bg)),
    ],
  );
  String seenOn(Map<String, dynamic> x) =>
      p.example ? '' : (asText(x['priceSeenOn']).isNotEmpty ? 'Price seen on ${asText(x['priceSeenOn'])} for your dates' : 'AI estimate (no price page found for your dates)');
  final asOf = p.generatedAt == null ? '' : DateFormat('d MMM y, h:mm a').format(p.generatedAt!);
  final hasRange = (asNum(bud['low']) ?? 0) > 0 && (asNum(bud['high']) ?? 0) > 0;

  final body = <pw.Widget>[];

  /* ---------- cover band ---------- */
  final adults = asNum(t['adults'])?.toInt() ?? 0, kids = asNum(t['children'])?.toInt() ?? 0;
  const age = {'infant': 'infant', 'toddler': 'toddler', 'child': '4–11', 'teen': '12–17'};
  final ages = asStrings(t['childAges']);
  final facts = [
    if (asStrings(t['destinations']).isNotEmpty) asStrings(t['destinations']).join(' · '),
    if (asText(t['startDate']).isNotEmpty) '${date(t['startDate'])}${asText(t['endDate']).isNotEmpty ? ' – ${date(t['endDate'])}' : ''}',
    if (asNum(t['days']) != null) '${t['days']} days',
    '$adults adult${adults == 1 ? '' : 's'}${kids > 0 ? ', $kids child${kids == 1 ? '' : 'ren'}${ages.isNotEmpty ? ' (${ages.map((g) => age[g] ?? g).join(', ')})' : ''}' : ''}',
    if (asText(t['class']).isNotEmpty) asText(t['class']),
    if (asText(t['from']).isNotEmpty) 'from ${t['from']}',
  ];
  body.add(
    pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const pw.BoxDecoration(color: _forest, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(10))),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('NESTIY SMART HOLIDAY  ·  TRIP PLAN', style: st(8.5, b: true, color: _lime)),
          pw.SizedBox(height: 6),
          pw.Text(_clean(trip.title.isNotEmpty ? trip.title : (p.title.isEmpty ? 'Your trip plan' : p.title)), style: st(22, b: true, color: PdfColors.white)),
          pw.SizedBox(height: 8),
          pw.Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final f in facts)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: pw.BoxDecoration(color: _mint, borderRadius: pw.BorderRadius.circular(9)),
                  child: pw.Text(_clean(f), style: st(8.5, b: true, color: _forest)),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  body.add(pw.Container(height: 3, color: _lime));
  body.add(pw.SizedBox(height: 10));

  /* ---------- summary + budget ---------- */
  if (p.summary.isNotEmpty) body.add(txt(p.summary, 10.5));
  if (p.assumptions.isNotEmpty) {
    body.add(txt('We assumed', 9, b: true, color: _muted, top: 6));
    for (final a in p.assumptions) {
      body.add(txt('•  $a', 9, color: _muted, top: 1.5));
    }
  }
  body.add(pw.SizedBox(height: 8));
  final total = asNum(bud['estimatedTotal']), given = asNum(bud['given']);
  if (total != null) {
    final status = asText(bud['status']);
    final (sc, sbg, stext) = switch (status) {
      'over' => (_red, _redBg, 'Over budget by about ${money(((hasRange ? asNum(bud['low']) : total) ?? 0) - (given ?? 0))}${hasRange ? ' or more' : ''}'),
      'tight' => (_gold, _goldBg, 'Might fit your budget, if you book at good prices'),
      'within' => (_ok, const PdfColor.fromInt(0xFFE2F4EC), 'Within your budget${given != null && given > total ? ' — ${money(given - total)} to spare' : ''}'),
      _ => (_sky, _skyBg, 'No budget given — estimate for your travel class'),
    };
    final perPerson = asNum(bud['perPerson']);
    body.add(
      card(
        [
          txt(hasRange ? 'LIKELY TOTAL (ESTIMATED RANGE)' : 'ESTIMATED TOTAL', 8, b: true, color: _muted),
          txt(hasRange ? rng(asNum(bud['low']), asNum(bud['high'])) : money(total), hasRange ? 17 : 20, b: true, color: _forest, top: 2),
          if (hasRange) txt('Typical ${money(total)}', 9, color: _muted, top: 1),
          txt([if (perPerson != null) '${money(perPerson)} per person', if (given != null) 'Your budget: ${money(given)}'].join('   ·   '), 9, color: _muted, top: 2),
          txt(stext, 10, b: true, color: sc, top: 4),
          if (asNum(bud['recommendedBudget']) != null)
            txt(hasRange ? 'To be safe, budget: ${money(asNum(bud['recommendedBudget']))}' : 'Budget needed for this plan: ${money(asNum(bud['recommendedBudget']))}', 9.5, b: true, top: 3),
          if (asText(bud['note']).isNotEmpty) txt(asText(bud['note']), 9, color: _muted, top: 3),
          if (asOf.isNotEmpty) txt('Prices are estimates made $asOf, not live prices. Check the live price before you book.', 8.5, b: true, color: _muted, top: 4),
        ],
        bg: sbg,
        border: sbg,
        accent: sc,
      ),
    );
  }

  /* ---------- options when over budget ---------- */
  if (p.options.isNotEmpty) {
    body.add(heading(asText(bud['status']) == 'over' ? 'Ways to make it work' : 'Other options', _gold));
    for (final o in p.options) {
      body.add(
        card([
          txt('${asText(o['label'])}${asNum(o['total']) != null ? '   ·   ${money(asNum(o['total']))}' : ''}', 10.5, b: true, color: _forest),
          txt(asText(o['description']), 9.3, top: 2),
          for (final c in asStrings(o['changes'])) txt('•  $c', 9, color: _muted, top: 1.5),
        ], bg: _goldBg, border: _goldBg),
      );
    }
  }

  /* ---------- flights ---------- */
  if (p.flights.isNotEmpty) {
    body.add(heading('Flights', _sky));
    if (asOf.isNotEmpty && !p.example) body.add(txt('Prices searched on $asOf. Fares are estimates based on that day for your dates (per person, return, with taxes), not live prices.', 8.5, color: _muted));
    body.add(pw.SizedBox(height: 6));
    for (final (i, f) in p.flights.indexed) {
      body.add(
        card(
          [
            txt('${i == 0 ? 'OUR PICK   ' : ''}${asText(f['airline'])}', 11, b: true, color: _forest),
            txt([asText(f['route']), asText(f['stops']), asText(f['duration']), asText(f['cabin'])].where((s) => s.isNotEmpty).join('  ·  '), 8.8, color: _muted, top: 1.5),
            txt(asText(f['why']), 9.3, top: 3),
            txt(
              asNum(f['priceLow']) != null
                  ? '${rng(asNum(f['priceLow']), asNum(f['priceHigh']))} per person, return   ·   typical ${money(asNum(f['pricePerPerson']))}${asNum(f['totalLow']) != null ? '   ·   all travellers ${rng(asNum(f['totalLow']), asNum(f['totalHigh']))}' : ''}'
                  : [if (asNum(f['pricePerPerson']) != null) '${money(asNum(f['pricePerPerson']))} per person', if (asNum(f['total']) != null) '${money(asNum(f['total']))} total'].join('   ·   '),
              9.5,
              b: true,
              color: _sky,
              top: 4,
            ),
            txt(seenOn(f), 8.2, color: _muted, top: 2),
          ],
          bg: i == 0 ? _skyBg : _mint50,
          border: i == 0 ? _skyBg : _line,
          accent: i == 0 ? _sky : null,
        ),
      );
    }
  }

  /* ---------- hotels ---------- */
  if (p.hotels.isNotEmpty) {
    body.add(heading('Hotels', _primary));
    if (asOf.isNotEmpty && !p.example) body.add(txt('Prices searched on $asOf. Room rates are estimates based on that day for your nights (with taxes), not live prices.', 8.5, color: _muted));
    final byCity = <String, List<Map<String, dynamic>>>{};
    for (final h in p.hotels) {
      byCity.putIfAbsent(asText(h['city']).isEmpty ? 'Hotels' : asText(h['city']), () => []).add(h);
    }
    for (final e in byCity.entries) {
      body.add(sub(e.key));
      for (final (i, h) in e.value.indexed) {
        final nights = asNum(h['nights'])?.toInt();
        body.add(
          card(
            [
              txt('${i == 0 ? 'OUR PICK   ' : ''}${asText(h['name'])}', 11, b: true, color: _forest),
              txt(
                [
                  if (asNum(h['stars']) != null) '${h['stars']}-star',
                  asText(h['area']),
                  if (nights != null) '$nights night${nights > 1 ? 's' : ''}',
                  if (asText(h['checkIn']).isNotEmpty) '${date(h['checkIn'])} – ${date(h['checkOut'])}',
                ].where((s) => s.isNotEmpty).join('  ·  '),
                8.8,
                color: _muted,
                top: 1.5,
              ),
              txt(
                [
                  asText(h['rating']),
                  if (asNum(h['reviews']) != null) '${_whole.format(asNum(h['reviews']))} reviews',
                  if (asStrings(h['listedOn']).isNotEmpty) 'listed on ${asStrings(h['listedOn']).join(', ')}',
                ].where((s) => s.isNotEmpty).join('  ·  '),
                8.5,
                b: true,
                color: _primary,
                top: 2,
              ),
              txt(asText(h['why']), 9.3, top: 3),
              txt(
                asNum(h['nightLow']) != null
                    ? '${rng(asNum(h['nightLow']), asNum(h['nightHigh']))} per night   ·   typical ${money(asNum(h['pricePerNight']))}${asNum(h['totalLow']) != null ? '   ·   stay ${rng(asNum(h['totalLow']), asNum(h['totalHigh']))}' : ''}'
                    : [if (asNum(h['pricePerNight']) != null) '${money(asNum(h['pricePerNight']))} per night', if (asNum(h['total']) != null) '${money(asNum(h['total']))} total'].join('   ·   '),
                9.5,
                b: true,
                color: _primary,
                top: 4,
              ),
              txt(seenOn(h), 8.2, color: _muted, top: 2),
            ],
            bg: i == 0 ? _mint : _mint50,
            border: i == 0 ? _mint : _line,
            accent: i == 0 ? _primary : null,
          ),
        );
      }
    }
  }

  /* ---------- events during the trip ---------- */
  final events = asMaps(p.json['events']);
  if (events.isNotEmpty) {
    body.add(heading('Events during your trip', _gold));
    for (final ev in events) {
      body.add(
        card([
          txt('${asText(ev['name'])}${asText(ev['type']).isNotEmpty ? '   ·   ${asText(ev['type']).toUpperCase()}' : ''}', 10.5, b: true, color: _forest),
          txt(
            [
              if (asText(ev['date']).isNotEmpty) '${date(ev['date'])}${asText(ev['endDate']).isNotEmpty && ev['endDate'] != ev['date'] ? ' – ${date(ev['endDate'])}' : ''}',
              asText(ev['city']),
            ].where((s) => s.isNotEmpty).join('  ·  '),
            8.8,
            b: true,
            color: const PdfColor.fromInt(0xFF8A5A12),
            top: 1.5,
          ),
          txt(asText(ev['why']), 9.2, top: 2),
        ], bg: _goldBg, border: _goldBg, accent: _gold),
      );
    }
    body.add(txt('Events can be moved or cancelled. Check the official source before you plan around them.', 8, color: _muted));
  }

  /* ---------- day by day (with the traveller's edits) ---------- */
  if (p.itinerary.isNotEmpty) {
    body.add(heading('Day by day', _forest));
    for (final d in p.itinerary) {
      body.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 8),
          decoration: pw.BoxDecoration(color: _mint50, border: pw.Border.all(color: _line, width: 0.6), borderRadius: pw.BorderRadius.circular(7)),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 64,
                padding: const pw.EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                decoration: const pw.BoxDecoration(color: _forest, borderRadius: pw.BorderRadius.horizontal(left: pw.Radius.circular(7))),
                child: pw.Column(
                  children: [
                    pw.Text('DAY', style: st(7.5, b: true, color: _lime)),
                    pw.Text(asText(d['day']), style: st(18, b: true, color: PdfColors.white)),
                    for (final s in [date(d['date'], 'EEE, d MMM'), asText(d['city'])].where((s) => s.isNotEmpty))
                      pw.Text(s, style: st(7.2, color: const PdfColor.fromInt(0xFFD2D4F0)), textAlign: pw.TextAlign.center),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(10, 9, 10, 10),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      txt(asText(d['title']), 11, b: true, color: _forest),
                      pw.SizedBox(height: 2),
                      labelled('Morning', asText(d['morning'])),
                      labelled('Afternoon', asText(d['afternoon'])),
                      labelled('Evening', asText(d['evening'])),
                      if (asText(d['tip']).isNotEmpty) txt('Tip: ${asText(d['tip'])}', 8.8, color: _muted, top: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  /* ---------- nearby ---------- */
  if (p.extraDestinations.isNotEmpty) {
    body.add(heading('Popular places nearby', _gold));
    final ex = [
      for (final x in p.extraDestinations) [txt(asText(x['name']), 10.5, b: true, color: _forest), txt(asText(x['why']), 9, top: 2), txt(asText(x['howToAdd']), 8.6, color: _muted, top: 2)],
    ];
    for (var i = 0; i < ex.length; i += 2) {
      body.add(pair(ex[i], i + 1 < ex.length ? ex[i + 1] : null, bg: _goldBg));
    }
  }

  /* ---------- food ---------- */
  final food = p.food;
  final dishes = asStrings(food['dishes']), places = asMaps(food['places']);
  if (asNum(food['dailyPerPerson']) != null || dishes.isNotEmpty || places.isNotEmpty) {
    body.add(heading('Food', _red));
    body.add(
      card([
        txt(
          'Food budget: ${[if (asNum(food['dailyPerPerson']) != null) '${money(asNum(food['dailyPerPerson']))} per person per day', if (asNum(food['total']) != null) '${money(asNum(food['total']))} for the trip'].join('   ·   ')}',
          10,
          b: true,
          color: _forest,
        ),
        if (dishes.isNotEmpty) txt('Must-try: ${dishes.join(', ')}', 9.3, top: 3),
      ], bg: _redBg, border: _redBg, accent: _red),
    );
    final pl = [
      for (final x in places)
        [
          txt('${asText(x['name'])}${asText(x['priceLevel']).isNotEmpty ? '   ${x['priceLevel']}' : ''}', 10, b: true, color: _forest),
          txt([asText(x['city']), asText(x['type'])].where((s) => s.isNotEmpty).join('  ·  '), 8.8, color: _muted, top: 1.5),
        ],
    ];
    for (var i = 0; i < pl.length; i += 2) {
      body.add(pair(pl[i], i + 1 < pl.length ? pl[i + 1] : null));
    }
  }

  pw.Widget table(List<String> head, List<List<String>> rows, List<double> flex, {List<String>? totalRow}) {
    pw.Widget cell(String s, {bool b = false, bool right = false, PdfColor color = _ink, double size = 9}) =>
        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_clean(s), style: st(size, b: b, color: color), textAlign: right ? pw.TextAlign.right : pw.TextAlign.left));
    return pw.Table(
      columnWidths: {for (var i = 0; i < flex.length; i++) i: pw.FlexColumnWidth(flex[i])},
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.5)),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _mint),
          children: [for (final (i, h) in head.indexed) cell(h.toUpperCase(), b: true, right: i == head.length - 1, color: _forest, size: 8)],
        ),
        for (final r in rows) pw.TableRow(children: [for (final (i, c) in r.indexed) cell(c, b: i == 0, right: i == r.length - 1)]),
        if (totalRow != null)
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _mint50),
            children: [for (final (i, c) in totalRow.indexed) cell(c, b: true, right: i == totalRow.length - 1, color: _forest)],
          ),
      ],
    );
  }

  /* ---------- transport ---------- */
  if (p.transport.isNotEmpty) {
    body.add(heading('Getting around', _sky));
    body.add(table(['What', 'Details', 'Cost'], [for (final x in p.transport) [asText(x['item']), asText(x['detail']), money(asNum(x['cost']))]], [3, 6, 2]));
  }

  /* ---------- visa ---------- */
  if (p.visa.isNotEmpty) {
    body.add(heading('Visa & entry', _primary));
    for (final v in p.visa) {
      body.add(
        card(
          [
            txt('${asText(v['country'])}${asText(t['nationality']).isNotEmpty ? '  —  for ${t['nationality']} passports' : ''}', 9, b: true, color: _muted),
            txt(asText(v['requirement']), 13, b: true, color: _forest, top: 2),
            labelled('Stay', asText(v['stay'])),
            labelled('Cost', asText(v['cost'])),
            labelled('Processing', asText(v['processing'])),
            txt(asText(v['notes']), 9.3, top: 3),
            for (final o in asStrings(v['otherEntry'])) txt('•  $o', 9, top: 1.5),
            txt(
              'Checked ${date(v['checkedOn']).isEmpty ? 'recently' : date(v['checkedOn'])}${asText(v['sourceName']).isNotEmpty ? ' · Source: ${v['sourceName']}' : ''}${asText(v['sourceUrl']).isNotEmpty ? ' (${v['sourceUrl']})' : ''}. Rules change — confirm with the official source before you travel.',
              8.2,
              color: _muted,
              top: 4,
            ),
          ],
          bg: _mint,
          border: _mint,
          accent: _primary,
        ),
      );
    }
  }

  /* ---------- costs ---------- */
  if (p.costs.isNotEmpty) {
    body.add(heading('Where the money goes', _forest));
    final amounts = [for (final c in p.costs) (asNum(c['amount']) ?? 0).toDouble()];
    final sum = amounts.fold(0.0, (a, b) => a + b), max = amounts.fold(0.0, (a, b) => b > a ? b : a);
    const palette = [_forest, _primary, PdfColor.fromInt(0xFF8FC9E0), _sky, _gold, _red, _muted];
    body.add(
      card([
        for (final (i, c) in p.costs.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
            child: pw.Row(
              children: [
                pw.SizedBox(width: 120, child: pw.Text(asText(c['category']), style: st(9), maxLines: 1)),
                pw.Expanded(
                  child: pw.Stack(
                    children: [
                      pw.Container(height: 8, decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(3))),
                      pw.Container(
                        height: 8,
                        width: 230 * (max == 0 ? 0 : amounts[i] / max) + 2,
                        decoration: pw.BoxDecoration(color: palette[i % palette.length], borderRadius: pw.BorderRadius.circular(3)),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 70, child: pw.Text(money(amounts[i]), style: st(9, b: true, color: _forest), textAlign: pw.TextAlign.right)),
                pw.SizedBox(width: 30, child: pw.Text('${sum == 0 ? 0 : (amounts[i] / sum * 100).round()}%', style: st(8, color: _muted), textAlign: pw.TextAlign.right)),
              ],
            ),
          ),
      ]),
    );
    final n = adults + kids;
    final tot = 'Total${n > 1 ? ' for $n travellers' : ''}';
    body.add(
      hasRange
          ? table(['Item', 'Likely range', 'Typical'], [for (final c in p.costs) [asText(c['category']), rng(asNum(c['low']), asNum(c['high'])), money(asNum(c['amount']))]], [5, 3.5, 2],
              totalRow: [tot, rng(asNum(bud['low']), asNum(bud['high'])), money(total)])
          : table(['Item', 'Estimate'], [for (final c in p.costs) [asText(c['category']), money(asNum(c['amount']))]], [6, 3], totalRow: [tot, money(total)]),
    );
  }

  /* ---------- tips ---------- */
  if (p.tips.isNotEmpty) {
    body.add(heading('Good to know', _gold));
    final tp = [for (final x in p.tips) [txt(asText(x['title']), 10, b: true, color: _forest), txt(asText(x['text']), 9, top: 2)]];
    for (var i = 0; i < tp.length; i += 2) {
      body.add(pair(tp[i], i + 1 < tp.length ? tp[i + 1] : null));
    }
  }

  /* ---------- sources ---------- */
  final sources = asMaps(p.json['sources']);
  if (sources.isNotEmpty) {
    body.add(heading('Sources we checked', _muted));
    for (final s in sources) {
      final url = asText(s['url']);
      final label = asText(s['title']).isNotEmpty ? asText(s['title']) : url;
      body.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3, left: 4),
          child: url.startsWith('http') ? pw.UrlLink(destination: url, child: pw.Text(label, style: st(9, color: _sky))) : pw.Text(label, style: st(9, color: _sky)),
        ),
      );
    }
  }

  /* ---------- travel checklist: tick boxes, two columns ---------- */
  final st0 = ChecklistState.fromJson(trip.checklist);
  final groups = groupsWithCustom(buildChecklist(p.json), st0).where((g) => g.items.isNotEmpty).toList();
  if (groups.isNotEmpty) {
    body.add(heading('Travel checklist', _primary));
    pw.Widget tick(ChecklistItem it) {
      final on = st0.done[it.key] == true;
      return pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 9,
            height: 9,
            margin: const pw.EdgeInsets.only(top: 1.5, right: 6),
            decoration: pw.BoxDecoration(color: on ? _primary : null, border: pw.Border.all(color: on ? _primary : _muted, width: 0.8), borderRadius: pw.BorderRadius.circular(2)),
            child: on ? pw.Center(child: pw.Text('x', style: st(7, b: true, color: PdfColors.white))) : null,
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [pw.Text(_clean(it.text), style: st(9)), if (it.why.isNotEmpty) pw.Text(_clean(it.why), style: st(7.6, color: _muted))],
            ),
          ),
        ],
      );
    }

    for (final g in groups) {
      final done = g.items.where((i) => st0.done[i.key] == true).length;
      body.add(sub('${g.name}  ·  $done/${g.items.length}'));
      for (var i = 0; i < g.items.length; i += 2) {
        body.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(child: tick(g.items[i])),
                pw.SizedBox(width: 14),
                pw.Expanded(child: i + 1 < g.items.length ? tick(g.items[i + 1]) : pw.SizedBox()),
              ],
            ),
          ),
        );
      }
    }
  }

  /* ---------- terms for this plan ---------- */
  final when = asOf.isEmpty ? 'the date shown on this plan' : asOf;
  final terms = [
    (
      'Prices are as of $when.',
      'Every flight, hotel, transport, food, activity and budget figure was estimated by AI at the moment this plan was made, from public information found then. They are not live prices${hasRange ? '; they are shown as a likely range (low to high) with a typical price, and the real price can still fall outside that range.' : '.'}',
    ),
    ('Prices are not guaranteed.', 'Fares and room rates change often, sometimes many times a day, and seats or rooms may sell out. The price you pay when you book may be higher or lower than shown, and we cannot guarantee any exact price.'),
    ('Estimates, not quotes.', 'Figures are AI-researched estimates, not quotes or offers. They may leave out taxes, fees, baggage, resort or city charges, card or currency-conversion costs; prices in other currencies use approximate exchange rates.'),
    ('Events can change.', 'Festivals, holidays and events listed are from public sources and may be moved, changed or cancelled. Check the official source before you plan around them.'),
    ('We do not book travel.', 'Nestiy is not a travel agent and does not book or sell travel. Always confirm prices, times, availability and conditions with the airline, hotel or provider before booking.'),
    ('Visa and entry rules are guidance only.', 'They are not legal or immigration advice. Confirm with the official government source or embassy, and check advisories, health rules and insurance.'),
    ('Shopping links', 'in the travel checklist go to outside stores we do not control; their prices and products are their own.'),
  ];
  body.add(heading('Terms & conditions for this plan', _red));
  body.add(
    card([
      for (final (k, (a, b)) in terms.indexed) txt('${k + 1}.  $a $b', 8.8, b: k < 2, color: k < 2 ? _ink : _muted, top: k == 0 ? 0 : 3),
      txt(
        'Smart Holiday is an AI planning tool. Nestiy is not affiliated with the airlines, hotels or websites named here; names and trademarks belong to their owners. Full terms: nestiy.com/terms',
        8,
        color: _muted,
        top: 5,
      ),
    ], bg: _redBg, border: _redBg, accent: _red),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      margin: const pw.EdgeInsets.fromLTRB(16 * PdfPageFormat.mm, 14 * PdfPageFormat.mm, 16 * PdfPageFormat.mm, 12 * PdfPageFormat.mm),
      footer: (ctx) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 5),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _line, width: 0.8))),
        child: pw.Row(
          children: [
            pw.Text('nestiy', style: st(7.8, b: true, color: _primary)),
            pw.SizedBox(width: 8),
            pw.Expanded(child: pw.Text('Smart Holiday  ·  ${trip.title}', style: st(7.8, color: _muted), maxLines: 1)),
            pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: st(7.8, color: _muted)),
          ],
        ),
      ),
      build: (_) => _keepHeadings(body, headings),
    ),
  );
  return doc.save();
}

pw.Widget _heading(String title, PdfColor color, pw.TextStyle Function(double, {bool b, PdfColor color}) st) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 14, bottom: 8),
  child: pw.Row(
    children: [
      pw.Container(width: 3.5, height: 16, decoration: pw.BoxDecoration(color: color, borderRadius: pw.BorderRadius.circular(2))),
      pw.SizedBox(width: 7),
      pw.Text(title, style: st(14, b: true, color: _forest)),
    ],
  ),
);

/// A section heading goes to the next page together with its first card, never alone at the
/// bottom of a page.
List<pw.Widget> _keepHeadings(List<pw.Widget> body, Set<pw.Widget> headings) {
  final out = <pw.Widget>[];
  for (var i = 0; i < body.length; i++) {
    if (headings.contains(body[i]) && i + 1 < body.length) {
      out.add(pw.Inseparable(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [body[i], body[i + 1]])));
      i++;
    } else {
      out.add(body[i]);
    }
  }
  return out;
}
