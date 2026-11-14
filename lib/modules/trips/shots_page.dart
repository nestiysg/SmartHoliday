import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../getthere/get_there_page.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';

/// "Nestiy's shot": the day's popular photo spots, including the ones locals and photographers
/// know, and how people take their best-loved photo there: where to stand, the angle, the light
/// and a pose. The pictures are original Nestiy illustrations drawn for this guide (website 89);
/// no one's photo is copied. "See people's photos" opens a web search instead.
class ShotsPage extends StatefulWidget {
  const ShotsPage({super.key, required this.tripId, required this.day, this.plan});
  final int tripId;
  final int day;

  /// The trip, for directions to a spot.
  final PlanView? plan;

  @override
  State<ShotsPage> createState() => _ShotsPageState();
}

class _ShotsPageState extends State<ShotsPage> {
  final _repo = Get.find<TripRepository>();
  List<ShotSpot>? _spots;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _repo.dayShots(widget.tripId, widget.day, refresh: refresh);
      if (mounted) setState(() => _spots = [for (final x in asMaps(s['spots'])) ShotSpot(x)]);
    } on TripException catch (e) {
      if (mounted) setState(() => _error = e.offline ? 'Finding photo spots needs internet. Try again when you’re online.' : e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final spots = _spots;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nestiy’s shot'),
        actions: [
          if (spots != null && !_loading) IconButton(tooltip: 'Look again for photo spots', icon: const Icon(Icons.refresh_rounded), onPressed: () => _load(refresh: true)),
        ],
      ),
      body: _loading && spots == null
          ? const NestiyMessage(
              pose: NestiyPose.flying,
              title: 'Nestiy is scouting the best photo spots…',
              text: 'Finding where people take their favourite photos today, and drawing each shot for you. This can take a minute.',
            )
          : _error != null && spots == null
          ? NestiyMessage(pose: NestiyPose.oops, title: 'No photo spots yet', text: _error, action: 'Try again', onAction: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                if (_loading) const LinearProgressIndicator(),
                Text('Day ${widget.day}: the spots people love to photograph, and how to take the shot.', style: body(14, color: AppColors.muted)),
                const SizedBox(height: 4),
                Text(
                  'The pictures are Nestiy illustrations drawn for this guide, so no one’s photos are used. Tap “See people’s photos” to look at real ones on the web.',
                  style: body(12, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                for (final s in spots ?? const <ShotSpot>[]) _spot(s),
              ],
            ),
    );
  }

  Widget _spot(ShotSpot s) {
    final pose = NestiyPose.values.where((p) => p.name == s.nestiyPose).firstOrNull ?? NestiyPose.hello;
    final art = Container(
      color: AppColors.sky,
      alignment: Alignment.center,
      child: Nestiy(pose, size: 160),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              child: AspectRatio(
                aspectRatio: 1,
                child: s.image == null
                    ? art
                    : Image.network(
                        s.image!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => art,
                        loadingBuilder: (_, child, p) => p == null ? child : Container(color: AppColors.sky, alignment: Alignment.center, child: const CircularProgressIndicator()),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name, style: heading(18)),
                  if (s.why.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(s.why, style: body(13.5, color: AppColors.muted))),
                  const SizedBox(height: 10),
                  for (final (icon, label, text) in [
                    (Icons.schedule_rounded, 'When', s.bestTime),
                    (Icons.place_outlined, 'Stand', s.standWhere),
                    (Icons.photo_camera_outlined, 'Angle', s.angle),
                    (Icons.accessibility_new_rounded, 'Pose', s.pose),
                    (Icons.lightbulb_outline_rounded, 'Tip', s.tip),
                  ])
                    if (text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 18, color: AppColors.accent),
                            const SizedBox(width: 8),
                            SizedBox(width: 50, child: Text(label, style: body(13.5, weight: FontWeight.w900))),
                            Expanded(child: Text(text, style: body(13.5, color: AppColors.ink))),
                          ],
                        ),
                      ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => showGetThere(Destination(s.name, city: s.place, kind: 'Photo spot'), widget.plan),
                        icon: const Icon(Icons.directions_rounded, size: 18),
                        label: const Text('Get there'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => launchUrl(
                          Uri.https('www.google.com', '/search', {'tbm': 'isch', 'q': s.search}),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('See people’s photos'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
