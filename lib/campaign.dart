import 'dart:convert';

import 'package:pub_semver/pub_semver.dart';

const countries = {
  'SA': 'Saudi Arabia',
  'AE': 'United Arab Emirates',
  'JO': 'Jordan',
};
const scenarios = {
  'saudi': 'Saudi National Day',
  'uae': 'UAE National Day',
  'jordan': 'Jordan Independence Day',
  'schedule': 'Jordan • June 2027',
  'legacy': 'Legacy • Summer Sale',
  'ramadan': 'Ramadan',
  'eid': 'Eid',
  'friday': 'Black Friday',
  'unsupported': 'Unsupported campaign',
  'primary': 'No active campaign',
  'invalid': 'Reject invalid update',
};
const appVersion = '3.0.0';

enum Campaign {
  primary('default', 'Primary', 'Original', 0xff5046db),
  saudi('saudi', 'Saudi', 'Saudi National Day', 0xff006844),
  uae('uae', 'UAE', 'UAE National Day', 0xff152033),
  jordan('jordan', 'Jordan', 'Jordan Independence Day', 0xff087354),
  summer('summer_sale', 'Summer', 'Summer Sale', 0xffff713e),
  anniversary('anniversary', 'Anniversary', 'Anniversary', 0xff592467),
  ramadan('ramadan', 'Ramadan', 'Ramadan', 0xff152657),
  eid('eid', 'Eid', 'Eid Mubarak', 0xff96376b),
  friday('black_friday', 'Friday', 'Black Friday', 0xff16141f);

  const Campaign(this.id, this.icon, this.title, this.color);
  final String id, icon, title;
  final int color;
  static final registry = {for (final c in values) c.id: c};
  bool shouldOffer(String current, List<String> decisions) =>
      this != primary && current != id && !decisions.contains(id);
}

DateTime timestamp(String value) {
  if (!RegExp(
    r'^\d{4}-\d\d-\d\dT([01]\d|2[0-3]):[0-5]\d:[0-5]\d(Z|[+-]([01]\d|2[0-3]):[0-5]\d)$',
  ).hasMatch(value)) {
    throw const FormatException('Explicit UTC or offset required');
  }
  final day = value.substring(0, 10);
  if (!DateTime.parse('${day}T00:00:00Z').toIso8601String().startsWith(day)) {
    throw const FormatException('Invalid day');
  }
  return DateTime.parse(value).toUtc();
}

class Rule {
  final String id;
  final List<String> markets;
  final DateTime start, end;
  final int priority;
  final Version minimum;
  bool get global => markets.contains('*');
  Rule(Map<String, dynamic> data)
    : id = data['id'] as String,
      markets = List<String>.from(data['countries'] as List),
      start = timestamp(data['start_at']),
      end = timestamp(data['end_at']),
      priority = data['priority'] as int,
      minimum = Version.parse(data['min_version']) {
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(id) ||
        id == 'default' ||
        !start.isBefore(end) ||
        markets.isEmpty ||
        (global
            ? markets.length != 1
            : !markets.every(countries.containsKey))) {
      throw const FormatException('Invalid rule');
    }
  }
}

class Rules {
  final bool enabled;
  final List<Rule> rules;
  Rules(this.enabled, this.rules);
  factory Rules.parse(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    if (j.containsKey('seasonal_branding_enabled')) {
      final id = (j['seasonal_branding'] as String?)?.trim().toLowerCase();
      return Rules(
        j['seasonal_branding_enabled'] as bool,
        id == null || id.isEmpty || id == 'default'
            ? []
            : [
                Rule({
                  'id': id,
                  'countries': ['*'],
                  'start_at': '1970-01-01T00:00:00Z',
                  'end_at': '9999-01-01T00:00:00Z',
                  'priority': 0,
                  'min_version': '0.0.0',
                }),
              ],
      );
    }
    final rows = (j['campaigns'] as List).map((e) => Rule(e)).toList();
    return Rules(j['enabled'] as bool, rows);
  }

  Campaign resolve(
    String? country,
    DateTime now, {
    String version = appVersion,
  }) {
    if (!enabled) return Campaign.primary;
    final installed = Version.parse(version);
    final eligible = rules
        .where(
          (r) =>
              Campaign.registry.containsKey(r.id) &&
              (r.global || r.markets.contains(country)) &&
              !now.isBefore(r.start) &&
              now.isBefore(r.end) &&
              installed >= r.minimum,
        )
        .toList();
    eligible.sort((a, b) {
      final p = b.priority.compareTo(a.priority);
      if (p != 0) return p;
      if (a.global != b.global) return a.global ? 1 : -1;
      return a.id.compareTo(b.id);
    });
    return eligible.isEmpty
        ? Campaign.primary
        : Campaign.registry[eligible.first.id]!;
  }

  List<Map<String, Object>> transitions(
    String? country, {
    String version = appVersion,
  }) {
    final points = rules.expand((r) => [r.start, r.end]).toSet().toList()
      ..sort();
    var previous = Campaign.primary;
    final result = <Map<String, Object>>[];
    for (final point in points) {
      final c = resolve(country, point, version: version);
      if (previous != c) {
        result.add({'at': point.millisecondsSinceEpoch, 'id': c.id});
      }
      previous = c;
    }
    return result;
  }
}
