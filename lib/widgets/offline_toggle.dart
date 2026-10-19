import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';
import '../offline/trip_repository.dart';
import '../trips/models.dart';
import 'common.dart';

/// Turns a trip offline (everything downloaded to the phone) or online (kept on the Nestiy
/// website only, and the phone's space given back).
Future<void> toggleOffline(int tripId, String title) async {
  final repo = Get.find<TripRepository>();
  if (repo.busy.containsKey(tripId)) return;
  if (!repo.isOffline(tripId)) {
    try {
      await repo.makeOffline(tripId);
      showMessage('“$title” is on your phone now. It works with no internet.');
    } on TripException catch (e) {
      showMessage(e.offline ? 'Connect to the internet to download this trip.' : e.message, error: true);
    }
    return;
  }
  final size = formatBytes(repo.offline[tripId]?.bytes ?? 0);
  final waiting = repo.pendingFor(tripId);
  final ok = await confirmDialog(
    'Keep this trip online only?',
    '“$title” stays saved on nestiy.com. ${waiting > 0 ? 'Your $waiting change${waiting == 1 ? '' : 's'} made offline will be sent first, then ' : 'Then '}'
        'its $size on this phone is removed, and you’ll need internet to open it.',
    confirm: 'Remove from phone',
    danger: false,
  );
  if (!ok) return;
  try {
    await repo.makeOnline(tripId);
    showMessage('“$title” is online only now. $size freed on your phone.');
  } on TripException catch (e) {
    showMessage(e.message, error: true);
  }
}

/// The offline / online switch at the top of each trip.
///
/// [compact] is the small pill on a "My trips" card; the full one sits on the trip's page.
class OfflineToggle extends StatelessWidget {
  const OfflineToggle({super.key, required this.tripId, required this.title, this.compact = false});
  final int tripId;
  final String title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final repo = Get.find<TripRepository>();
    return Obx(() {
      final kept = repo.offline[tripId];
      final progress = repo.busy[tripId];
      final waiting = repo.pending[tripId] ?? 0;
      return compact ? _pill(kept, progress, waiting) : _card(kept, progress, waiting, repo.online.value);
    });
  }

  Widget _pill(OfflineInfo? kept, double? progress, int waiting) {
    final on = kept != null;
    final label = progress != null
        ? (on ? 'Removing…' : 'Downloading ${(progress * 100).round()}%')
        : on
        ? (waiting > 0 ? 'Offline · $waiting to sync' : 'Offline')
        : 'Online';
    return Semantics(
      button: true,
      toggled: on,
      label: on ? 'Available offline. Tap to keep online only.' : 'Online only. Tap to make available offline.',
      excludeSemantics: true,
      child: Material(
        color: on ? AppColors.mint : AppColors.soft,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => toggleOffline(tripId, title),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (progress != null)
                    SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2.2, value: progress > 0 ? progress : null, color: AppColors.mintText))
                  else
                    Icon(on ? Icons.offline_pin_rounded : Icons.cloud_outlined, size: 17, color: on ? AppColors.mintText : AppColors.muted),
                  const SizedBox(width: 6),
                  Text(label, style: body(13, color: on ? AppColors.mintText : AppColors.ink, weight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(OfflineInfo? kept, double? progress, int waiting, bool online) {
    final on = kept != null;
    final String sub;
    if (progress != null) {
      sub = on ? 'Sending changes and removing the phone’s copy…' : 'Downloading the plan, checklist and Travel Bag… ${(progress * 100).round()}%';
    } else if (on) {
      final when = DateFormat('d MMM, HH:mm').format(kept.savedAt);
      sub = waiting > 0
          ? '${formatBytes(kept.bytes)} on this phone · $waiting change${waiting == 1 ? '' : 's'} will sync ${online ? 'now' : 'when you’re online'}'
          : '${formatBytes(kept.bytes)} on this phone · updated $when';
    } else {
      sub = 'Saved on nestiy.com. Make it offline to use it with no internet.';
    }
    return Material(
      color: on ? AppColors.mint : AppColors.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => toggleOffline(tripId, title),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              Icon(on ? Icons.offline_pin_rounded : Icons.cloud_outlined, color: on ? AppColors.mintText : AppColors.chimney, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(on ? 'Available offline' : 'Online', style: heading(16, color: on ? AppColors.mintText : AppColors.ink)),
                    const SizedBox(height: 2),
                    Text(sub, style: body(12.5, color: on ? AppColors.mintText : AppColors.muted)),
                    if (progress != null) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: progress > 0 ? progress : null, minHeight: 6, borderRadius: BorderRadius.circular(4), color: AppColors.mintText),
                    ],
                  ],
                ),
              ),
              Switch(value: on, onChanged: progress != null ? null : (_) => toggleOffline(tripId, title)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A thin banner when the phone is offline.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Get.find<TripRepository>();
    return Obx(() {
      if (repo.online.value) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        color: AppColors.notice,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded, size: 18, color: AppColors.ink),
            const SizedBox(width: 8),
            Expanded(child: Text('You’re offline. Trips kept on this phone still work.', style: body(13))),
          ],
        ),
      );
    });
  }
}
