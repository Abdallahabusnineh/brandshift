# One App, Many Identities — Building a Server-Driven Branding System in Flutter

*How a selected market, a campaign schedule and a user’s choice shape three different parts of app startup.*

At 23:30 UTC on May 31, a shopper in Jordan closes the app. The store is using its regular branding. At 00:01 on June 1, the shopper opens it again on a flight, with no connection. Summer Sale started a minute ago. Which design should appear?

If I saved only the last campaign ID, I have yesterday’s answer. If I saved the rules in advance, I can work out today’s answer offline. That distinction changes how I design the launch experience.

The [companion project](README.md) implements this example in a small Flutter shopping demo called BrandShift. **It simulates Firebase Remote Config with bundled JSON.** There is no Firebase SDK, backend or live deployment. The files represent values a service could deliver to an installed build. In production a server can activate assets that already shipped. Editing the bundled files in this demo requires rebuilding the app.

## Who controls the next frame?

```mermaid
flowchart LR
  A[Home screen icon] --> B[OS launch surface]
  B --> C[Android activity window or static iOS launch screen]
  C --> D[Flutter splash from local rules]
  D --> E[Home screen and configuration sync]
  E --> F[Optional icon offer]
```

*Figure 1. The launcher, native launch surface and first Flutter frame have different owners.*

The launcher can display an icon while my code is asleep. Android can switch between declared launcher aliases. UIKit can select an alternate icon from the app bundle. Both need the native artwork in advance.

The operating system also starts drawing before Dart can resolve a campaign. Android lets me adjust the activity window after the system has started launching the app, and Android 12 lets me choose the system splash theme for the next launch. On iOS the launch storyboard is static, so I give it the brand color. Flutter owns the first screen I can fully customize on both platforms.

The three surfaces can share a campaign ID and still look different. A shopper may decline the Summer Sale icon and see the sale splash every time they open the app. That is a valid outcome.

## From a switch to a schedule

A first implementation can start with two parameters.

```json
{"seasonal_branding":"summer_sale","seasonal_branding_enabled":true}
```

The demo accepts this [legacy fixture](assets/config/legacy.json). A single campaign works until two teams want the same market during the same week. Here is the [scheduled payload](assets/config/schedule.json) I use for Jordan.

```json
{
  "enabled": true,
  "campaigns": [
    {
      "id": "summer_sale",
      "countries": ["JO"],
      "start_at": "2027-06-01T00:00:00Z",
      "end_at": "2027-06-21T00:00:00Z",
      "priority": 1,
      "min_version": "2.0.0"
    },
    {
      "id": "anniversary",
      "countries": ["JO"],
      "start_at": "2027-06-10T00:00:00Z",
      "end_at": "2027-06-15T00:00:00Z",
      "priority": 2,
      "min_version": "3.0.0"
    }
  ]
}
```

The country comes from the app’s market selector. A customer visiting Germany can still shop in Jordan. The demo uses JO, SA and AE. A single wildcard makes an offer global, including before a market is selected.

The same design works for national holidays. With the Saudi National Day fixture active, switching from Saudi Arabia to the UAE removes the offer. Switching to Jordan does not automatically activate Independence Day. The corresponding rule must also be present in the active payload. The demo has a separate fixture for each national holiday.

## One deterministic decision

```mermaid
flowchart TD
  A[Validated payload] --> B{Enabled and unexpired cache?}
  B -->|No| F[Default]
  B -->|Yes| C[Filter registered IDs by market, time and minimum version]
  C --> D{Any matches?}
  D -->|No| F
  D -->|Yes| E[Highest priority, then specific market, then ascending ID]
```

*Figure 2. Rule order does not decide the winner.*

The [pure Dart resolver](lib/campaign.dart) receives the clock as an argument. It accepts timestamps with a UTC marker or explicit offset. Start is inclusive and end is exclusive. It compares semantic versions with pub_semver, so 3.10.0 correctly qualifies for a minimum of 3.8.0.

The registry connects each ID to its title, artwork and color. An unknown ID is skipped before ranking. This lets a lower-priority compatible campaign win on an older build. Malformed updates are rejected before overwriting valid cached rules.

| UTC in June 2027 | Jordan, v3.0.0 | Jordan, v2.0.0 | UAE or Saudi Arabia |
| --- | --- | --- | --- |
| June 1 at 00:00 | Summer Sale | Summer Sale | Default |
| June 10 at 00:00 | Anniversary | Summer Sale | Default |
| June 12 at noon | Anniversary | Summer Sale | Default |
| June 15 at 00:00 | Summer Sale | Summer Sale | Default |
| June 21 at 00:00 | Default | Default | Default |

June 15 is the interesting case. Ending Anniversary reveals Summer Sale again. Resetting everything to default at each end date would produce the wrong design.

## Cache the rules and prepare Android’s next launch

```mermaid
flowchart LR
  A[Home screen sync] --> B[Validate before saving]
  B --> C[Cached rules with expiry]
  C --> D[Dart resolves the current time]
  C --> E[Resolve every start and end boundary]
  E --> F[Save only changes for Android]
  F --> G[Latest effective step at launch]
```

*Figure 3. The native schedule is a projection of the same rules Dart evaluates.*

On first launch the Flutter splash uses the original design. Once the home screen has drawn, the [branding service](lib/branding.dart) reads a local fixture, validates it and saves a snapshot. The demo gives a snapshot seven days from its last successful simulated sync. The offline switch skips future fixture reads. A campaign end date and a cache expiry are separate limits.

For Android I evaluate the resolver at every unique start and end boundary, then drop consecutive duplicate results. The four transitions in the table are enough to handle the entire month. Dart sends epoch milliseconds, campaign IDs, market, app version and expiry to Kotlin. Before the first transition Android uses the default. After that it takes the latest effective entry. A version mismatch or expired schedule falls back to the original window until Flutter regenerates the schedule.

A full production implementation should store related values atomically or track a shared revision. The sample writes Flutter preferences and Android’s native schedule separately. A crash between those writes or a launch exactly across a time boundary can briefly put the two surfaces out of sync.

## Giving the user a choice

The previous flow announced an upcoming icon change and then requested it. In the sample I moved the decision into the preview itself. The shopper can choose **Use this icon** or **No thanks**. On iOS, any system alert that follows the request belongs to UIKit. It cannot serve as the in-app decision that comes before the request.

Apple’s [app icon guidance](https://developer.apple.com/design/human-interface-guidelines/app-icons/) informs the design. Remembering a decline, providing a reset control and choosing how long to suppress an offer are product decisions in this demo.

I keep four pieces of information separate.

| Question | Example |
| --- | --- |
| Which campaign qualifies? | summer_sale |
| Which rules are cached? | The validated June schedule |
| What did the shopper request? | A change to summer_sale awaiting verification |
| What does the platform report? | default, summer_sale or unknown |

The sample records a decline immediately. It records acceptance after verification. If execution fails, an explicit retry is available while that campaign still qualifies. A retry does not repeat the original pitch. An interrupted restore can be retried at any time, since it does not depend on a campaign. **Restore original icon** works independently of the active campaign.

Ending a promotion restores the default splash when no other campaign qualifies. The launcher icon needs its own answer. My first version left it alone and said nothing. I switched the market from Jordan to the UAE and the app showed “No eligible campaign” beside a Jordan Independence Day icon. It was following my rule, and it looked like a bug.

The app now asks **Back to the original icon?** whenever the current icon’s campaign stops qualifying, either because the market changed or because the dates ended. The shopper can restore the original or keep the icon. A keep answer holds until that campaign becomes active again and ends again. If another campaign qualifies and has not been answered yet, its offer appears instead. An already accepted Android request can still complete after a market change. For recurring campaigns, consider a separate offer revision if the same artwork should be offered again next year.

## Android — changing the alias after the activity stops

```mermaid
sequenceDiagram
  participant U as Shopper
  participant F as Flutter
  participant A as MainActivity
  participant P as PackageManager
  U->>F: Accept preview
  F->>A: Request campaign ID
  A-->>F: Queued
  A->>P: Apply onStop
  P-->>A: Read all enabled aliases
  A->>A: Close the task of the disabled alias
  F->>A: Verify on resume or next launch
```

*Figure 4. Queuing, applying and verifying an alias change are separate steps.*

The [manifest](android/app/src/main/AndroidManifest.xml) declares an [activity alias](https://developer.android.com/guide/topics/manifest/activity-alias-element) for each icon. Each points to MainActivity and carries a brandshift.campaign metadata value. The [Kotlin adapter](android/app/src/main/kotlin/dev/iconlab/flutter_seasonal_branding/MainActivity.kt) reads the package’s activities with metadata and disabled components included. The release launcher entries live on aliases. The brandshift://branding link targets MainActivity.

Disabling the component that launched a visible task can disrupt the experience. DONT_KILL_APP concerns the process. It gives no guarantee about what stays on screen. The demo waits for onStop, which can also happen when another activity covers the current one.

I expected that to be enough. Then I accepted an icon, went to the home screen and reopened the app about a second later. It opened and disappeared. Waiting two seconds or more made the problem go away. Android processes the component change after onStop returns, then removes the task that the disabled alias had started. Reopening the app in that gap brings back a task that is about to be removed.

The fix is to close that task myself, right after a successful switch.

```kotlin
val launchedBy = intent.component
if (failure == null && launchedBy in entries.values && launchedBy != entries[id]) {
    finishAndRemoveTask()
}
```

The next launch then starts a new task from the enabled alias. After the change I reopened the app between 0.7 and 1.3 seconds after leaving, four times, and it stayed open each time. The cost is that the shopper returns to the start of the app instead of the screen they left. Android was going to remove that task anyway.

On API 33 and later the demo uses the batch operation in [PackageManager](https://developer.android.com/reference/android/content/pm/PackageManager). Earlier versions enable the destination first, then disable the other entries. That older sequence can be interrupted. The adapter checks that exactly one alias is active. Multiple active aliases produce an unknown state instead of silently trusting the first match.

The queued native operation lives in memory. Flutter persists the requested ID so another session can detect an interruption. A verified component state still tells us nothing about how quickly a particular launcher refreshes pinned shortcuts.

## iOS — one API and a static launch screen

The [Swift handler](ios/Runner/AppDelegate.swift) registers its channel with the implicit Flutter engine alongside generated plugins. It reads alternateIconName, checks supportsAlternateIcons and avoids requesting the same icon twice. For summer_sale it requests AppIcon-summer_sale. Passing nil restores the primary icon. The app checks the reported name again after completion. See Apple’s [alternate icon configuration](https://developer.apple.com/documentation/xcode/configuring-your-app-to-use-alternate-app-icons).

Cold-start testing matters here. During development the simulator showed a black screen even though the build succeeded. The scene manifest referenced Runner.SceneDelegate and the class was missing. Restoring that class fixed the missing delegate. A successful build alone could never verify that the user reached the app.

The storyboard deserves a look too. Mine was still white. In a frame-by-frame recording, the launch faded to white before the green Saudi splash appeared. The storyboard cannot follow a campaign, but it can use the brand color, and that removed the white flash.

## Bridging the native and Flutter frames

```mermaid
flowchart LR
  A[Android system splash with saved theme] --> B[Activity window with cached artwork]
  B --> C[Matching Flutter background]
  C --> D[Flutter UI displayed]
  D --> E[Release native launch background]
```

*Figure 5. The activity prepares the system splash for the next launch and controls the window for this one.*

Android looks up the resource package using R.style.LaunchTheme, which avoids assuming the application ID is the resource namespace. It selects the campaign theme before super.onCreate, sets the window background afterward and releases it in onFlutterUiDisplayed. The sample uses matching solid colors across day, night and Android 12 resource configurations.

That lookup has a second trap. Resource shrinking cannot see a style that is only found by name, so a release build may drop it and fall back to the default theme without an error. The project lists those styles and drawables in [keep.xml](android/app/src/main/res/raw/keep.xml).

The [Android system splash](https://developer.android.com/develop/ui/views/launch/splash-screen) may already have appeared, and a later theme change cannot repaint it. On an Android 15 emulator my first version showed the Saudi icon on the default purple for about 1.6 seconds before turning green. Matching the activity window had not helped, because the system splash was covering it.

Android 12 added a way to prepare the next one. `setSplashScreenTheme` stores a theme that the system uses on the next cold start.

```kotlin
if (Build.VERSION.SDK_INT >= 31) {
    splashScreen.setSplashScreenTheme(themeFor(launchId()))
}
```

The demo calls it after every sync and whenever the activity stops. Each campaign theme sets its own splash background and icon, sized to match the artwork Flutter draws, so the launch keeps one color from the first frame. It remains a saved decision. If a campaign starts while the app is closed, the first launch still shows the previous system splash.

Launcher artwork needed work as well. Plain square images appeared as small tiles inside a white circle. Adaptive icons with a separate background color fill the launcher’s shape.

The Flutter splash uses a frozen local decision for its entire display, with a short demo interval so the artwork can be photographed. A production app can dismiss it as soon as its first useful screen is ready.

## Shipping and checking the result

For a new winter_sale campaign I would register its ID, localize the offer, prepare launcher artwork, add the alias metadata and window resources, add the alternate iOS set and build setting, then verify the Flutter artwork. Ship those assets with the promotion disabled. Enable it for a small compatible audience and expand after checking outcomes.

A server-side kill switch takes effect only after the device processes the update. An offline phone cannot discover an emergency change. A wrong device clock can also shift the schedule. Neither the rule cache nor a timer can guarantee a launcher icon change while the process is dead.

The demo logs requests, resolution, native results and verification locally. In production I would separately count eligible offers, declines, queued operations, failures and verified outcomes. I would merge only the branding parameter into a version-checked template and inspect the diff before publishing. The included dry run only prints a local proposed merge.

Automated tests caught none of the launch problems above. They passed while the app was disappearing on Android and flashing white on iOS. I found those by installing a release build on an Android 15 emulator and a debug build on an iOS 27 simulator, then stepping through recordings of cold starts.

I also tested it on physical devices. That still leaves other launchers and Android 12 and earlier, which use a different alias path below API 33. Automated tests cover exact schedule boundaries, unsupported versions, ties, malformed updates and interrupted operations. Before a production release I would also check real launchers, deep links, pinned shortcuts, upgrades and the iOS alert on physical devices. For the transition itself I would record cold starts in light and dark modes on each device and inspect the frames around Flutter’s first render.

The most useful debugging question is still **who owns the next frame?** The answer tells me what can change now, what must be prepared for the next launch and what should wait for the shopper’s permission.
