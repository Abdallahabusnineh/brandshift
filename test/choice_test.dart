import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_seasonal_branding/main.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets(
    'Only explicit actions change icons, and responses survive reopening',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final changes = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('brandshift/icons'),
        (call) async {
          if (call.method != 'current' && call.method != 'apply') return null;
          if (call.method == 'apply') {
            changes.add(call.arguments as String);
          }
          return changes.lastOrNull ?? 'default';
        },
      );
      Future<void> open() async {
        await tester.pumpWidget(MaterialApp(home: IconDemo(key: UniqueKey())));
        await tester.pumpAndSettle();
      }

      Future<void> tap(String label) async {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text('Use this icon'), findsNothing);
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('United Arab Emirates').last);
      await tester.pumpAndSettle();
      expect(find.text('Use this icon'), findsNothing);
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saudi Arabia').last);
      await tester.pumpAndSettle();
      await open();
      await tap('No thanks');
      await open();
      expect(find.text('Use this icon'), findsNothing);
      await tap('Reset offer history');
      expect(changes, isEmpty);
      await tap('Use this icon');
      expect(changes, ['saudi']);
      await tap('Restore original icon');
      await open();
      expect(changes, ['saudi', 'default']);
      expect(find.text('Use this icon'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
