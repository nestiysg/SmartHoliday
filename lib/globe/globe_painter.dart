import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'world.dart';

/// The cartoon 3D globe of the website's "My travel map" (assets/js/travel-map.js), drawn the
/// same way: a glossy ocean with an atmosphere, countries visited in warm yellow and planned ones
/// in mint, drifting clouds, flight arcs rising from home and landmark badges on the cities.
class GlobeView {
  const GlobeView({required this.centre, required this.radius, required this.lon, required this.lat, this.time = 0});
  final Offset centre;
  final double radius;

  /// The longitude and latitude facing the viewer.
  final double lon, lat;

  /// Seconds, for the clouds and bobbing badges.
  final double time;
}

const _clouds = [(-30.0, 40.0), (20.0, -10.0), (80.0, 30.0), (140.0, -20.0), (-120.0, 10.0), (-70.0, -35.0), (110.0, 55.0), (170.0, 15.0), (-160.0, -45.0), (40.0, 60.0), (60.0, -40.0)];

class _Turn {
  _Turn(double lon, double lat) : cl0 = math.cos(lon * math.pi / 180), sl0 = math.sin(lon * math.pi / 180), cp0 = math.cos(lat * math.pi / 180), sp0 = math.sin(lat * math.pi / 180);
  final double cl0, sl0, cp0, sp0;

  /// A unit vector turned to face the viewer: x right, y up, z towards the viewer.
  (double, double, double) of(double x, double y, double z) {
    final c = x * cl0 + y * sl0;
    return (y * cl0 - x * sl0, cp0 * z - sp0 * c, sp0 * z + cp0 * c);
  }
}

(double, double, double) _unit(double lat, double lng) {
  final la = lat * math.pi / 180, lo = lng * math.pi / 180;
  return (math.cos(la) * math.cos(lo), math.cos(la) * math.sin(lo), math.sin(la));
}

void paintGlobe(Canvas canvas, GlobeView v, World world, GlobeData a, {bool labels = true}) {
  final cx = v.centre.dx, cy = v.centre.dy, r = v.radius, t = v.time;
  final turn = _Turn(v.lon, v.lat);
  final ball = Rect.fromCircle(center: v.centre, radius: r);

  // A point (with height h above the surface) on screen, and how much it faces the viewer.
  (Offset, double) place(double lat, double lng, [double h = 0]) {
    final (x, y, z) = _unit(lat, lng);
    final (px, py, pz) = turn.of(x, y, z);
    final k = r * (1 + h);
    return (Offset(cx + k * px, cy - k * py), pz);
  }

  // soft ground shadow
  canvas.save();
  canvas.translate(cx, cy + r * 1.08);
  canvas.scale(1, 0.18);
  canvas.drawCircle(
    Offset.zero,
    r * 0.95,
    Paint()..shader = ui.Gradient.radial(Offset.zero, r * 0.95, [const Color(0x590A1428), const Color(0x000A1428)]),
  );
  canvas.restore();

  // atmosphere halo
  canvas.drawCircle(
    v.centre,
    r * 1.22,
    Paint()..shader = ui.Gradient.radial(v.centre, r * 1.22, [const Color(0x008CDCFF), const Color(0x8C8CDCFF), const Color(0x2E8CDCFF), const Color(0x008CDCFF)], [0, 0.92 / 1.22, (0.92 + 0.3 * 0.45) / 1.22, 1]),
  );

  // ocean
  canvas.drawCircle(
    v.centre,
    r,
    Paint()..shader = ui.Gradient.radial(Offset(cx - r * 0.35, cy - r * 0.4), r * 1.25, [const Color(0xFF7FDCFF), const Color(0xFF36A9E6), const Color(0xFF1B6FB8)], [0.08, 0.5, 1]),
  );

  // land: the far side of each ring is pressed onto the rim, which is where it would meet it
  canvas.save();
  canvas.clipPath(Path()..addOval(ball));
  final border = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  for (final c in world.countries) {
    final state = a.countries[c.name];
    final fill = Paint()..color = state == true ? const Color(0xFFFFD166) : state == false ? const Color(0xFFB9F0B4) : const Color(0xFF7ED687);
    border
      ..strokeWidth = state != null ? 1.1 : 0.6
      ..color = state == true ? const Color(0xFFE8A33D) : state == false ? const Color(0xFF5CBF6E) : const Color(0xBF2C8246);
    final shape = Path(), edges = Path();
    for (final ring in c.rings) {
      var front = false;
      final n = ring.length ~/ 3;
      final pts = List<Offset>.filled(n, Offset.zero);
      final vis = List<bool>.filled(n, false);
      for (var i = 0; i < n; i++) {
        final (x, y, z) = turn.of(ring[i * 3], ring[i * 3 + 1], ring[i * 3 + 2]);
        if (z >= 0) {
          front = true;
          vis[i] = true;
          pts[i] = Offset(cx + r * x, cy - r * y);
        } else {
          final l = math.sqrt(x * x + y * y);
          pts[i] = l < 1e-6 ? v.centre : Offset(cx + r * x / l, cy - r * y / l);
        }
      }
      if (!front) continue;
      shape.addPolygon(pts, true);
      for (var i = 1; i < n; i++) {
        if (vis[i] && vis[i - 1]) {
          edges
            ..moveTo(pts[i - 1].dx, pts[i - 1].dy)
            ..lineTo(pts[i].dx, pts[i].dy);
        }
      }
    }
    canvas.drawPath(shape, fill);
    canvas.drawPath(edges, border);
  }

  // soft clouds drifting slowly over the front side
  for (var i = 0; i < _clouds.length; i++) {
    final (lng, lat) = _clouds[i];
    final (p, d) = place(lat, lng + t * 1.5, 0.04);
    if (d < 0.15) continue;
    final s = r * 0.055 * (0.8 + (i % 3) * 0.2) * (0.6 + 0.4 * d);
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.55 * d);
    for (final (bx, by, bk) in const [(0.0, 0.0, 1.0), (-0.9, 0.25, 0.7), (0.9, 0.25, 0.75), (0.35, -0.35, 0.7)]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(p.dx + bx * s, p.dy + by * s), width: s * bk * 2.3, height: s * bk * 1.6), cloud);
    }
  }
  canvas.restore();

  // 3D shading: light from the top left, darker towards the edge, and a glossy highlight
  canvas.drawCircle(
    v.centre,
    r,
    Paint()
      ..shader = ui.Gradient.radial(Offset(cx - r * 0.42, cy - r * 0.45), r * 1.6, [const Color(0x59FFFFFF), const Color(0x0DFFFFFF), const Color(0x1A0A285A), const Color(0x730A1E46)], [0.03, 0.25, 0.55, 0.85]),
  );
  final glossAt = Offset(cx - r * 0.45, cy - r * 0.55);
  canvas.drawCircle(v.centre, r, Paint()..shader = ui.Gradient.radial(glossAt, r * 0.42, [const Color(0x8CFFFFFF), const Color(0x00FFFFFF)]));
  canvas.drawCircle(
    v.centre,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, r * 0.012)
      ..color = const Color(0xA6FFFFFF),
  );

  // flight arcs: great circles lifted above the surface (planned ones dashed)
  for (final rt in a.routes) {
    final (ax, ay, az) = _unit(rt.fromLat, rt.fromLng);
    final (bx, by, bz) = _unit(rt.toLat, rt.toLng);
    final omega = math.acos((ax * bx + ay * by + az * bz).clamp(-1.0, 1.0));
    final lift = math.min(0.2, 0.06 + km(rt.fromLat, rt.fromLng, rt.toLat, rt.toLng) / 60000);
    final paint = Paint()
      ..strokeWidth = math.max(1.6, r * (rt.visited ? 0.012 : 0.009))
      ..strokeCap = StrokeCap.round
      ..color = rt.visited ? const Color(0xF2FF785A) : const Color(0xE6FFFFFF);
    const n = 48;
    Offset? prev;
    var prevShow = false;
    for (var i = 0; i <= n; i++) {
      final u = i / n;
      double x, y, z;
      if (omega < 1e-6) {
        (x, y, z) = (ax, ay, az);
      } else {
        final s1 = math.sin((1 - u) * omega) / math.sin(omega), s2 = math.sin(u * omega) / math.sin(omega);
        (x, y, z) = (s1 * ax + s2 * bx, s1 * ay + s2 * by, s1 * az + s2 * bz);
      }
      final (px, py, pz) = turn.of(x, y, z);
      final k = r * (1 + lift * math.sin(math.pi * u));
      final p = Offset(cx + k * px, cy - k * py);
      final outside = (p - v.centre).distanceSquared > r * r * 1.01;
      final show = pz > 0 && (!outside || pz > 0.3); // hide the part that bends round the back
      final dashOn = rt.visited || ((i + (t * 4).floor()) % 3 != 0);
      if (prev != null && show && prevShow && dashOn) canvas.drawLine(prev, p, paint);
      prev = p;
      prevShow = show;
    }
  }

  // home
  for (final h in a.homes) {
    final (p, d) = place(h.lat, h.lng);
    if (d < 0.05) continue;
    _badge(canvas, p, '🏠', r * 0.07, d, Colors.white, null);
  }

  // places: small dots for all, landmark badges for the first city of each country
  final tags = <(Offset, String, double)>[];
  final dots = a.places.toList()..sort((x, y) => x.lat.compareTo(y.lat));
  for (final pl in dots) {
    final (p, d) = place(pl.lat, pl.lng);
    if (d < 0.05) continue;
    final dot = math.max(2.5, r * 0.016);
    canvas.drawCircle(p, dot, Paint()..color = pl.visited ? const Color(0xFFFF6B5B) : Colors.white);
    canvas.drawCircle(
      p,
      dot,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x9914283C),
    );
    if (pl.badge) {
      final bob = math.sin(t * 1.6 + pl.lng) * r * 0.006;
      _badge(canvas, p.translate(0, bob), pl.icon, r * (pl.visited ? 0.085 : 0.068), d, pl.visited ? const Color(0xFFFFF4D6) : Colors.white, pl.visited ? const Color(0xFFFF8A5B) : const Color(0xFF7ED687));
      if (d > 0.35 && labels) tags.add((p, pl.name, d));
    }
  }
  // city name tags under the badges (skipping ones that would overlap)
  final placed = <Rect>[];
  for (final (p, text, d) in tags) {
    final tp = _text(text, TextStyle(fontFamily: 'Manrope', fontSize: math.max(10, r * 0.045), fontWeight: FontWeight.w800, color: const Color(0xFF17324D)));
    final w = tp.width + r * 0.05, h = r * 0.07;
    final box = Rect.fromLTWH(p.dx - w / 2, p.dy + r * 0.035, w, h);
    if (placed.any((b) => b.overlaps(box))) continue;
    placed.add(box);
    final alpha = math.min(1.0, d * 1.5);
    canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(h / 2)), Paint()..color = Colors.white.withValues(alpha: 0.92 * alpha));
    tp.paint(canvas, Offset(p.dx - tp.width / 2, box.center.dy - tp.height / 2));
  }
}

final _texts = <String, TextPainter>{};

TextPainter _text(String text, TextStyle style) {
  final key = '$text|${style.fontSize?.round()}|${style.color?.toARGB32()}|${style.fontWeight}';
  return _texts[key] ??= (TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout());
}

/// A round "sticker" with an emoji landmark on a little stem.
void _badge(Canvas canvas, Offset at, String icon, double size, double depth, Color bg, Color? ring) {
  final s = size * (0.75 + 0.25 * depth), top = at.dy - s * 2.1;
  final alpha = math.min(1.0, depth * 1.6);
  canvas.drawLine(
    at,
    Offset(at.dx, top + s),
    Paint()
      ..color = const Color(0x8C14283C).withValues(alpha: 0.55 * alpha)
      ..strokeWidth = math.max(1.5, s * 0.12),
  );
  canvas.drawCircle(Offset(at.dx + s * 0.12, top + s * 0.28), s * 1.02, Paint()..color = const Color(0x400A1E3C).withValues(alpha: 0.25 * alpha));
  canvas.drawCircle(Offset(at.dx, top), s, Paint()..color = bg.withValues(alpha: alpha));
  if (ring != null) {
    canvas.drawCircle(
      Offset(at.dx, top),
      s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2, s * 0.16)
        ..color = ring.withValues(alpha: alpha),
    );
  }
  // Emoji are laid out once at a fixed size, then scaled.
  final tp = _text(icon, const TextStyle(fontSize: 40));
  final k = s * 1.25 / 40;
  canvas.save();
  canvas.translate(at.dx, top + s * 0.06);
  canvas.scale(k);
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
}

/// The live globe on the Globe tab.
class GlobePainter extends CustomPainter {
  GlobePainter({required this.world, required this.data, required this.lon, required this.lat, required this.time});
  final World world;
  final GlobeData data;
  final double lon, lat, time;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) * 0.4;
    paintGlobe(canvas, GlobeView(centre: Offset(size.width / 2, size.height * 0.48), radius: r, lon: lon, lat: lat, time: time), world, data);
  }

  @override
  bool shouldRepaint(GlobePainter old) => old.lon != lon || old.lat != lat || old.time != time || old.data != data;
}

/// The 1200 × 630 picture for sharing, as on the website: the globe on an evening sky and a panel
/// with the trips, countries and cities.
Future<Uint8List> globePicture(World world, GlobeData a, {required String title}) async {
  const w = 1200.0, h = 630.0;
  final rec = ui.PictureRecorder();
  final g = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  g.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, h), [const Color(0xFF1D2F5C), const Color(0xFF4B5F9E), const Color(0xFFF6B38E)], [0, 0.55, 1]));
  for (var i = 0; i < 60; i++) {
    final x = ((i * 137.5) % 1) * w, sx = (i * 97) % w, sy = (i * 53) % (h * 0.5);
    g.drawCircle(Offset((sx + x) % w, sy), (i % 3) * 0.5 + 0.6, Paint()..color = Colors.white.withValues(alpha: 0.25 + (i % 5) * 0.1));
  }
  final (lon, lat) = a.centre;
  paintGlobe(g, GlobeView(centre: const Offset(360, 318), radius: 236, lon: lon, lat: lat, time: 2), world, a);

  // right-hand panel
  const panel = Rect.fromLTWH(690, 60, 460, 510);
  g.drawRRect(RRect.fromRectAndRadius(panel, const Radius.circular(28)), Paint()..color = const Color(0x1FFFFFFF));
  g.drawRRect(
    RRect.fromRectAndRadius(panel, const Radius.circular(28)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0x40FFFFFF),
  );
  TextPainter txt(String s, double size, Color color, {FontWeight weight = FontWeight.w800, double? maxWidth, int? maxLines}) =>
      TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: 'Manrope', fontSize: size, fontWeight: weight, color: color)),
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: maxLines != null ? '…' : null,
      )..layout(maxWidth: maxWidth ?? double.infinity);
  txt('NESTIY SMART HOLIDAY', 16, const Color(0xFFFFE9A8)).paint(g, const Offset(724, 90));
  final head = txt(title, 38, Colors.white, maxWidth: 400, maxLines: 2);
  head.paint(g, const Offset(724, 118));
  var y = 118 + head.height + 22;
  final chips = ['${a.mapped} trip${a.mapped == 1 ? '' : 's'}', '${a.countryCount} countr${a.countryCount == 1 ? 'y' : 'ies'}', '${a.places.length} cit${a.places.length == 1 ? 'y' : 'ies'}', if (a.visited > 0) '${a.visited} visited'];
  var x = 724.0;
  for (final s in chips) {
    final tp = txt(s, 17, Colors.white, weight: FontWeight.w700);
    final cw = tp.width + 26;
    if (x + cw > 1126) {
      x = 724;
      y += 44;
    }
    g.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, cw, 34), const Radius.circular(17)), Paint()..color = const Color(0x2EFFFFFF));
    tp.paint(g, Offset(x + 13, y + 17 - tp.height / 2));
    x += cw + 10;
  }
  y += 62;
  var rows = math.max(1, math.min(a.countryList.length, ((520 - y) / 38).floor()));
  if (rows < a.countryList.length) rows = math.max(1, rows - 1); // room for "+ n more"
  for (final c in a.countryList.take(rows)) {
    txt(c.icon, 24, Colors.white).paint(g, Offset(724, y - 4));
    txt(c.name.replaceAll(' of America', ''), 20, Colors.white, weight: FontWeight.w700, maxWidth: 270, maxLines: 1).paint(g, Offset(764, y));
    final st = txt(c.visited ? 'VISITED' : 'PLANNED', 13, c.visited ? const Color(0xFFFFD166) : const Color(0xB3FFFFFF));
    st.paint(g, Offset(1124 - st.width, y + 5));
    y += 38;
  }
  if (a.countryList.length > rows) txt('+ ${a.countryList.length - rows} more', 15, const Color(0xBFFFFFFF), weight: FontWeight.w700).paint(g, Offset(764, y - 4));
  txt('Planned with Nestiy Smart Holiday · nestiy.com', 15, const Color(0xD9FFFFFF), weight: FontWeight.w700).paint(g, const Offset(724, 530));

  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}
