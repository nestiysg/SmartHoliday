import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../globe/globe_painter.dart';
import '../../globe/share_icons.dart';
import '../../globe/world.dart';
import '../../offline/trip_repository.dart';
import '../../services/auth_service.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';

/// My travel globe: the website's cartoon 3D globe of the trips (countries visited in yellow,
/// planned ones in mint, landmark badges, flight arcs from home), "I went" for the visited trips,
/// and "Share my globe" with the same public picture link as the website.
class GlobeTab extends StatefulWidget {
  const GlobeTab({super.key});

  @override
  State<GlobeTab> createState() => _GlobeTabState();
}

class _GlobeTabState extends State<GlobeTab> with SingleTickerProviderStateMixin {
  final _repo = Get.find<TripRepository>();
  World? _world;
  late final Ticker _ticker;
  double _lon = 100, _lat = 15, _time = 0, _spin = 0;
  Duration _last = Duration.zero;
  bool _dragging = false, _centred = false, _sharing = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    World.load().then((w) {
      if (mounted) setState(() => _world = w);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // The globe turns slowly on its own and keeps some speed after a swipe, as on the website.
  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (_world == null) return;
    setState(() {
      _time += dt;
      if (!_dragging) {
        final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        _lon -= (still ? 0 : 4) * dt + _spin;
        _spin *= 0.94;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Obx(() {
        final trips = _repo.trips.toList();
        final world = _world;
        final data = world == null ? null : GlobeData.from(world, trips);
        if (data != null && !_centred) {
          _centred = true;
          final (lon, lat) = data.centre;
          _lon = lon;
          _lat = lat;
        }
        final visited = data?.countryList.where((c) => c.visited).toList() ?? [];
        final planned = data?.countryList.where((c) => !c.visited).toList() ?? [];
        final first = Get.find<AuthService>().user.value?.name.split(' ').first ?? '';
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data != null && data.mapped == 0 ? 'Your travel globe starts here' : first.isNotEmpty ? '$first’s travel memories' : 'Your travel memories', style: body(14, color: AppColors.muted)),
                  Text('My travel globe', style: heading(26)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SkyPanel(
              padding: EdgeInsets.zero,
              child: SizedBox(
                height: 340,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onPanStart: (_) => _dragging = true,
                        onPanUpdate: (d) {
                          _lon -= d.delta.dx * 0.4;
                          _lat = (_lat + d.delta.dy * 0.4).clamp(-60.0, 60.0);
                          _spin = d.delta.dx * 0.2;
                        },
                        onPanEnd: (_) => _dragging = false,
                        onPanCancel: () => _dragging = false,
                        child: Semantics(
                          label: 'A globe of your trips: ${visited.length} countries visited, ${planned.length} planned. Drag to spin it.',
                          child: world == null || data == null
                              ? const SizedBox.expand()
                              : CustomPaint(painter: GlobePainter(world: world, data: data, lon: _lon, lat: _lat, time: _time), size: Size.infinite),
                        ),
                      ),
                    ),
                    const Positioned(right: 0, bottom: 4, child: IgnorePointer(child: Nestiy(NestiyPose.flying, size: 96))),
                    Positioned(left: 14, bottom: 14, child: IgnorePointer(child: Tag('Drag to spin', color: AppColors.muted, background: AppColors.card))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [_legend(const Color(0xFFFFD166), 'Visited'), _legend(const Color(0xFFB9F0B4), 'Planned'), _legend(const Color(0xFF7ED687), 'Not yet')],
            ),
            if (data != null && data.mapped > 0) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _sharing ? null : () => _share(world!, data, first),
                icon: _sharing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.ios_share_rounded),
                label: Text(_sharing ? 'Making your picture…' : 'Share my globe'),
              ),
            ],
            const SizedBox(height: 12),
            // The three boxes are always the same size, whichever label wraps.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _stat('${visited.length}', 'countries visited'),
                  const SizedBox(width: 10),
                  _stat('${trips.length}', 'trips planned'),
                  const SizedBox(width: 10),
                  _stat('${data?.places.length ?? 0}', 'cities pinned'),
                ],
              ),
            ),
            if (visited.isNotEmpty || planned.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in visited) Tag(c.name, color: AppColors.accent, background: AppColors.peach, icon: Icons.check_rounded),
                  for (final c in planned) Tag(c.name, color: AppColors.skyText, background: AppColors.skyTint),
                ],
              ),
            ],
            const SizedBox(height: 16),
            if (trips.isEmpty) const NestiyMessage(pose: NestiyPose.sleeping, title: 'Your globe is waiting', text: 'Every trip you plan is pinned here. Tap “I went” after your holiday to turn it into a memory map — then share it.'),
            for (final t in trips) _trip(t),
          ],
        );
      }),
    );
  }

  Widget _trip(TripSummary t) => Padding(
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
  );

  /// Makes the 1200 × 630 picture, gets its public link from the website (share_map, the same as
  /// "Share my globe" on nestiy.com) and offers the phone's share sheet.
  Future<void> _share(World world, GlobeData data, String first) async {
    setState(() => _sharing = true);
    Uint8List? png;
    String? url, problem;
    try {
      png = await globePicture(world, data, title: first.isNotEmpty ? '$first’s travel memories' : 'My travel memories');
      url = await _repo.shareGlobe(png, trips: data.mapped, countries: data.countryCount, cities: data.places.length, visited: data.visited);
    } on TripException catch (e) {
      problem = e.offline ? 'You’re offline, so there’s no public link yet. You can still share the picture.' : 'The public link could not be made (${e.message}). You can still share the picture.';
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
    if (png == null || !mounted) return;
    final text = 'My travel memories: ${data.mapped} trip${data.mapped == 1 ? '' : 's'}, ${data.countryCount} countr${data.countryCount == 1 ? 'y' : 'ies'} — planned with Nestiy Smart Holiday';
    await Get.bottomSheet(
      _ShareSheet(png: png, url: url, problem: problem, text: text, repo: _repo),
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    );
  }

  Widget _legend(Color c, String label) => Row(
    mainAxisSize: MainAxisSize.min,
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

/// The picture, its public link, and the same ways to share it as the website: WhatsApp,
/// Facebook, Instagram, X, LinkedIn, Telegram, email, the phone's share menu and saving it.
class _ShareSheet extends StatelessWidget {
  const _ShareSheet({required this.png, required this.url, required this.problem, required this.text, required this.repo});
  final Uint8List png;
  final String? url, problem;
  final String text;
  final TripRepository repo;

  Future<XFile> _file() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/my-travel-map.png');
    await f.writeAsBytes(png, flush: true);
    return XFile(f.path, mimeType: 'image/png');
  }

  /// The phone's share menu with the picture (and the link when there is one).
  Future<void> _shareMenu({bool withText = true}) async =>
      SharePlus.instance.share(ShareParams(text: withText ? (url == null ? text : '$text $url') : null, files: [await _file()]));

  /// A share page (Facebook, LinkedIn, X…) in a browser view inside the app, as the website opens
  /// it: the post is ready with the link and its picture, so the traveller only taps Post. (Opened
  /// "in the app", these links would just show the app's home screen: the apps drop the post.)
  Future<void> _web(String link) async {
    if (await launchUrl(Uri.parse(link), mode: LaunchMode.inAppBrowserView)) return;
    if (!await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication)) showMessage('That page couldn’t be opened.', error: true);
  }

  /// An app's own "compose" link (it fills in the post), else its share page in the browser.
  Future<void> _app(String appLink, String webLink) async {
    try {
      if (await launchUrl(Uri.parse(appLink), mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // the app isn't on this phone
    }
    await _web(webLink);
  }

  /// WhatsApp and email take the whole message in their own link.
  Future<void> _open(String link) async {
    if (!await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication)) showMessage('That app couldn’t be opened.', error: true);
  }

  /// Instagram takes no text or link from other apps. On iPhone the picture is saved to Photos and
  /// Instagram opens its new-post screen with it (ios/Runner/AppDelegate.swift); the caption is
  /// copied, to paste. Elsewhere the picture goes to the share menu.
  Future<void> _instagram() async {
    if (!await _pasteFirst('Instagram')) return;
    if (Platform.isIOS) {
      String? r;
      try {
        r = await const MethodChannel('nestiy/instagram').invokeMethod<String>('shareToFeed', {'png': png});
      } catch (_) {
        r = null;
      }
      switch (r) {
        case 'opened':
          return;
        case 'not_installed':
          showMessage('Instagram isn’t on this phone. Share the picture another way.', error: true);
        case 'no_permission':
          showMessage('Allow Smart Holiday to add photos (Settings > Smart Holiday > Photos) to post on Instagram.', error: true);
          return;
      }
    }
    await _shareMenu(withText: false);
  }

  String get _post => url == null ? text : '$text $url';

  /// Instagram and Facebook don't let any app or website fill in a post's text (their rules), so
  /// the text is copied first and the traveller pastes it. Returns false if they cancel.
  Future<bool> _pasteFirst(String app) async {
    await Clipboard.setData(ClipboardData(text: _post));
    final go = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Your post text is copied'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$app doesn’t let other apps fill in the text. When the post opens, tap the text box and choose Paste.', style: body(14)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
              child: Text(_post, style: body(13, color: AppColors.muted)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 44)), onPressed: () => Get.back(result: true), child: Text('Open $app')),
        ],
      ),
    );
    return go == true;
  }

  @override
  Widget build(BuildContext context) {
    final e = Uri.encodeComponent, u = url == null ? '' : e(url!);
    final tiles = <(String, String, String, Color, Future<void> Function())>[
      if (url != null) ...[
        ('whatsapp', 'WhatsApp', 'Chats & status', const Color(0xFF25D366), () => _open('https://wa.me/?text=${e('$text $url')}')),
        ('facebook', 'Facebook', 'Post to your feed', const Color(0xFF1877F2), () async {
          if (await _pasteFirst('Facebook')) await _web('https://www.facebook.com/sharer/sharer.php?u=$u');
        }),
      ],
      // Instagram has no share link: the picture goes to the share menu, where Instagram is.
      ('instagram', 'Instagram', 'Story or post', const Color(0xFFE1306C), _instagram),
      if (url != null) ...[
        ('x', 'X', 'Post on X', const Color(0xFF111111), () => _app('twitter://post?message=${e('$text $url')}', 'https://twitter.com/intent/tweet?text=${e(text)}&url=$u')),
        ('linkedin', 'LinkedIn', 'Your network', const Color(0xFF0A66C2), () => _web('https://www.linkedin.com/feed/?shareActive=true&text=${e(_post)}')),
        ('telegram', 'Telegram', 'Send to chats', const Color(0xFF229ED9), () => _app('tg://msg?text=${e(_post)}', 'https://t.me/share/url?url=$u&text=${e(text)}')),
        ('email', 'Email', 'Send the link', const Color(0xFFEA4335), () => _open('mailto:?subject=${e('My travel memories')}&body=${e('$text\n\n$url')}')),
      ],
      ('share', 'More apps', 'Your phone’s share menu', const Color(0xFFC2504A), _shareMenu),
      ('download', 'Save picture', 'To Photos or Files', const Color(0xFFE0A23E), () => _shareMenu(withText: false)),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share my globe', style: heading(20)),
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(png, semanticLabel: 'Your travel globe picture')),
            const SizedBox(height: 12),
            if (problem != null) Text(problem!, style: body(13, color: AppColors.danger)),
            if (url != null) ...[
              Text('Anyone with the link sees this picture (no names, dates or plans).', style: body(13, color: AppColors.muted)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    Expanded(child: Text(url!, style: body(13), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    TextButton(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: url!));
                        showMessage('Link copied.');
                      },
                      child: const Text('Copy link'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
              children: [for (final (kind, label, sub, color, onTap) in tiles) _ShareTile(kind: kind, label: label, sub: sub, color: color, onTap: onTap)],
            ),
            if (url != null)
              TextButton(
                onPressed: () async {
                  try {
                    await repo.unshareGlobe();
                    Get.back();
                    showMessage('Your globe isn’t shared any more.');
                  } on TripException catch (e) {
                    showMessage(e.message, error: true);
                  }
                },
                child: Text('Stop sharing', style: TextStyle(color: AppColors.danger)),
              ),
          ],
        ),
      ),
    );
  }
}

/// One way to share: the brand's mark on its coloured tile, as on the website.
class _ShareTile extends StatelessWidget {
  const _ShareTile({required this.kind, required this.label, required this.sub, required this.color, required this.onTap});
  final String kind, label, sub;
  final Color color;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.soft,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(13),
                gradient: kind == 'instagram'
                    ? const RadialGradient(center: Alignment(-0.4, 1.14), radius: 1.3, colors: [Color(0xFFFDF497), Color(0xFFFDF497), Color(0xFFFD5949), Color(0xFFD6249F), Color(0xFF285AEB)], stops: [0, 0.05, 0.45, 0.6, 0.9])
                    : null,
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              alignment: Alignment.center,
              child: SvgPicture.string(shareIcons[kind]!, width: 22, height: 22),
            ),
            const SizedBox(height: 6),
            Text(label, style: body(13, weight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(sub, style: body(10.5, color: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    ),
  );
}
