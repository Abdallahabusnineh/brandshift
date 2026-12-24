# Article figures

PNG files are 1400 px wide, for upload to Medium. The SVG sources are drawn by [source/build.py](source/build.py).

| File | Goes under | Caption | Alt text |
| --- | --- | --- | --- |
| figure-1.png | Who controls the next frame? | The launcher, native launch surface and first Flutter frame have different owners. | Vertical flow from the home screen icon and OS launch surface, through the native window, to the Flutter splash, home screen and optional icon offer. |
| figure-2.png | One deterministic decision | Rule order does not decide the winner. | Decision flow. Unusable rules or no matches lead to default branding. Otherwise the winner is chosen by priority, then specific market, then ID. |
| figure-3.png | Cache the rules and prepare Android’s next launch | The native schedule is a projection of the same rules Dart evaluates. | Synced rules are validated and cached, then split in two. Dart resolves the current time, while Android receives a saved list of changes and reads the latest step at launch. |
| figure-4.png | Android: changing the alias after the activity stops | Queuing, applying and verifying an alias change are separate steps. | Sequence between shopper, Flutter, activity and Android. The request is queued, applied in onStop, the old task is closed, and the icon is verified on resume or next launch. |
| figure-5.png | Bridging the native and Flutter frames | The activity prepares the system splash for the next launch and controls the window for this one. | Vertical flow from the Android system splash to the activity window, the first Flutter frame, the displayed Flutter UI and the released launch background. |
| table-1.png | One deterministic decision | One schedule resolves differently by date, app version and market. | Table for June 2027. Jordan on v3.0.0 sees Summer Sale on June 1, Anniversary on June 10 and 12, Summer Sale on June 15 and the default on June 21. Jordan on v2.0.0 sees Summer Sale until June 21, then the default. The UAE and Saudi Arabia always see the default. |
| table-2.png | Giving the user a choice | Four pieces of information that can disagree. | Table of four questions with examples. The qualifying campaign is summer_sale, the cached rules are the validated June schedule, the request is a change to summer_sale awaiting verification, and the platform reports default, summer_sale or unknown. |
