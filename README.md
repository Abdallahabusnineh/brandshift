# BrandShift

**One Flutter app, many identities.** Launcher icon, native splash and Flutter splash that follow a campaign, a country and a date, on Android and iOS.

- Campaign rules with market, UTC schedule, priority and minimum app version, resolved on the device and offline.
- Launcher icons change only after the user agrees, and each change is checked against what the platform reports.
- On Android 12 and later the system splash follows the campaign too, so the launch keeps one color from the first frame.

<img src="docs/brandshift.gif" width="480" alt="Screen recording from an Android emulator. The BrandShift launcher icon and splash screen change for Jordan, the UAE, Saudi Arabia (with airplane mode on), Eid and Black Friday, then return to the original.">

**[Read the full story on Medium](https://medium.com/@abusninehabdallah/one-app-many-identities-building-a-server-driven-branding-system-in-flutter-adefcd4b7e17)**

[Short article and five diagrams](ARTICLE.md) · [Review notes](REVIEW.md) · [Campaign JSON](assets/config) · [Automated tests](test)

This repository is an offline companion to *One App, Many Identities*. It runs the multi-campaign design and user-choice flow described as extensions in the article. The server is simulated. All icons, splash artwork and configuration fixtures ship in the app. No Firebase project, account, network fetch or API key is required.

| Original | Jordan Independence Day | Saudi National Day | UAE National Day |
| --- | --- | --- | --- |
| ![Original](assets/icons/Primary.png) | ![Jordan](assets/icons/Jordan.png) | ![Saudi](assets/icons/Saudi.png) | ![UAE](assets/icons/UAE.png) |

| Summer Sale | Anniversary | Ramadan | Eid | Black Friday |
| --- | --- | --- | --- | --- |
| ![Summer](assets/icons/Summer.png) | ![Anniversary](assets/icons/Anniversary.png) | ![Ramadan](assets/icons/Ramadan.png) | ![Eid](assets/icons/Eid.png) | ![Friday](assets/icons/Friday.png) |

## Run the example

Flutter 3.47.9 is pinned in .fvmrc. Use an Android device or emulator, or iOS 15+ with Xcode. Select your own signing team and unique bundle ID before installing on a physical iPhone.

```sh
fvm install 3.47.9
fvm flutter pub get
fvm flutter analyze
fvm flutter test
fvm flutter run
```

The demo build is version 3.0.0. Keep appVersion in lib/campaign.dart aligned with pubspec.yaml when changing it. Android checks the installed version against the generated schedule. The debug-only activity filter helps Flutter launch directly. For testing release aliases, install the APK and open the icon from the launcher. The generated release build uses debug signing for local testing.

## Reproduce the article

**National holidays.** The first splash is neutral. The default simulated update is Saudi National Day. Select Saudi Arabia under **Your country**. The preview appears. Switch to the UAE or Jordan and the offer disappears. Select **Jordan Independence Day** under **Local JSON campaign** and select Jordan to see the Jordanian flag. Use UAE National Day with United Arab Emirates for the matching UAE offer. The fixture selector remains visible for the author regardless of eligibility.

**Consent.** Tap **No thanks** and reopen the app. That campaign stays dismissed. Use **Reset offer history** to demonstrate it again. Tap **Use this icon** to request a change. On Android, leave the app, then return to verify the result. On iOS, observe the system response. **Restore original icon** requests the primary icon. If the icon's campaign is no longer active, for example after changing country, the app asks whether to go back to the original or keep it. Changing a country, resetting history or disabling a campaign never requests a new icon automatically.

**Jordan in June 2027.** Choose Jordan and **Jordan • June 2027**. Select Jun 1 for Summer Sale, Jun 10 or 12 for Anniversary, Jun 15 for Summer Sale again, and Jun 21 for the original design. Each preset freezes the campaign clock at midnight UTC across restarts. **Live** restores the device clock. The seven-day cache lifetime always uses real device time. Switching fixtures clears the date preset.

**Startup.** Tap **Preview Flutter splash** to replay only the Flutter portion. Fully terminate the app and launch from the home screen to inspect the native part. Hot reload does not exercise native startup. On Android 12 and later the system splash uses the theme saved on the last run. The iOS storyboard is static and shows the brand color.

**Offline.** Select a schedule and date, enable **Simulate offline**, and reopen. The app skips fixture synchronization. Change the market or clock to re-evaluate the saved rules. Re-enable updates to refresh the cache. The offline switch simulates a missing server response and does not change device connectivity.

**Failure cases.** Select **Reject invalid update**. The previous validated snapshot survives. **Unsupported campaign** supplies a future ID absent from the registry. **No active campaign** simulates disabling the feature. Both yield default splash branding. An unavailable icon channel is represented as unknown. An unverified seasonal request can be retried or dismissed when the offer qualifies. An interrupted restore can always be retried.

## Locate each responsibility

| File | Role |
| --- | --- |
| [campaign.dart](lib/campaign.dart) | Pure rule validation, registry, UTC windows, semantic versions, priority and transition generation |
| [branding.dart](lib/branding.dart) | Local fixture synchronization, expiring snapshots, native schedule and icon verification |
| [main.dart](lib/main.dart) | Frozen launch decision, Flutter splash, saved market, offer history, retries and resume checks |
| [Android manifest](android/app/src/main/AndroidManifest.xml) | Alias metadata, launcher icons and brandshift://branding deep link |
| [MainActivity](android/app/src/main/kotlin/dev/iconlab/flutter_seasonal_branding/MainActivity.kt) | Window theme, system splash theme, cached timeline, pending requests, onStop and alias verification |
| [AppDelegate](ios/Runner/AppDelegate.swift) | UIScene lifecycle, Flutter channel and UIKit alternate icons |
| [Xcode settings](ios/Runner.xcodeproj/project.pbxproj) | Alternate app icon set names |

The holiday fixtures use wide illustrative windows so they can be tried any day. Replace them with approved UTC dates before any real rollout. Use countries such as `["JO","AE"]` for shared campaigns or `["*"]` for global offers. The legacy pair and scheduled JSON are separate examples. The stable ID selects native resources. The original uses default in Dart and Android, and nil in UIKit.

## Android details worth knowing

**Close the old task after switching.** `onStop` alone is not enough. Android removes the task of a disabled launcher alias about a second later, so someone who reopens the app in that gap sees it disappear. MainActivity calls `finishAndRemoveTask()` right after a successful switch when it was launched from an alias that is now disabled.

**Prepare the next system splash.** The system draws its splash before any app code runs. `SplashScreen.setSplashScreenTheme` (API 31+) stores a theme for the next cold start. It is updated on every sync and whenever the app stops. If a campaign starts or ends while the app is closed, the first launch after that still shows the previous system splash.

**Keep resources that are looked up by name.** Launch themes are found with `getIdentifier`, so resource shrinking cannot see that they are used. `res/raw/keep.xml` protects them in release builds.

**Adaptive icons.** Each icon is a color plus `art_<id>.png`, inset to stay inside the launcher mask. Colors live in `values/colors.xml` and must match `Campaign.color`. The Jordanian flag source is [tool/art/jordan_flag.svg](tool/art/jordan_flag.svg).

## Verified so far

Checked on an Android 15 emulator (release build) and an iOS 27 simulator (debug build): icon changes, reopening within about a second of a switch, interrupted requests, deep link, light and dark cold starts on Android, and the launch transition on iOS. Also tested on physical devices. Android 12 and earlier has not been checked separately.

## Local template exercise

```sh
fvm dart run tool/merge.dart tool/template.json assets/config/schedule.json --dry-run
```

This validates the payload and prints a copy of the sample template with seasonal_rules.defaultValue.value updated. It preserves unrelated parameters and never publishes or edits the input. A real implementation would fetch and activate a value after the home screen appears, pass it through the same validation, and enforce authorization and template revision checks before any server write.

## Before publishing a device demonstration

- Record cold starts in light and dark mode. Compare the final native frame with the first Flutter frame on both platforms.
- Test Android before and after API 33, pinned shortcuts, launcher refresh, app upgrades and a process termination while queued. Try `adb shell am start -a android.intent.action.VIEW -d brandshift://branding dev.iconlab.flutter_seasonal_branding` after switching aliases.
- On iPhone, check alternate icon availability, the system alert, repeated requests, decline persistence, restoration and failure recovery.
- Test with real assets on target devices. Console events describe internal state. They cannot confirm what a launcher is currently drawing.
