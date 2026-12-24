import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_seasonal_branding/main.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets(
    'Jordan Independence Day respects country, retry, and restoration',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final requests = <String>[];
      var active = 'default';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('brandshift/icons'),
        (call) async {
          if (call.method != 'current' && call.method != 'apply') return null;
          if (call.method == 'apply') {
            requests.add(call.arguments as String);
            if (requests.length == 1) {
              throw PlatformException(code: 'icon_error');
            }
            active = requests.last;
          }
          return active;
        },
      );
      Future<void> select(String label, {bool campaign = false}) async {
        final fields = find.byType(DropdownButtonFormField<String>);
        final field = campaign ? fields.last : fields.first;
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      Future<void> press(String label) async {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const MaterialApp(home: IconDemo()));
      await tester.pumpAndSettle();
      await select('Jordan');
      expect(find.text('Use this icon'), findsNothing);
      await select('Jordan Independence Day', campaign: true);
      expect(find.text('Use this icon'), findsOneWidget);
      await select('United Arab Emirates');
      expect(find.text('Use this icon'), findsNothing);
      await select('Saudi Arabia');
      expect(find.text('Use this icon'), findsNothing);
      await select('Jordan');
      expect(requests, isEmpty);
      await press('Use this icon');
      expect(active, 'default');
      expect(find.text('Reload'), findsOneWidget);
      await press('Reload');
      await press('Retry icon change');
      expect(active, 'jordan');
      await select('No active campaign', campaign: true);
      await select('United Arab Emirates');
      expect(requests, ['jordan', 'jordan']);
      await press('Restore original icon');
      expect(active, 'default');
      await select('Jordan');
      await select('Jordan Independence Day', campaign: true);
      expect(find.text('Use this icon'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
