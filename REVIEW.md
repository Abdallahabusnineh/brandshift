# Editorial and technical review

The supplied draft covers two generations of an implementation and several proposals. The companion article describes the runnable version separately. Keep historical statements about a production deployment only where the original project provides evidence.

| Point in the supplied draft | Recommended wording or distinction |
| --- | --- |
| “When the campaign ends” | Re-evaluate remaining rules. Only the splash returns to default when none qualify. User-selected icons persist. |
| Server-controlled activation | The original architecture can use Firebase. This project uses JSON fixtures. New native assets still require a release. |
| Automatic announcement versus consent | An announcement followed by an unconditional apply does not offer a decline. The demo asks first and honors declines. |
| Apple guidance | Attribute design guidance to Apple. Treat preview placement, history lifetime and retry policy as implementation choices. |
| Last announced ID | A single last ID and a set of handled IDs have different behavior. The demo remembers each handled campaign until reset. |
| Scheduled transitions | June 15 correctly returns to Summer Sale. A seven-day snapshot needs a refresh within seven days of the illustrated offline launch. |
| Android launch behavior | The system starting window, activity background and Flutter frame are distinct. Shared colors cannot guarantee a flash-free transition. |
| Android icon state | Queued is separate from verified. The adapter requires one enabled alias. Older Android versions can experience partial updates. |
| iOS channel registration | Both generated plugins and the custom channel attach to the implicit engine. Verify the scene delegate class on a real launch. |
| Analytics and deployment | Console events and local dry run only. Rollout percentages, remote writes, analytics ingestion and live server version checks are production recommendations. |
| Coverage | Mocked widget tests exercise state transitions. Physical devices are needed for launcher timing, system alerts, pinned shortcuts and transition footage. |
| Scope of localization | The demo UI is in English. Country targeting and translation are independent. Add localized offer strings for a multilingual release. |

The original five figure captions now have Mermaid diagrams in ARTICLE.md. Export them as images if the publishing platform does not render Mermaid. The prose deliberately avoids a claim that this demo already ran in production.
