/// A Nestiy account, as returned by `auth.php` (`public_user()` on the server). The same
/// accounts as the website and the Smart Office app.
class AppUser {
  AppUser({required this.id, required this.email, required this.name, required this.role, required this.plan, this.country = '', this.json = const {}});

  final int id;
  final String email;
  final String name;
  final String role;
  final Plan plan;

  /// ISO country code ("SG"); empty for older accounts.
  final String country;

  /// What the server sent, kept so the account can be shown when the phone is offline.
  final Map<String, dynamic> json;

  String get displayName => name.isNotEmpty ? name : email;
  String get initial => displayName.isEmpty ? '?' : String.fromCharCode(displayName.runes.first).toUpperCase();

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
    id: (j['id'] as num).toInt(),
    email: j['email'] as String? ?? '',
    name: j['name'] as String? ?? '',
    role: j['role'] as String? ?? 'user',
    plan: Plan.fromJson((j['plan'] as Map?)?.cast<String, dynamic>() ?? const {}),
    country: j['country'] as String? ?? '',
    json: j,
  );
}

/// Plan name, storage limit and usage (`plan_summary()` in the website's `api/plans.php`).
class Plan {
  Plan({required this.id, required this.name, required this.paid, required this.unlimited, required this.storageMb, required this.usedBytes, this.expiresAt});

  final String id;
  final String name;
  final bool paid;
  final bool unlimited;

  /// Storage for Travel Bags and Smart Office together; null = unlimited.
  final int? storageMb;
  final int usedBytes;

  /// When a paid plan ends (plans never renew by themselves); null for free and admin.
  final DateTime? expiresAt;

  bool get isFree => id == 'free';
  int? get storageLimitBytes => unlimited || storageMb == null ? null : storageMb! * 1024 * 1024;

  factory Plan.fromJson(Map<String, dynamic> j) {
    final limits = (j['limits'] as Map?)?.cast<String, dynamic>() ?? const {};
    final usage = (j['usage'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Plan(
      id: j['id'] as String? ?? 'free',
      name: j['name'] as String? ?? 'Free',
      paid: j['paid'] == true,
      unlimited: j['unlimited'] == true,
      storageMb: (limits['storageMb'] as num?)?.toInt(),
      usedBytes: (usage['bytes'] as num?)?.toInt() ?? 0,
      expiresAt: j['expiresAt'] is num ? DateTime.fromMillisecondsSinceEpoch((j['expiresAt'] as num).toInt()) : null,
    );
  }
}
