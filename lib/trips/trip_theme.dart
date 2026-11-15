import 'package:flutter/material.dart';

/// Trip themes (website 90): every part of the plan fits the one chosen. The ids are the
/// website's (HOLIDAY_THEMES in api/holiday_ai.php).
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
}
