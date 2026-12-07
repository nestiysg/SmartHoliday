import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../festival/festival.dart';
import '../../offline/trip_repository.dart';
import '../../services/auth_service.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';
import '../../widgets/glass.dart';
import '../plan/plan_form_page.dart';
import '../trips/trip_page.dart';
import 'home_shell.dart';

/// Home: the next trip, "plan in one sentence" and trip ideas.
class ExploreTab extends StatelessWidget {
  const ExploreTab({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Get.find<TripRepository>();
    final auth = Get.find<AuthService>();
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => repo.loadTrips().catchError((_) {}),
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 18, 20, GlassTabBar.room(context) + 8),
          children: [
            TabHeader(
              'My Holiday',
              trailing: Obx(() {
                final u = auth.user.value;
                return GestureDetector(
                  onTap: () => HomeShell.of(context)?.showTab(4),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.mint,
                    child: Text(u?.initial ?? '?', style: heading(17, color: AppColors.mintText)),
                  ),
                );
              }),
            ),
            const SizedBox(height: 14),
            // The greeting card with Nestiy, as on My Wallet's home.
            AppCard(
              color: AppColors.sky,
              shadow: false,
              padding: const EdgeInsets.fromLTRB(10, 12, 16, 12),
              child: Row(
                children: [
                  const Nestiy(NestiyPose.hello, size: 72),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Obx(
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${_greeting()}${auth.user.value?.name.isNotEmpty == true ? ', ${auth.user.value!.name.split(' ').first}' : ''}!', style: heading(18)),
                          const SizedBox(height: 2),
                          Text('Where to next? Tell me in one sentence and I’ll plan the whole trip.', style: body(13.5, color: AppColors.muted, weight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(999),
              elevation: 0,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => Get.to(() => const PlanFormPage()),
                child: Container(
                  height: 58,
                  padding: const EdgeInsets.only(left: 20, right: 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), boxShadow: cardShadow()),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: AppColors.ink),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Ask Nestiy or search a place', style: body(16, color: AppColors.muted))),
                      CircleAvatar(radius: 21, backgroundColor: AppColors.skyTint, child: const Nestiy(NestiyPose.front, size: 40)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (Get.isRegistered<FestivalService>())
              Obx(() {
                final look = Get.find<FestivalService>().look.value;
                return look == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 16), child: _FestivalCard(look: look));
              }),
            Obx(() {
              final next = _nextTrip(repo.trips);
              if (next == null) return const SizedBox.shrink();
              return Padding(padding: const EdgeInsets.only(bottom: 16), child: _NextTripCard(trip: next));
            }),
            AppCard(
              color: AppColors.skyTint,
              shadow: false,
              radius: 28,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Nestiy(NestiyPose.talking, size: 78),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Plan a whole trip in one sentence', style: heading(16)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final p in PlanPreset.examples)
                              ActionChip(
                                label: Text(p.label, style: body(13)),
                                backgroundColor: AppColors.card,
                                side: BorderSide.none,
                                shape: const StadiumBorder(),
                                onPressed: () => Get.to(() => PlanFormPage(preset: p)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Ideas for your next trip', style: heading(21)),
            const SizedBox(height: 12),
            SizedBox(
              height: 172,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _Idea('Japan in autumn', NestiyPose.flying, AppColors.skyTint, Icons.landscape_rounded, const PlanPreset(label: 'Japan', destinations: 'Japan')),
                  _Idea('Bali escape', NestiyPose.hello, AppColors.peach, Icons.beach_access_rounded, const PlanPreset(label: 'Bali', destinations: 'Bali', travelClass: 'Luxury', days: 5)),
                  _Idea('Europe with kids', NestiyPose.celebrate, AppColors.lavender, Icons.castle_rounded, PlanPreset.examples[3]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening';
  }

  static TripSummary? _nextTrip(List<TripSummary> trips) {
    final today = DateUtils.dateOnly(DateTime.now());
    final upcoming = trips.where((t) => t.start != null && !t.start!.isBefore(today)).toList()..sort((a, b) => a.start!.compareTo(b.start!));
    return upcoming.firstOrNull;
  }
}

class _NextTripCard extends StatelessWidget {
  const _NextTripCard({required this.trip});
  final TripSummary trip;

  @override
  Widget build(BuildContext context) {
    final start = trip.start!;
    final daysLeft = DateUtils.dateOnly(start).difference(DateUtils.dateOnly(DateTime.now())).inDays;
    final end = trip.days != null ? start.add(Duration(days: trip.days! - 1)) : null;
    final when = end == null ? DateFormat('d MMM').format(start) : '${DateFormat('d').format(start)}–${DateFormat('d MMM').format(end)}';
    final people = (asNum(trip.inputs['adults'])?.toInt() ?? 0) + (asNum(trip.inputs['children'])?.toInt() ?? 0);
    return AppCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      onTap: () => Get.to(() => TripPage(tripId: trip.id, title: trip.title)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('View your ${trip.destinations.isNotEmpty ? trip.destinations.join(' & ') : trip.title} trip', style: heading(19)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Flexible(child: Text('$when${people > 0 ? ' · $people traveller${people == 1 ? '' : 's'}' : ''}', style: body(14, color: AppColors.muted))),
                    Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                  ],
                ),
              ],
            ),
          ),
          _CalendarBadge(days: daysLeft),
        ],
      ),
    );
  }
}

/// The "IN 19 DAYS" calendar, like the design.
class _CalendarBadge extends StatelessWidget {
  const _CalendarBadge({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: days == 0 ? 'Today' : 'In $days days',
      excludeSemantics: true,
      child: SizedBox(
        width: 84,
        height: 88,
        child: Stack(
          children: [
            Positioned.fill(
              top: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.roof,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [BoxShadow(color: Color(0x40C9615C), blurRadius: 12, offset: Offset(0, 6))],
                ),
              ),
            ),
            Positioned(
              left: 6,
              right: 6,
              top: 14,
              bottom: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: days == 0
                      ? [Text('TODAY', style: heading(15, color: const Color(0xFFD45F57)))]
                      : [
                          Text('IN', style: body(10, color: const Color(0xFF5B6280), weight: FontWeight.w900)),
                          Text('$days', style: heading(days > 99 ? 24 : 32, color: const Color(0xFFD45F57))),
                          Text(days == 1 ? 'DAY' : 'DAYS', style: body(10, color: const Color(0xFF5B6280), weight: FontWeight.w900)),
                        ],
                ),
              ),
            ),
            for (final left in [22.0, 54.0])
              Positioned(
                left: left,
                top: 0,
                child: Container(width: 8, height: 20, decoration: BoxDecoration(color: AppColors.chimney, borderRadius: BorderRadius.circular(4))),
              ),
          ],
        ),
      ),
    );
  }
}

class _Idea extends StatelessWidget {
  const _Idea(this.title, this.pose, this.color, this.icon, this.preset);
  final String title;
  final NestiyPose pose;
  final Color color;
  final IconData icon;
  final PlanPreset preset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Get.to(() => PlanFormPage(preset: preset)),
        child: SizedBox(
          width: 150,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 128,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(22)),
                child: Stack(
                  children: [
                    Positioned(left: 12, top: 12, child: Icon(icon, size: 34, color: AppColors.skyText.withValues(alpha: 0.55))),
                    Positioned(right: -6, bottom: -6, child: Nestiy(pose, size: 104)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(title, style: heading(15, weight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nestiy dressed for a festival of the person's country, with its greeting (as on the website).
class _FestivalCard extends StatelessWidget {
  const _FestivalCard({required this.look});
  final FestivalLook look;

  @override
  Widget build(BuildContext context) => AppCard(
    color: AppColors.peach,
    shadow: false,
    radius: 28,
    padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(look.greeting, style: heading(20)),
              const SizedBox(height: 4),
              Text('Nestiy dressed up for the festival. Planning a trip for the holidays?', style: body(13.5, color: AppColors.muted, weight: FontWeight.w700)),
            ],
          ),
        ),
        Image.asset(look.asset, width: 104, height: 104, semanticLabel: 'Nestiy in festival clothes', errorBuilder: (_, _, _) => const Nestiy(NestiyPose.celebrate, size: 104)),
      ],
    ),
  );
}
