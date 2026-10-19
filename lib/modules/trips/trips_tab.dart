import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';
import '../../widgets/offline_toggle.dart';
import '../plan/plan_form_page.dart';
import 'trip_page.dart';

/// "My trips": every trip on the account, each with its offline / online switch on top.
class TripsTab extends StatefulWidget {
  const TripsTab({super.key});

  @override
  State<TripsTab> createState() => _TripsTabState();
}

class _TripsTabState extends State<TripsTab> {
  final _repo = Get.find<TripRepository>();
  bool _loading = false;
  String? _error;

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _repo.loadTrips();
    } on TripException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _reload,
        child: Obx(() {
          final trips = _repo.trips.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          final kept = _repo.offline.length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: Text('My trips', style: heading(26))),
                    if (kept > 0) Tag('$kept offline · ${formatBytes(_repo.offlineBytes)}', color: AppColors.mintText, background: AppColors.mint, icon: Icons.offline_pin_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text('Turn a trip offline to keep its plan, checklist and Travel Bag on this phone.', style: body(13.5, color: AppColors.muted)),
              ),
              const SizedBox(height: 16),
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: body(14, color: AppColors.danger))),
              if (trips.isEmpty && _loading) const SizedBox(height: 360, child: NestiyMessage(pose: NestiyPose.thinking, title: 'Nestiy is fetching your trips…')),
              if (trips.isEmpty && !_loading)
                SizedBox(
                  height: 420,
                  child: NestiyMessage(
                    pose: NestiyPose.sleeping,
                    title: 'No trips yet',
                    text: 'Tell Nestiy a little about your holiday and get the whole plan.',
                    action: 'Plan a trip',
                    onAction: () => Get.to(() => const PlanFormPage()),
                  ),
                ),
              for (final t in trips) Padding(padding: const EdgeInsets.only(bottom: 12), child: TripCard(trip: t)),
            ],
          );
        }),
      ),
    );
  }
}

/// A trip in the list. The offline / online button sits on top, as asked for each trip.
class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.trip});
  final TripSummary trip;

  @override
  Widget build(BuildContext context) {
    final repo = Get.find<TripRepository>();
    final start = trip.start;
    final dates = start == null
        ? 'Any dates'
        : trip.days != null
        ? '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM yyyy').format(start.add(Duration(days: trip.days! - 1)))}'
        : DateFormat('d MMM yyyy').format(start);
    return Obx(() {
      final offline = repo.isOffline(trip.id);
      final reachable = offline || repo.online.value;
      return Opacity(
        opacity: reachable ? 1 : 0.55,
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          onTap: () => Get.to(() => TripPage(tripId: trip.id, title: trip.title)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OfflineToggle(tripId: trip.id, title: trip.title, compact: true),
                  const Spacer(),
                  if (trip.visited) Tag('Visited', color: AppColors.accent, background: AppColors.peach, icon: Icons.check_rounded),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  IconTile(Icons.flight_takeoff_rounded, color: AppColors.chimney, background: AppColors.skyTint, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(trip.title, style: heading(17), maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 3),
                        Text(dates, style: body(13, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (trip.total != null) Tag('${trip.currency} ${NumberFormat.decimalPattern().format(trip.total)}', color: AppColors.accent, background: AppColors.peach),
                  if (trip.days != null) Tag('${trip.days} days', color: AppColors.skyText, background: AppColors.skyTint),
                  Tag(trip.bagItems == 0 ? 'Travel Bag empty' : 'Travel Bag · ${trip.bagItems}', color: AppColors.lavenderText, background: AppColors.lavender, icon: Icons.luggage_outlined),
                  if (!reachable) Tag('Needs internet', color: AppColors.muted, background: AppColors.soft, icon: Icons.wifi_off_rounded),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}
