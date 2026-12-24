import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_seasonal_branding/main.dart';
import 'package:flutter_seasonal_branding/branding.dart';
import 'package:flutter_seasonal_branding/campaign.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets('Invalid sync retains validated rules across offline restart', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => null,
    );
    final first = Branding();
    await first.prefs.setString('country', 'JO');
    await first.prefs.setInt('preview', 12);
    await first.initialize();
    expect(first.selected, Campaign.primary);
    await first.sync('schedule');
    await expectLater(first.sync('invalid'), throwsA(anything));
    final fresh = Branding();
    await fresh.initialize();
    expect(fresh.selected, Campaign.anniversary);
    await fresh.prefs.setInt('preview', 15);
    await fresh.initialize();
    expect(fresh.selected, Campaign.summer);
  });
  testWidgets('Android queued result remains unverified until resume', (
    tester,
  ) async {
    String? pending;
    var current = 'default';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      switch (call.method) {
        case 'apply':
          pending = call.arguments as String;
          return 'queued';
        case 'pending':
          return pending;
        case 'current':
          return current;
        default:
          return null;
      }
    });
    final service = Branding();
    await service.prefs.setString('country', 'SA');
    await tester.pumpWidget(const MaterialApp(home: IconDemo()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Use this icon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this icon'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Queued:'), findsOneWidget);
    expect(await service.prefs.getStringList('handled'), isNull);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    current = pending!;
    pending = null;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(await service.prefs.getStringList('handled'), ['saudi']);
    expect(await service.prefs.getString('requested'), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
