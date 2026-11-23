import 'package:flutter/material.dart';

/// Trip themes (website 90): every part of the plan fits the one chosen. The ids are the
/// website's (HOLIDAY_THEMES in api/holiday_ai.php). Since website 112 a theme can also be the
/// traveller's own words ("street food and night markets"), which Nestiy designs the trip around.
enum TripTheme {
  family('family', 'Family with kids', Icons.family_restroom_rounded),
  bachelor('bachelor', 'Bachelor', Icons.nightlife_rounded),
  solo('solo', 'Solo', Icons.person_rounded),
  adventure('adventure', 'Adventure', Icons.kayaking_rounded),
  playful('playful', 'Playful', Icons.attractions_rounded),
  scenery('scenery', 'Scenery', Icons.landscape_rounded),
  hiking('hiking', 'Hiking', Icons.hiking_rounded),
  culture('culture', 'Culture', Icons.account_balance_rounded),
  relax('relax', 'Relax', Icons.spa_rounded);

  const TripTheme(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;

  static TripTheme? of(Object? id) => TripTheme.values.where((t) => t.id == id).firstOrNull;

  /// What people see for a trip's theme: a preset's label, or the traveller's own words (website
  /// 112), or '' for none.
  static String labelOf(Object? theme) => of(theme)?.label ?? (theme is String ? theme.trim() : '');

  /// The longest theme in your own words the website takes.
  static const ownMaxLength = 80;
}
