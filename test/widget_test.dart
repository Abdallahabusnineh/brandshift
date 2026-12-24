import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_seasonal_branding/campaign.dart';
import 'package:flutter_seasonal_branding/branding.dart';

String fixture(String id) => File('assets/config/$id.json').readAsStringSync();
void main() {
  final june = DateTime.utc(2027, 6, 12);
  final schedule = Rules.parse(fixture('schedule'));
  test('All national offers require the selected market', () {
    for (final e in {'saudi': 'SA', 'uae': 'AE', 'jordan': 'JO'}.entries) {
      for (final c in [null, 'JO', 'AE', 'SA']) {
        expect(
          Rules.parse(fixture(e.key)).resolve(c, june).id,
          c == e.value ? e.key : 'default',
        );
        expect(
          Rules.parse(fixture('ramadan')).resolve(c, june),
          Campaign.ramadan,
        );
      }
    }
  });
  test('Exact UTC boundaries and offline Android schedule', () {
    final steps = schedule.transitions('JO');
    expect(steps.map((e) => e['id']), [
      'summer_sale',
      'anniversary',
      'summer_sale',
      'default',
    ]);
    expect(steps.map((e) => e['at']), [
      for (final d in [1, 10, 15, 21])
        DateTime.utc(2027, 6, d).millisecondsSinceEpoch,
    ]);
    var previous = 'default';
    for (final step in steps) {
      final time = DateTime.fromMillisecondsSinceEpoch(
        step['at'] as int,
        isUtc: true,
      );
      expect(
        schedule.resolve('JO', time.subtract(const Duration(seconds: 1))).id,
        previous,
      );
      expect(schedule.resolve('JO', time).id, step['id']);
      previous = step['id'] as String;
    }
    expect(schedule.transitions('AE'), isEmpty);
  });
  test('Minimum semantic version and overlap', () {
    expect(schedule.resolve('JO', june, version: '1.9.0'), Campaign.primary);
    expect(schedule.resolve('JO', june, version: '2.0.0'), Campaign.summer);
    expect(schedule.resolve('JO', june), Campaign.anniversary);
    final newer = Rules.parse(fixture('schedule').replaceAll('3.0.0', '3.8.0'));
    expect(newer.resolve('JO', june, version: '3.10.0'), Campaign.anniversary);
  });
  test('Ties favor specificity then ID regardless of order', () {
    final row = jsonDecode(fixture('schedule'))['campaigns'][0] as Map;
    final rows = [
      {
        ...row,
        'id': 'anniversary',
        'countries': ['*'],
      },
      row,
      {
        ...row,
        'id': 'jordan',
        'countries': ['JO', 'AE'],
      },
    ];
    for (final order in [rows, rows.reversed.toList()]) {
      final rules = Rules.parse(
        jsonEncode({'enabled': true, 'campaigns': order}),
      );
      expect(rules.resolve('JO', june), Campaign.jordan);
      expect(rules.resolve('AE', june), Campaign.jordan);
      expect(rules.resolve('SA', june), Campaign.anniversary);
    }
  });
  test('Unsupported, legacy, disabled and invalid fixtures', () {
    for (final key in ['unsupported', 'primary']) {
      expect(Rules.parse(fixture(key)).resolve('JO', june), Campaign.primary);
    }
    expect(Rules.parse(fixture('legacy')).resolve(null, june), Campaign.summer);
    expect(() => Rules.parse(fixture('invalid')), throwsA(anything));
    for (final bad in ['2027-02-30T00:00:00Z', '2027-06-01T00:00:00']) {
      expect(() => timestamp(bad), throwsFormatException);
    }
    expect(timestamp('2027-06-12T03:00:00+03:00'), june);
  });
  test('Corrupt and expired cache never wins', () {
    final raw = Snapshot(
      fixture('schedule'),
      'schedule',
      june.millisecondsSinceEpoch,
    ).encode();
    expect(Snapshot.read(raw, june), isNull);
    expect(Snapshot.read('bad', june), isNull);
    expect(
      Snapshot.read(raw, june.subtract(const Duration(seconds: 1)))!.scenario,
      'schedule',
    );
  });
  test('Installed assets cover every registry entry', () {
    for (final c in Campaign.values) {
      expect(File('assets/icons/${c.icon}.png').existsSync(), isTrue);
      expect(
        File('android/app/src/main/res/drawable/launch_${c.id}.xml')
            .existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android:value="${c.id}"'),
      );
      if (c != Campaign.primary) {
        expect(
          Directory('ios/Runner/Assets.xcassets/AppIcon-${c.id}.appiconset')
              .existsSync(),
          isTrue,
        );
      }
    }
  });
}
