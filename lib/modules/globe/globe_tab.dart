import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';

/// My travel globe: where the trips go, with "I went" for the visited ones.
///
/// This first version draws the trips' cities on a spinning globe with flight arcs from
/// home; the website's cartoon globe with coloured countries comes next.
class GlobeTab extends StatefulWidget {
  const GlobeTab({super.key});

  @override
  State<GlobeTab> createState() => _GlobeTabState();
}

class _GlobeTabState extends State<GlobeTab> {
  final _repo = Get.find<TripRepository>();
  double _lon = 100;
  double _lat = 15;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Obx(() {
        final trips = _repo.trips.toList();
        final pins = <_Pin>[];
        _Pin? home;
        final visited = <String>{}, planned = <String>{};
        for (final t in trips) {
          for (final p in t.places) {
            final lat = asNum(p['lat']), lng = asNum(p['lng']);
            final country = asText(p['country']);
            if (country.isNotEmpty) (t.visited ? visited : planned).add(country);
            if (lat != null && lng != null) pins.add(_Pin(lat.toDouble(), lng.toDouble(), t.visited));
          }
          final f = t.fromPlace;
          if (home == null && asNum(f['lat']) != null) home = _Pin(asNum(f['lat'])!.toDouble(), asNum(f['lng'])!.toDouble(), false);
        }
        planned.removeAll(visited);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text('Your travel memories', style: body(14, color: AppColors.muted)), Text('My travel globe', style: heading(26))],
              ),
            ),
            const SizedBox(height: 14),
            SkyPanel(
              padding: EdgeInsets.zero,
              child: SizedBox(
                height: 320,
                child: Stack(
                  children: [
                    GestureDetector(
                      onPanUpdate: (d) => setState(() {
                        _lon -= d.delta.dx * 0.4;
                        _lat = (_lat + d.delta.dy * 0.3).clamp(-60.0, 60.0);
                      }),
                      child: Center(
                        child: Semantics(
                          label: 'Globe with ${pins.length} places from your trips. Drag to spin.',
                          child: CustomPaint(size: const Size(270, 270), painter: _GlobePainter(pins: pins, home: home, lon: _lon, lat: _lat, dark: AppColors.dark)),
                        ),
                      ),
                    ),
                    const Positioned(right: 0, bottom: 4, child: Nestiy(NestiyPose.flying, size: 104)),
                    Positioned(left: 14, bottom: 14, child: Tag('Drag to spin', color: AppColors.muted, background: AppColors.card)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _legend(const Color(0xFFE0A93B), 'Visited'),
                const SizedBox(width: 14),
                _legend(AppColors.roof, 'Planned'),
                const SizedBox(width: 14),
                _legend(AppColors.chimney, 'Home'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _stat('${visited.length}', 'countries visited'),
                const SizedBox(width: 10),
                _stat('${trips.length}', 'trips planned'),
                const SizedBox(width: 10),
                _stat('${pins.length}', 'cities pinned'),
              ],
            ),
            if (visited.isNotEmpty || planned.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in visited) Tag(c, color: AppColors.accent, background: AppColors.peach, icon: Icons.check_rounded),
                  for (final c in planned) Tag(c, color: AppColors.skyText, background: AppColors.skyTint),
                ],
              ),
            ],
            const SizedBox(height: 16),
            if (trips.isEmpty) const NestiyMessage(pose: NestiyPose.sleeping, title: 'Your globe is waiting', text: 'Plan a trip and its cities appear here.'),
            for (final t in trips)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  child: Row(
                    children: [
                      IconTile(Icons.place_outlined, color: AppColors.mintText, background: AppColors.mint),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, style: heading(15), maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text(t.visited ? 'Visited' : 'Planned', style: body(12.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
                      FilterChip(
                        label: const Text('I went'),
                        selected: t.visited,
                        onSelected: (v) => _repo.setVisited(t.id, v).catchError((Object e) => showMessage(e.toString(), error: true)),
                        selectedColor: AppColors.peach,
                        checkmarkColor: AppColors.accent,
                        side: BorderSide(color: AppColors.line),
                        shape: const StadiumBorder(),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _legend(Color c, String label) => Row(
    children: [
      Container(width: 12, height: 12, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
      const SizedBox(width: 6),
      Text(label, style: body(13, color: AppColors.muted)),
    ],
  );

  Widget _stat(String n, String label) => Expanded(
    child: AppCard(
      shadow: false,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: heading(24)), Text(label, style: body(12, color: AppColors.muted))]),
    ),
  );
}

class _Pin {
  const _Pin(this.lat, this.lng, this.visited);
  final double lat, lng;
  final bool visited;
}

/// An orthographic globe with a soft grid, the trips' cities and arcs from home.
class _GlobePainter extends CustomPainter {
  _GlobePainter({required this.pins, required this.home, required this.lon, required this.lat, required this.dark});
  final List<_Pin> pins;
  final _Pin? home;
  final double lon, lat;
  final bool dark;

  static double _rad(double d) => d * math.pi / 180;

  /// Screen position, or null when the point is on the far side.
  Offset? _project(double la, double lo, Offset c, double r) {
    final phi = _rad(la), lam = _rad(lo - lon), phi0 = _rad(lat);
    final cosc = math.sin(phi0) * math.sin(phi) + math.cos(phi0) * math.cos(phi) * math.cos(lam);
    if (cosc < 0) return null;
    final x = r * math.cos(phi) * math.sin(lam);
    final y = r * (math.cos(phi0) * math.sin(phi) - math.sin(phi0) * math.cos(phi) * math.cos(lam));
    return Offset(c.dx + x, c.dy - y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF8CC8E6));
    canvas.drawCircle(c, r, Paint()
      ..shader = RadialGradient(center: const Alignment(-0.4, -0.5), radius: 1, colors: [Colors.white.withValues(alpha: 0.35), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: r)));
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var la = -60.0; la <= 60; la += 30) {
      _line(canvas, [for (var lo = -180.0; lo <= 180; lo += 4) (la, lo)], c, r, grid);
    }
    for (var lo = -180.0; lo < 180; lo += 30) {
      _line(canvas, [for (var la = -88.0; la <= 88; la += 4) (la, lo)], c, r, grid);
    }
    final h = home;
    if (h != null) {
      final arc = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (final p in pins) {
        // A great-circle route, sampled.
        final pts = <(double, double)>[];
        for (var t = 0.0; t <= 1.0001; t += 0.05) {
          pts.add((h.lat + (p.lat - h.lat) * t, h.lng + (p.lng - h.lng) * t));
        }
        _line(canvas, pts, c, r, arc, dashed: true);
      }
      final o = _project(h.lat, h.lng, c, r);
      if (o != null) {
        canvas.drawCircle(o, 7, Paint()..color = Colors.white);
        canvas.drawCircle(o, 5, Paint()..color = AppColors.chimney);
      }
    }
    for (final p in pins) {
      final o = _project(p.lat, p.lng, c, r);
      if (o == null) continue;
      final color = p.visited ? const Color(0xFFE0A93B) : AppColors.roof;
      final path = Path()
        ..moveTo(o.dx, o.dy)
        ..quadraticBezierTo(o.dx - 9, o.dy - 11, o.dx - 9, o.dy - 17)
        ..arcToPoint(Offset(o.dx + 9, o.dy - 17), radius: const Radius.circular(9))
        ..quadraticBezierTo(o.dx + 9, o.dy - 11, o.dx, o.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
      canvas.drawPath(path, Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      canvas.drawCircle(Offset(o.dx, o.dy - 17), 3.2, Paint()..color = Colors.white);
    }
  }

  void _line(Canvas canvas, List<(double, double)> pts, Offset c, double r, Paint paint, {bool dashed = false}) {
    Offset? prev;
    var i = 0;
    for (final (la, lo) in pts) {
      final o = _project(la, lo, c, r);
      if (o != null && prev != null && (!dashed || i.isEven)) canvas.drawLine(prev, o, paint);
      prev = o;
      i++;
    }
  }

  @override
  bool shouldRepaint(_GlobePainter old) => old.lon != lon || old.lat != lat || old.pins.length != pins.length || old.dark != dark;
}
