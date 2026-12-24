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
}
