import 'dart:async';

import 'package:flutter/material.dart';

import 'branding.dart';
import 'campaign.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final service = Branding();
  Campaign launch = Campaign.primary;
  try {
    await service.initialize().timeout(const Duration(seconds: 2));
    launch = service.selected;
  } catch (e) {
    event('branding_failed', e);
  }
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff5046db)),
        scaffoldBackgroundColor: const Color(0xfff5f5fa),
      ),
      home: Splash(launch),
    ),
  );
}

class Splash extends StatefulWidget {
  final Campaign campaign;
  const Splash(this.campaign, {super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => const IconDemo(),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    return Scaffold(
      backgroundColor: Color(c.color),
      body: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Image.asset(
              'assets/icons/${c.icon}.png',
              width: 124,
              height: 124,
            ),
          ),
          Positioned(
            bottom: 80,
            child: Text(
              c == Campaign.primary ? 'BrandShift' : c.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class IconDemo extends StatefulWidget {
  const IconDemo({super.key});
  @override
  State<IconDemo> createState() => _IconDemoState();
}

class _IconDemoState extends State<IconDemo> with WidgetsBindingObserver {
  final service = Branding();
  String? get country => service.country;
  String get scenario => service.cache?.scenario ?? 'saudi';
  String current = 'unknown';
  String? pending, failed, kept, error;
  List<String> decisions = [];
  bool busy = true, ready = false;
  Timer? timer;
  int revision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) run(() => refresh(sync: true));
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) run(refresh);
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      event('branding_failed', e);
      error = 'Update failed. Last valid settings retained. Check your icon and retry.';
    }
    if (mounted) {
      setState(() {
        busy = false;
        ready = true;
        revision++;
      });
    }
  }

  Future<void> refresh({bool sync = false}) async {
    await service.initialize();
    decisions = await service.prefs.getStringList('handled') ?? [];
    offline = await service.prefs.getBool('offline') ?? false;
    if (sync && !offline) {
      await service.sync(await service.prefs.getString('scenario') ?? scenario);
    } else {
      await service.schedule();
    }
    await reconcile();
  }

  Future<void> reconcile() async {
    current = await service.current();
    // An eligible campaign clears an old "keep" answer, so its next end asks again.
    if (current == service.selected.id) await service.prefs.remove('kept');
    kept = await service.prefs.getString('kept');
    pending = null;
    if (service.android) {
      try {
        pending = await channel.invokeMethod<String>('pending');
        final failure = await channel.invokeMethod<String>('failure');
        if (failure != null) event('branding_failed', failure);
      } catch (e) {
        event('branding_failed', e);
      }
    }
    final requested = await service.prefs.getString('requested');
    failed = null;
    if (requested != null && pending == null) {
      if (current == requested) {
        event('icon_state_verified', requested);
        if (requested != 'default') {
          await remember(Campaign.registry[requested]!);
        }
        await service.prefs.remove('requested');
      } else {
        failed = requested;
      }
    }
    timer?.cancel();
    if (mounted && service.cache != null) {
      final expires = service.cache!.expires;
      final now = DateTime.now().millisecondsSinceEpoch;
      final times = [
        expires,
        if (service.preview == null)
          for (final step in service.cache!.rules.transitions(country))
            step['at'] as int,
      ]..sort();
      final next = times.where((t) => t > now).firstOrNull;
      if (next != null) {
        timer = Timer(Duration(milliseconds: next - now + 5), () {
          if (mounted && !busy) run(refresh);
        });
      }
    }
  }

  Future<void> remember(Campaign c) async {
    if (decisions.contains(c.id)) return;
    final updated = [...decisions, c.id];
    await service.prefs.setStringList('handled', updated);
    decisions = updated;
  }

  Future<void> apply(Campaign? c) async {
    if (c != null && service.selected != c) {
      await refresh();
      return;
    }
    final id = c?.id ?? 'default';
    await service.prefs.remove('kept');
    await service.prefs.setString('requested', id);
    try {
      await service.applyIcon(id);
    } finally {
      await reconcile();
    }
  }

  bool offline = false;
  Widget icon(String name, double size) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .23),
    child: Image.asset('assets/icons/$name.png', width: size, height: size),
  );
  Widget panel(List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = service.selected;
    final offer =
        pending == null &&
        failed != c.id &&
        current != "unknown" &&
        c.shouldOffer(current, decisions);
    // The icon outlived its campaign. It only changes if the user agrees.
    final ended =
        !offer &&
        pending == null &&
        failed == null &&
        current != 'unknown' &&
        current != 'default' &&
        current != c.id &&
        current != kept;
    const heading = TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.bold,
      letterSpacing: -.6,
    );
    const gap = SizedBox(height: 16);
    return Scaffold(
      bottomNavigationBar: error == null
          ? null
          : SafeArea(
              top: false,
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                child: ListTile(
                  title: Semantics(liveRegion: true, child: Text(error!)),
                  trailing: TextButton(
                    onPressed: busy ? null : () => run(refresh),
                    child: const Text('Reload'),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: AbsorbPointer(
              absorbing: busy,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    const Text(
                      'BrandShift',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 36,
                        letterSpacing: -2,
                      ),
                    ),
                    const Text('App icon preferences'),
                    gap,
                    if (busy) const LinearProgressIndicator(),
                    if (ready) ...[
                      panel([
                        DropdownButtonFormField<String>(
                          key: ValueKey(country),
                          initialValue: country,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Your country',
                            border: OutlineInputBorder(),
                          ),
                          hint: const Text('Select country'),
                          items: [
                            for (final e in countries.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              run(() async {
                                await service.prefs.setString('country', value);
                                await refresh();
                              });
                            }
                          },
                        ),
                      ]),
                      panel([
                        Row(
                          children: [
                            if (current != 'unknown')
                              icon(Campaign.registry[current]!.icon, 60),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Current icon'),
                                  Text(
                                    Campaign.registry[current]?.title ??
                                        'Unknown',
                                    style: heading,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (pending != null)
                          Text(
                            'Queued: $pending. Leave the app to apply, then return to verify.',
                          ),
                        if (current == 'unknown')
                          TextButton(
                            onPressed: () => run(refresh),
                            child: const Text('Check platform state'),
                          ),
                        if (pending == null &&
                            !ended &&
                            current != 'default') ...[
                          gap,
                          OutlinedButton(
                            onPressed: () => run(() => apply(null)),
                            child: const Text('Restore original icon'),
                          ),
                        ],
                      ]),
                      if (failed == 'default' || failed == c.id)
                        panel([
                          Text(
                            'Unverified request • '
                            '${Campaign.registry[failed]!.title}',
                          ),
                          FilledButton(
                            onPressed: () => run(
                              () => apply(failed == 'default' ? null : c),
                            ),
                            child: const Text('Retry icon change'),
                          ),
                          TextButton(
                            onPressed: () => run(() async {
                              await service.prefs.remove('requested');
                              if (failed != 'default') await remember(c);
                              await reconcile();
                            }),
                            child: const Text('Dismiss'),
                          ),
                        ])
                      else if (offer)
                        panel([
                          Center(child: icon(c.icon, 116)),
                          gap,
                          Text(
                            c.title,
                            textAlign: TextAlign.center,
                            style: heading,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Use this icon on your home screen? You can restore the original anytime.',
                            textAlign: TextAlign.center,
                          ),
                          gap,
                          FilledButton(
                            onPressed: () => run(() => apply(c)),
                            child: const Text('Use this icon'),
                          ),
                          TextButton(
                            onPressed: () => run(() => remember(c)),
                            child: const Text('No thanks'),
                          ),
                        ])
                      else if (ended)
                        panel([
                          Center(child: icon(Campaign.primary.icon, 116)),
                          gap,
                          const Text(
                            'Back to the original icon?',
                            textAlign: TextAlign.center,
                            style: heading,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${Campaign.registry[current]!.title} is not active '
                            'for ${countries[country] ?? 'your country'} right now.',
                            textAlign: TextAlign.center,
                          ),
                          gap,
                          FilledButton(
                            onPressed: () => run(() => apply(null)),
                            child: const Text('Restore original icon'),
                          ),
                          TextButton(
                            onPressed: () => run(() async {
                              await service.prefs.setString('kept', current);
                              kept = current;
                            }),
                            child: const Text('Keep this icon'),
                          ),
                        ])
                      else
                        panel([
                          Text(
                            pending != null
                                ? 'Awaiting platform verification'
                                : current == 'unknown'
                                ? 'Icon state unavailable'
                                : c == Campaign.primary
                                ? 'No eligible campaign'
                                : c.id == current
                                ? 'Campaign icon in use'
                                : 'You already responded to this offer.',
                          ),
                        ]),
                      panel([
                        const Text('Demo controls', style: heading),
                        gap,
                        Text('Resolved • ${c.id}   /   v$appVersion'),
                        Text(
                          'UTC • ${service.clock.toIso8601String().split(".").first}',
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Preview Flutter splash'),
                          onPressed: () => Navigator.of(context)
                              .pushReplacement(
                                MaterialPageRoute(builder: (_) => Splash(c)),
                              ),
                        ),
                        Material(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Simulate offline'),
                            value: offline,
                            onChanged: (value) => run(() async {
                              await service.prefs.setBool('offline', value);
                              await refresh(sync: true);
                            }),
                          ),
                        ),
                        if (scenario == 'schedule')
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final day in [0, 1, 10, 12, 15, 21])
                                ChoiceChip(
                                  label: Text(day == 0 ? 'Live' : 'Jun $day'),
                                  selected: (service.preview ?? 0) == day,
                                  onSelected: (_) => run(() async {
                                    if (day == 0) {
                                      await service.prefs.remove('preview');
                                    } else {
                                      await service.prefs.setInt(
                                        'preview',
                                        day,
                                      );
                                    }
                                    await refresh();
                                  }),
                                ),
                            ],
                          ),
                        gap,
                        DropdownButtonFormField<String>(
                          key: ValueKey("$scenario-$revision"),
                          initialValue: scenario,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Local JSON campaign',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final entry in scenarios.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                          ],
                          onChanged: offline
                              ? null
                              : (v) {
                                  if (v != null) {
                                    run(() async {
                                      if (offline) throw StateError('Offline');
                                      await service.sync(v);
                                      if (v != 'schedule') {
                                        await service.prefs.remove('preview');
                                      }
                                      await service.prefs.setString(
                                        'scenario',
                                        v,
                                      );
                                      await refresh();
                                    });
                                  }
                                },
                        ),
                        TextButton(
                          onPressed: decisions.isEmpty
                              ? null
                              : () => run(() async {
                                  await service.prefs.remove('handled');
                                  decisions = [];
                                }),
                          child: const Text('Reset offer history'),
                        ),
                        const Text(
                          'Simulates Remote Config offline. Resetting offers keeps your current icon.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ]),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
