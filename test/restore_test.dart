import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_seasonal_branding/main.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('An interrupted restore can be retried after reopening', (
    tester,
  ) async {
    // The process died after the restore was requested and before it ran.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({'requested': 'default'});
    var active = 'saudi';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('brandshift/icons'),
      (call) async {
        if (call.method != 'current' && call.method != 'apply') return null;
        if (call.method == 'apply') active = call.arguments as String;
        return active;
      },
    );
    await tester.pumpWidget(const MaterialApp(home: IconDemo()));
    await tester.pumpAndSettle();
    expect(find.text('Unverified request • Original'), findsOneWidget);
    await tester.ensureVisible(find.text('Retry icon change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry icon change'));
    await tester.pumpAndSettle();
    expect(active, 'default');
    expect(find.text('Retry icon change'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('An icon whose campaign ended offers the original once', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'country': 'JO',
          'scenario': 'jordan',
          'handled': ['jordan'],
        });
    var active = 'jordan';
    final requests = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('brandshift/icons'),
      (call) async {
        if (call.method != 'current' && call.method != 'apply') return null;
        if (call.method == 'apply') requests.add(active = call.arguments);
        return active;
      },
    );
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(home: IconDemo(key: UniqueKey())));
      await tester.pumpAndSettle();
    }

    Future<void> press(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Future<void> select(String label) async {
      final field = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    final prompt = find.text('Back to the original icon?');
    await open();
    expect(prompt, findsNothing);
    await select('United Arab Emirates');
    expect(prompt, findsOneWidget);
    expect(requests, isEmpty);
    await press('Keep this icon');
    await open();
    expect(prompt, findsNothing);
    expect(find.text('Restore original icon'), findsOneWidget);
    await select('Jordan');
    await select('Saudi Arabia');
    expect(prompt, findsOneWidget);
    await press('Restore original icon');
    expect(requests, ['default']);
    expect(prompt, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
