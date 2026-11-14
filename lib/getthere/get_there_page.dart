import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/theme.dart';
import '../globe/world.dart' show km;
import '../trips/models.dart';
import '../widgets/common.dart';
import 'get_there_service.dart';
import 'route_options.dart';

/// A place the traveller wants to get to.
class Destination {
  const Destination(this.name, {this.city = '', this.country = '', this.lat, this.lng, this.kind = ''});
  final String name, city, country;
  final double? lat, lng;

  /// What it is ("Where you stay", "Food"…), shown under the name.
  final String kind;

  /// How Google Maps is asked for it: name, city and country.
  String get query => [name, city, country].where((s) => s.trim().isNotEmpty).toSet().join(', ');
}

/// The places of a trip, for "Get there": where they stay, places to see and eat, the cities.
List<Destination> tripDestinations(PlanView p) {
  final countryOf = <String, String>{
    for (final pl in asMaps(p.json['places'])) asText(pl['name']).toLowerCase(): asText(pl['country']),
  };
  String country(String city) => countryOf[city.toLowerCase()] ?? (countryOf.length == 1 ? countryOf.values.first : '');
  final out = <Destination>[];
  final seen = <String>{};
  void add(Destination d) {
    if (d.name.trim().isNotEmpty && seen.add(d.query.toLowerCase())) out.add(d);
  }

  for (final h in p.hotels) {
    final city = asText(h['city']);
    add(Destination(asText(h['name']), city: city, country: country(city), kind: 'Where you stay'));
  }
  for (final x in p.extraDestinations) {
    add(Destination(asText(x['name']), country: countryOf.length == 1 ? countryOf.values.first : '', kind: 'Place to see'));
  }
  for (final e in asMaps(p.json['events'])) {
    final city = asText(e['city']);
    add(Destination(asText(e['name']), city: city, country: country(city), kind: 'Event'));
  }
  for (final f in asMaps(p.food['places'])) {
    final city = asText(f['city']);
    add(Destination(asText(f['name']), city: city, country: country(city), kind: asText(f['type']).isEmpty ? 'Food' : asText(f['type'])));
  }
  for (final pl in asMaps(p.json['places'])) {
    add(
      Destination(
        asText(pl['name']),
        country: asText(pl['country']),
        lat: asNum(pl['lat'])?.toDouble(),
        lng: asNum(pl['lng'])?.toDouble(),
        kind: 'City centre',
      ),
    );
  }
  return out;
}

/// "Get there": search a place, or pick one from the trip, and see the ways to get there.
class GetTherePage extends StatefulWidget {
  const GetTherePage({super.key, required this.plan, this.title = ''});
  final PlanView plan;
  final String title;

  @override
  State<GetTherePage> createState() => _GetTherePageState();
}

class _GetTherePageState extends State<GetTherePage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _go() {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    showGetThere(Destination(q, kind: 'Your search'), widget.plan);
  }

  @override
  Widget build(BuildContext context) {
    final places = tripDestinations(widget.plan);
    final groups = <String, List<Destination>>{};
    for (final d in places) {
      groups.putIfAbsent(d.kind == 'Where you stay' || d.kind == 'City centre' || d.kind == 'Event' || d.kind == 'Place to see' ? d.kind : 'Food', () => []).add(d);
    }
    const order = ['Where you stay', 'Place to see', 'Event', 'Food', 'City centre'];
    const headings = {'Where you stay': 'Where you stay', 'Place to see': 'Places to see', 'Event': 'Events', 'Food': 'Food', 'City centre': 'Cities'};
    return Scaffold(
      appBar: AppBar(title: const Text('Get there')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Nestiy(NestiyPose.travel, size: 76),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Where do you want to go? Nestiy shows how to get there from where you are: on foot, by public transport or by taxi.', style: body(14, color: AppColors.muted)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _go(),
            decoration: InputDecoration(
              hintText: 'A place, address or station',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(tooltip: 'Show the ways to get there', icon: const Icon(Icons.arrow_forward_rounded), onPressed: _go),
            ),
          ),
          for (final k in order)
            if (groups[k] case final list? when list.isNotEmpty) ...[
              Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text(headings[k]!, style: heading(17))),
              for (final d in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    onTap: () => showGetThere(d, widget.plan),
                    child: Row(
                      children: [
                        IconTile(_icon(k), color: AppColors.accent, background: AppColors.mint, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.name, style: heading(15)),
                              if ([d.kind == k ? '' : d.kind, d.city].where((s) => s.isNotEmpty).join(' · ') case final sub when sub.isNotEmpty)
                                Text(sub, style: body(12.5, color: AppColors.muted)),
                            ],
                          ),
                        ),
                        Icon(Icons.directions_rounded, color: AppColors.accent),
                      ],
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }

  static IconData _icon(String kind) => switch (kind) {
    'Where you stay' => Icons.hotel_rounded,
    'Place to see' => Icons.place_outlined,
    'Event' => Icons.celebration_outlined,
    'Food' => Icons.ramen_dining_outlined,
    _ => Icons.location_city_rounded,
  };
}

/// The ways to get to [d] from where the phone is, as a sheet.
Future<void> showGetThere(Destination d, PlanView? plan) => Get.bottomSheet(
  GetThereSheet(destination: d, plan: plan),
  isScrollControlled: true,
  backgroundColor: AppColors.card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
);

class GetThereSheet extends StatefulWidget {
  const GetThereSheet({super.key, required this.destination, this.plan});
  final Destination destination;

  /// The trip, for its currency and exchange rates (costs also shown in the trip's currency).
  final PlanView? plan;

  @override
  State<GetThereSheet> createState() => _GetThereSheetState();
}

class _GetThereSheetState extends State<GetThereSheet> {
  GetThereDevice get _device => Get.isRegistered<GetThereDevice>() ? Get.find<GetThereDevice>() : (Get.put<GetThereDevice>(PhoneGetThere(), permanent: true));
  FaresService get _fares => Get.find<FaresService>();

  bool _loading = true;
  Whereabouts _where = Whereabouts.unknown;
  double? _km;
  Fares? _fareInfo;
  bool _notFound = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = widget.destination;
    final (here, why) = await _device.here();
    Spot? there;
    if (d.lat != null && d.lng != null) {
      there = (d.city.isNotEmpty || d.country.isNotEmpty) ? Spot(d.lat!, d.lng!, city: d.city.isEmpty ? d.name : d.city, country: d.country) : await _device.describe(d.lat!, d.lng!);
    } else {
      there = await _device.find(d.query);
    }
    final city = there?.city.isNotEmpty == true ? there!.city : d.city;
    final country = there?.country.isNotEmpty == true ? there!.country : d.country;
    final fares = await _fares.fares(city, country);
    if (!mounted) return;
    setState(() {
      _where = why;
      _notFound = there == null;
      _km = here != null && there != null ? km(here.lat, here.lng, there.lat, there.lng) : null;
      _fareInfo = fares;
      _loading = false;
    });
  }

  Future<void> _open(TravelMode mode) => launchUrl(googleMapsDirections(widget.destination.query, mode), mode: LaunchMode.externalApplication);

  /// "≈ SGD 21–25" in the trip's currency, when the plan has the exchange rate.
  String _inTripCurrency(RouteOption o) {
    final p = widget.plan;
    if (p == null || o.costLow == null || o.currency.isEmpty || p.currency.isEmpty || o.currency == p.currency) return '';
    final rate = asNum(asMap(p.json['fxRates'])[o.currency])?.toDouble();
    if (rate == null || rate <= 0) return '';
    return ' (≈ ${fareRange(p.currency, o.costLow! / rate, o.costHigh! / rate)})';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.destination;
    final km = _km;
    final options = km == null ? const <RouteOption>[] : routeOptions(km, _fareInfo);
    final suggested = km == null ? TravelMode.transit : suggestedMode(km);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(9)))),
            const SizedBox(height: 14),
            Text('Get to ${d.name}', style: heading(21)),
            const SizedBox(height: 2),
            Text(
              _loading
                  ? 'Finding the ways to get there…'
                  : km != null
                  ? '${distanceText(roadKm(km))} from you · times and fares are estimates'
                  : [d.kind, d.city].where((s) => s.isNotEmpty).join(' · '),
              style: body(13.5, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (km == null)
              _notice()
            else
              for (final o in options) _row(o, o.mode == suggested),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _open(suggested),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Open in Google Maps'),
              ),
            ),
            const SizedBox(height: 6),
            Text('Google Maps starts from where you are and shows the way, step by step.', textAlign: TextAlign.center, style: body(12, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }

  Widget _notice() {
    final (text, action, onAction) = switch (_where) {
      Whereabouts.off => ('Turn on Location Services to see how far it is and the ways to get there.', 'Open Settings', _device.openSettings),
      Whereabouts.deniedForever => ('Allow My Holiday to use your location to see how far it is and the ways to get there.', 'Open Settings', _device.openSettings),
      Whereabouts.denied => ('Allow your location to see how far it is and the ways to get there. It stays on your phone.', 'Try again', _load),
      _ when _notFound => ('Nestiy couldn’t find this place on the map. Google Maps may find it.', null, null),
      _ => ('Your location isn’t available right now. Google Maps can still show you the way.', 'Try again', _load),
    };
    return AppCard(
      color: AppColors.skyTint,
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: body(14, color: AppColors.ink)),
          if (action != null) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: onAction, child: Text(action))),
        ],
      ),
    );
  }

  Widget _row(RouteOption o, bool suggested) {
    final cost = o.free
        ? 'Free'
        : o.costLow != null
        ? '${fareRange(o.currency, o.costLow!, o.costHigh!)}${_inTripCurrency(o)}'
        : 'Fare not known';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: suggested ? AppColors.mint : AppColors.soft,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(o.mode),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Icon(switch (o.mode) {
                  TravelMode.walk => Icons.directions_walk_rounded,
                  TravelMode.transit => Icons.directions_transit_rounded,
                  TravelMode.taxi => Icons.local_taxi_rounded,
                }, color: suggested ? AppColors.mintText : AppColors.accent, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${o.mode.label} · ${minutesText(o.minutes)}', style: heading(15.5)),
                      Text(cost, style: body(13.5, color: AppColors.ink, weight: FontWeight.w800)),
                      if (o.note.isNotEmpty) Text(o.note, style: body(12.5, color: AppColors.muted)),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Icon(Icons.map_outlined, color: AppColors.accent, size: 20),
                    Text('Map', style: body(11.5, color: AppColors.accent, weight: FontWeight.w800)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
