import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'campaign.dart';

const channel = MethodChannel('brandshift/icons');
void event(String stage, Object? value) =>
    debugPrint('branding • $stage • $value');

class Snapshot {
  final String source, scenario;
  final Rules rules;
  final int expires;
  Snapshot(this.source, this.scenario, this.expires)
    : rules = Rules.parse(source);
  String encode() =>
      jsonEncode({'source': source, 'scenario': scenario, 'expires': expires});
  static Snapshot? read(String? raw, DateTime now) {
    try {
      if (raw == null) return null;
      final data = jsonDecode(raw);
      if (data['expires'] <= now.millisecondsSinceEpoch ||
          !scenarios.containsKey(data['scenario'])) {
        return null;
      }
      return Snapshot(data['source'], data['scenario'], data['expires']);
    } catch (_) {
      return null;
    }
  }
}

class Branding {
  final prefs = SharedPreferencesAsync();
  String? country;
  int? preview;
  Snapshot? cache;
  bool get android => defaultTargetPlatform == TargetPlatform.android;
  DateTime get clock => preview == null
      ? DateTime.now().toUtc()
      : DateTime.utc(2027, 6, preview!);
  Campaign get selected =>
      cache == null || cache!.expires <= DateTime.now().millisecondsSinceEpoch
      ? Campaign.primary
      : cache!.rules.resolve(country, clock);

  Future<void> initialize() async {
    country = await prefs.getString('country');
    if (!countries.containsKey(country)) country = null;
    preview = await prefs.getInt('preview');
    cache = Snapshot.read(await prefs.getString('rules'), DateTime.now());
  }

  Future<void> sync(String key) async {
    event('campaign_requested', key);
    final source = await rootBundle.loadString('assets/config/$key.json');
    final next = Snapshot(
      source,
      key,
      DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch,
    );
    await prefs.setString('rules', next.encode());
    cache = next;
    await schedule();
  }

  Future<void> schedule() async {
    event('campaign_resolved', selected.id);
    if (!android) return;
    await channel.invokeMethod<void>(
      'schedule',
      jsonEncode({
        'country': country,
        'version': appVersion,
        'expires': cache?.expires ?? 0,
        if (preview != null) 'preview': clock.millisecondsSinceEpoch,
        'transitions': cache?.rules.transitions(country) ?? [],
      }),
    );
  }

  Future<String> current() async {
    try {
      final id = await channel.invokeMethod<String>('current');
      if (Campaign.registry.containsKey(id)) return id!;
    } catch (e) {
      event('branding_failed', e);
    }
    return 'unknown';
  }

  Future<String> applyIcon(String id) async {
    event('icon_change_requested', id);
    final result = await channel.invokeMethod<String>('apply', id);
    if (result == 'queued') return 'queued';
    if (result != id) throw StateError('Unexpected platform result');
    event('native_operation_succeeded', id);
    if (await current() != id) throw StateError('Verification failed');
    event('icon_state_verified', id);
    return id;
  }
}
