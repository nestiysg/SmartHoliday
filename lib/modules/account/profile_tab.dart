import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../app/config.dart';
import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../services/auth_service.dart';
import '../../services/store_service.dart';
import '../../services/theme_controller.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';
import '../../widgets/offline_toggle.dart';
import 'upgrade_page.dart';

/// Account, sync, trips kept on the phone, theme, sign out.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthService>();
    final repo = Get.find<TripRepository>();
    final theme = Get.find<ThemeController>();
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('Profile', style: heading(26))),
          const SizedBox(height: 14),
          Obx(() {
            final u = auth.user.value;
            if (u == null) return const SizedBox.shrink();
            return AppCard(
              child: Row(
                children: [
                  CircleAvatar(radius: 30, backgroundColor: AppColors.peach, child: Text(u.initial, style: heading(24, color: AppColors.accent))),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(u.displayName, style: heading(18), overflow: TextOverflow.ellipsis),
                        if (u.name.isNotEmpty) Text(u.email, style: body(13, color: AppColors.muted), overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(99)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SvgPicture.asset('assets/images/logo.svg', height: 18),
                              const SizedBox(width: 6),
                              // Long plan names ("Admin (no limits)") wrap instead of running off the card.
                              Flexible(child: Text('Nestiy account · ${u.plan.name}${u.plan.name.toLowerCase().contains('plan') ? '' : ' plan'}', style: body(12, weight: FontWeight.w800))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          Obx(() {
            final plan = auth.user.value?.plan;
            if (plan == null || plan.unlimited || !StoreService.supported) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppCard(
                color: AppColors.peach,
                shadow: false,
                onTap: () => Get.to(() => const UpgradePage()),
                child: Row(
                  children: [
                    const Nestiy(NestiyPose.idea, size: 56),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(plan.paid ? 'Extend Pro' : 'Get Nestiy Pro', style: heading(16, color: AppColors.accent)),
                          Text(
                            plan.paid && plan.expiresAt != null
                                ? '${plan.name} until ${DateFormat('d MMM y').format(plan.expiresAt!)}'
                                : 'Unlimited trip plans and more storage',
                            style: body(13, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.accent),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Obx(() {
            final waiting = repo.pending.values.fold(0, (a, b) => a + b);
            final online = repo.online.value;
            final ok = online && waiting == 0;
            return AppCard(
              color: ok ? AppColors.mint : AppColors.notice,
              shadow: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(ok ? Icons.cloud_done_outlined : (online ? Icons.cloud_sync_outlined : Icons.cloud_off_outlined), color: ok ? AppColors.mintText : AppColors.ink, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ok ? 'All synced with nestiy.com' : online ? 'Sending $waiting change${waiting == 1 ? '' : 's'}…' : 'Offline · $waiting change${waiting == 1 ? '' : 's'} waiting',
                              style: heading(16, color: ok ? AppColors.mintText : AppColors.ink),
                            ),
                            Text('Trips, checklists and Travel Bags are the same in the app and on the website.', style: body(12.5, color: ok ? AppColors.mintText : AppColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri.parse(AppConfig.webHolidayUrl), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Continue on nestiy.com'),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 18),
          _section('TRIPS ON THIS PHONE'),
          Obx(() {
            final kept = repo.offline.entries.toList()..sort((a, b) => b.value.savedAt.compareTo(a.value.savedAt));
            if (kept.isEmpty) {
              return AppCard(
                shadow: false,
                child: Text('None yet. Turn a trip offline (the switch on top of each trip) to keep its plan, checklist and Travel Bag on this phone.', style: body(13.5, color: AppColors.muted)),
              );
            }
            return AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final e in kept) _keptRow(repo, e.key, e.value),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(child: Text('Space used on this phone', style: body(14, color: AppColors.muted))),
                        Text(formatBytes(repo.offlineBytes), style: heading(15)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 18),
          _section('APPEARANCE'),
          Obx(() {
            final choice = theme.choice.value;
            return SegmentedButton<ThemeChoice>(
              segments: const [
                ButtonSegment(value: ThemeChoice.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                ButtonSegment(value: ThemeChoice.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                ButtonSegment(value: ThemeChoice.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('Auto')),
              ],
              selected: {choice},
              onSelectionChanged: (s) => theme.set(s.first),
              showSelectedIcon: false,
            );
          }),
          const SizedBox(height: 18),
          _section('ACCOUNT'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy policy'), onTap: () => launchUrl(Uri.parse(AppConfig.privacyUrl))),
                ListTile(leading: const Icon(Icons.description_outlined), title: const Text('Terms of use'), onTap: () => launchUrl(Uri.parse(AppConfig.termsUrl))),
                ListTile(leading: const Icon(Icons.logout_rounded), title: const Text('Sign out'), onTap: () => _signOut(auth, repo)),
                ListTile(leading: Icon(Icons.delete_forever_outlined, color: AppColors.danger), title: Text('Delete account', style: TextStyle(color: AppColors.danger)), onTap: () => _deleteAccount(auth)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(t, style: body(13, color: AppColors.muted, weight: FontWeight.w900)));

  Widget _keptRow(TripRepository repo, int id, OfflineInfo info) {
    final title = repo.trips.where((t) => t.id == id).firstOrNull?.title ?? 'Trip';
    final waiting = repo.pendingFor(id);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.offline_pin_rounded, color: AppColors.mintText),
      title: Text(title, style: body(15, weight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${formatBytes(info.bytes)} · ${waiting > 0 ? '$waiting to sync' : 'updated ${DateFormat('d MMM').format(info.savedAt)}'}', style: body(12.5, color: AppColors.muted)),
      trailing: TextButton(onPressed: () => toggleOffline(id, title), child: const Text('Remove')),
    );
  }

  Future<void> _signOut(AuthService auth, TripRepository repo) async {
    final waiting = repo.pending.values.fold(0, (a, b) => a + b);
    final kept = repo.offline.length;
    final ok = await confirmDialog(
      'Sign out?',
      waiting > 0
          ? 'You have $waiting change${waiting == 1 ? '' : 's'} made offline that aren’t on nestiy.com yet. Signing out removes them and every trip kept on this phone.'
          : kept > 0
          ? 'The $kept trip${kept == 1 ? '' : 's'} kept on this phone will be removed. They stay saved on nestiy.com.'
          : 'You can sign in again any time.',
      confirm: 'Sign out',
      danger: waiting > 0,
    );
    if (ok) await auth.logout();
  }

  Future<void> _deleteAccount(AuthService auth) async {
    final ok = await confirmDialog(
      'Delete your account?',
      'Your Nestiy account and everything in it (trips, Travel Bags, Smart Office work) will be deleted for good, on the website too.',
      confirm: 'Continue',
    );
    if (!ok) return;
    final password = await textInputDialog('Confirm with your password', label: 'Password (leave empty if you sign in with Google or Apple)', action: 'Delete account');
    if (password == null) return;
    try {
      await busy(() => auth.deleteAccount(password: password), label: 'Deleting…');
    } on ApiException catch (e) {
      showMessage(e.message, error: true);
    }
  }
}
