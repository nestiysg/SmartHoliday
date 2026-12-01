import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../api/api_client.dart';
import '../app/theme.dart';
import 'common.dart';

/// The one line every Nestiy app adds under a reached limit (owner's decision, 1 Dec 2026): plain
/// text, never a link or button, and no buying words (App Review 3.1.1 / 3.1.3(f), Google Play).
const limitNoticeAccountLine = 'Manage your account at nestiy.com';

/// Which account limit nestiy.com reported (`code: plan_limit`).
enum AccountLimit { tripPlans, storage, other }

/// My Holiday is the free companion of nestiy.com (App Review 3.1.3(f)): it never sells anything,
/// names plans or prices, or points anywhere to buy. Accounts still have usage limits, set by the
/// website; when one is reached the app only says which one, plus the plain-text line
/// [limitNoticeAccountLine]. The server's own message (which mentions plans) is never shown.
AccountLimit accountLimitOf(Map<String, dynamic>? data, {String endpoint = ''}) {
  if (data?['quota'] != null || endpoint == 'holiday') return AccountLimit.tripPlans;
  if (endpoint == 'bag' || '${data?['limit']}'.contains('storage')) return AccountLimit.storage;
  return AccountLimit.other;
}

/// The notice's title and message for a limit.
(String, String) limitNoticeText(AccountLimit limit) => switch (limit) {
  AccountLimit.tripPlans => ('That’s all for this month', 'Your account has reached this month’s limit for new trip plans.'),
  AccountLimit.storage => (
    'Your storage is full',
    'Your account has reached its storage limit. Remove documents you no longer need to make room.',
  ),
  AccountLimit.other => ('Your account has reached its limit', 'This can’t be added right now.'),
};

/// Shows the notice for [e] (a `plan_limit` refusal) as a sheet with Nestiy.
Future<void> showLimitNotice(ApiException e) {
  final (title, message) = limitNoticeText(e.limit ?? AccountLimit.other);
  return Get.bottomSheet(
    SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Nestiy(NestiyPose.thinking, size: 110),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: heading(20)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: body(14.5, color: AppColors.muted)),
            const SizedBox(height: 10),
            Text(limitNoticeAccountLine, textAlign: TextAlign.center, style: body(13.5, color: AppColors.muted, weight: FontWeight.w700)),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Get.back(), child: const Text('OK'))),
          ],
        ),
      ),
    ),
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    isScrollControlled: true,
  );
}
