# Architecture review

**Baseline · 29 November 2026.** Source references without a revision point into the [installed-source checkout](</home/ganesh/Projects/Dynamic Island For KDE/plasma-virtual-notch>) at `dc2c8c084931ad0d0ff92c3f60be07baeecb185b`. The workspace holding these reports contains GitHub main at `532fbd7`. Its source line numbers differ. The public branch and the installed branch share an ancestor, package IDs and file names. They have different service lifecycles.

## Runtime topology

```mermaid
flowchart TD
  Pointer[Pointer in the Wayland session] --> K[KWin cursorPosChanged]
  K -->|zone boundary only via D-Bus evaluateScript| PS[plasmashell]
  PS -->|writeConfig hover and reloadConfig| R[Invisible PlasmoidItem in main.qml]
  Pref[Plasma configuration pages and General KConfig group] --> R
  R -->|open and model bindings| I[Island in top layer-shell Window]
  I --> C[StatsCard and WallpaperCard]
  R --> Q[EventQueue]
  Q -->|priority, text, expiry| I
  R --> M[QML modules in plasmashell]
  M -->|events| Q
  M <--> N[Plasma PA, MPRIS, Notifications, Plasma NM, BluezQt]
  N <--> S[Audio server, players, notification manager, NetworkManager, BlueZ]
  R <--> KS[ksystemstats Sensors]
  R <-->|city lookup and current forecast via HTTPS| W[Open-Meteo]
  C -->|actions through host| M
  C --> B[BackendBridge QML XHR]
  U[systemd user service] --> H[Python threaded HTTP server on loopback]
  B <--> H
  H <-->|session D-Bus| P[PowerDevil, Klipper, PlasmaShell]
  H <-->|system D-Bus| PP[tuned-ppd or power-profiles-daemon, NetworkManager, BlueZ]
  H --> F[Wallpaper directory and helper, Docker socket or pgrep]
  C --> T[Bottom layer wallpaper transition Window]
  T -->|finish callback via main.qml| B
```

## Lifecycle and ownership

1. **Install.** The local installer checks command availability, reads the Plasma lock state, copies the daemon into the package and user data directory, upgrades or installs two KPackages, enables the KWin script and configures the user service. It discovers matching sensor IDs with ksystemstats. Plasma scripting adds an instance to the first panel or desktop if needed, writes General settings and reloads existing instances. Failed late stages can leave earlier stages applied. The creation of the service, its executable and its token constitutes a separate deployment from the widget. See `install.sh:26–133`.
2. **Startup.** The enabled systemd unit runs a user process independent of the lifetime of any applet. The Python module initializes credentials even on import, then acquires its PID file, binds its fixed IPv4 loopback port, serves threaded requests and handles termination. Removing just a panel applet does not invoke the uninstaller. One independently instantiated QML bridge timer exists per widget. The QML root constructs module objects, the top overlay and a second, normally hidden wallpaper window. A zero-width representation hosts the applet inside Plasma.
3. **Configuration.** KConfigXT declares typed entries under General in `package/contents/config/main.xml`. `config.qml` registers three preference pages. Their `cfg_*` aliases map controls to keys. Bindings on `Plasmoid.configuration` restore sizes, colors, module switches, city and timing. General settings also store sensor IDs, a secret and transient hover. `activeTab` and `open` written by the external toggle have no entries in this schema. QML owns its own `open` boolean and tab index. Centralize durable settings separately from session state.
4. **Display changes.** A 1.5 s timer remaps the overlay to `Qt.application.screens[0]` after visibility or screen changes. KWin samples `workspace.activeScreen.geometry` on pointer motion. Neither side exchanges an output identity. The reattach path watches screen/visibility signals. Suspend/resume without such a signal requires a separate test. Rectangles use logical coordinates. Fractional scaling does not by itself imply a physical/logical conversion error.
5. **Update/remove.** Local upgrade recopies the executable and restarts the unit. Uninstall attempts to remove widget instances, the KWin script/flag, both packages, data/runtime files and the user service. It overlooks the persistent configuration token and suppresses removal failures. No manifest, transaction or rollback exists. GitHub main deploys only the widget and script. A clean public install has no managed bridge even though its UI targets the same port.

## From input to a visible result

| Input | Path | Feedback and limits |
|---|---|---|
| Approach, dwell, leave | KWin `check` calculates horizontal distance from output centre and vertical distance from its top. Zone 3 starts QML dwell (600 ms default), zone 2 holds, zone 1 cancels/closes and allows slide-away, zone 0 closes. `send` writes all matching applets on change. | Expanded overrides queued activity, which overrides compact. A separate near-zone offset/opacity animation hides a closed island. Coarse fixed zones and full window input flags can disagree with the painted area. |
| Track/volume/mic/notification/charging event | Native model or sensor → enabled module event → `EventQueue.postEvent` → property bindings on Island. | Same producer refreshes its timer. Higher priority preempts immediately and replaces the active item. Other producers are sorted and capped at five pending. Expiry drains the list even while expanded. No absolute expiry for waiting items. |
| Audio or media press | Dashboard → AudioModule preferred sink/source write, or MediaModule calls current player capability-guarded methods → model updates. | Native change notifications feed labels and compact status. Capability checks occur primarily in handlers. Player-less controls can still look active. |
| Radio press | Dashboard → PlasmaNM Handler or BluezQt Manager → native service → QML properties. | Setting writes avoid HTTP. The Python snapshot also reads radio status, creating two owners for similar data. The quick actions do not enumerate APs or manage individual devices. |
| Drag brightness / cycle power | MouseArea → adapter → authenticated JSON POST → Python D-Bus setter → response updates bridge → periodic snapshot reconciles. | No causal sequence or final hardware readback at setter boundary. External changes usually wait for the four-second cycle. Repeated drags can issue overlapping operations. |
| Clipboard / notification list | Clipboard comes from the Python snapshot of Klipper. Copy/clear goes via POST. NotificationModule projects up to six model rows and sends row actions directly. | Clipboard copy returns to overview even on failure. Notifications read model changes locally. Clear passes an empty flag mask. |
| Wallpaper | Backend scans one directory → filtered list → grid delegate → selected transition preloads and animates images → finish callback requests the actual apply via helper or Plasma utility → next state read. | Applying and showing a preview are distinct. The title pulse precedes acknowledgement. Current file is parsed from the first matching applet configuration line irrespective of output/activity. |
| Weather | Configured city → geocoding → cached in-memory coordinates → current forecast → compact icon/temperature, with CPU fallback. | Scheduled every 15 min and on retry. Unversioned callbacks can outlive a city change. No city means no weather requests. Album art can independently cause network I/O. |
| External tab request | Validated integer → Python composes Plasma script → General keys → QML configuration listener and dwell path. | Position/state have multiple writers. On unchanged hover or tab there need not be a change signal. Caller gets success for script completion, including when no widget matched. |

## Component inventory

Paths below are relative to the installed-source checkout. Filename location shorthand `ui/` means `package/contents/ui/`.

| File(s) | Ownership and external dependency |
|---|---|
| `package/metadata.json`, `kwin-script/metadata.json` | Plasma/Applet and KWin/Script IDs, minimum API/metadata, version 2.0.0 locally. |
| `ui/main.qml` | Composition root, context host, configuration, sensors, weather XHR, dwell, screen remap, top window and transition coordinator. Plasma, Kirigami, libksysguard and layer-shell-qt. |
| `ui/Island.qml`, `ui/StatRow.qml`, `ui/Equalizer.qml` | Shape and state hierarchy, text/rim/content, metric row/value/fraction, five pseudorandom timed bars. Bars indicate player status without measuring audio amplitude. |
| `ui/StatsCard.qml` | Four pages, navigator, keyboard handler, swipe surface, stats formatting, all quick controls and two nested lists. Views and actions depend on the entire host object. |
| `ui/WallpaperCard.qml`, `ui/components/WallpaperTransition.qml` | Search, current selection, effect chooser, eager four-column image delegates. Separate click-through bottom-layer window owns image loading, animations and deferred callback. |
| `ui/components/EventQueue.qml`, `BackendBridge.qml` (same directory) | Bounded priority queue plus expiry timer. Independently, QML HTTP client handles bootstrap, snapshots, polling and command callbacks. |
| `ui/modules/BaseModule.qml` | Item with host, enabled flag, module ID, priority, signal and metadata. Module construction is eager. Producers generally call host.eventQueue directly. |
| `MediaModule`, `MicrophoneModule`, `AudioModule` in `ui/modules/*.qml` | Current MPRIS player, track events and transport. Pulse source/source-output filtering of monitors, corked or ignored streams. Preferred microphone and speaker volume/mute. The latter two import private Plasma PA bindings. |
| `NetworkModule`, `BluetoothModule`, `NotificationModule` | Plasma NM wireless state and toggle. BluezQt adapter blocking and connected-device count. Plasma notification model roles, count, six-row projection, close and default action. |
| `BatteryModule`, `BrightnessModule`, `PowerProfileModule`, `DockerModule` | Charge/percentage events from host sensors. Backlight adapter, three-profile cycling, daemon status from bridge. Docker has no management command. |
| `package/contents/config/{config.qml,main.xml}`, `ui/config{General,Appearance,Modules}.qml` | Category registration, schema/defaults, geometry/timing/city, colors/opacity and feature switches. USB and clipboard keys exist outside the module settings UI. |
| `kwin-script/contents/code/main.js` | Compositor-side cursor observer. Only changes of zone issue D-Bus calls. The top-edge test runs for every cursor movement. |
| `backend/control_bridge.py`, `package/backend/control_bridge.py`, `backend/virtualnotch-bridge.service` | Canonical and packaged copies of Python server, byte-identical at audit. Stdlib HTTP, dbus-python, optional Docker and wallpaper utility. Service runs the separate copy in the user data directory. |
| `install.sh`, `uninstall.sh` | Per-user provisioning/removal through KPackage, systemd, Plasma scripting and kwriteconfig6. No root required. |
| `tests/test_bridge_security.py` | Handler contract tests using a real fixed-port listener and importing code with filesystem side effects. Contains no compositor tests. |
| `tools/preview.qml`, `tools/demo.qml`, `tools/render-screenshots.sh`, `tools/render-demo-gif.sh` | Sample scene, scripted demonstration and offscreen QML launchers. GIF path also uses ffmpeg. Fixtures are older than the four-page UI. |
| `README.md`, `LICENSE`, `.gitignore`, `docs/demo.gif`, `docs/screenshots/notch-{idle,card,mic,music}.png` | Usage, licensing, exclusions and historical fixtures. Rendered media is illustrative. |
| Eight pre-existing local `docs/audit/*.md` | Earlier architecture, features, bugs, tests, executive report, fix changelog, tracker and implementation final report. These describe earlier points in history. Their assertions require revalidation against the deployed files. |

## Architectural decisions

Keep the local native modules as adapters and preserve a single MPRIS owner. Split the large dashboard by the four existing page boundaries after capturing behavior. Pass each page its specific model and action methods. Use optional Loaders around imports so an absent optional service/plugin degrades its page. Split controller availability from service capability, observed value, pending request and failure. Drive clipboard, wallpaper and Docker work from actual demand.

Keep one systemd-owned helper only where QML lacks a maintained integration. A user-session D-Bus service removes network exposure and simplifies process discovery, while a user-private socket can explicitly verify the peer UID. Both still require a declared same-user trust assumption. A same-UID process can normally call desktop services directly. Prototype QML compatibility on both supported versions before replacing the transport. A small interim repair to existing credential delivery is lower release risk.

Give the overlay one output, one geometry publisher and an input region corresponding to the active card. Keep cursor position in KWin and send ephemeral zone transitions with output and instance identity. Retain KConfig for preferences. Validate the geometry/IPC design in a nested session before adding monitor policies or a global shortcut. [KWin scripting API](https://develop.kde.org/docs/plasma/kwin/api/) · [Plasma scripting API](https://develop.kde.org/docs/plasma/scripting/api/)

## Installed bridge contract

The base URL is fixed in BackendBridge.qml:15. This inventory describes route semantics for maintainers. Policy validation precedes normal dispatch. The handler returns JSON. The client expects 200 for success and often discards a structured error in favor of the HTTP status.

| Operation | Payload or result | Actual backing system and limits |
|---|---|---|
| GET health | Public service readiness metadata | Liveness only. It does not establish that each platform service is ready. |
| GET auth/token | Bootstrap credential | Local application metadata check. The intended session identity is not established at the socket layer. |
| GET state | services_available, power_profile, brightness_pct, clipboard_history, wifi_enabled, bt_powered, docker, current_wallpaper | Aggregates session and system buses, files and process/socket probes. Unknown provider values may be null with HTTP 200. |
| GET wallpapers | wallpapers with name, filename, path, url plus current_wallpaper | Scans configured directory. Current selection comes from Plasma config. |
| POST set_brightness | pct → ok and brightness_pct | Legacy PowerDevil BrightnessControl; clamps lower bound on write. No readback in setter. |
| POST set_power_profile | profile → ok and power_profile | System bus ActiveProfile property, with service/policy denial returned as an error. Does not discover supported profile list. |
| POST copy_clipboard / clear_clipboard | text → ok and length / empty object → ok | Klipper setClipboardContents and clearClipboardHistory. Clipboard history is destructive to clear. |
| POST set_wallpaper | path → ok and path, optionally method | Real path containment, allowlisted extension, helper or Plasma utility. Exit status measures command success; user-visible result depends on the target output. |
| POST toggle_island | tab (default 3) → ok and tab | PlasmaShell.evaluateScript writes keys for every matching widget. No matched-instance count. |

All route names above sit beneath /api/. The Python handler distinguishes bad JSON/fields (400), unauthorized (401), denied (403), missing paths/routes (404), wrong method (405), oversized input (413), unsupported content type (415), provider/internal failures (5xx). Support varies by route. POST clients should use JSON objects. CPU/RAM/uptime come from ksystemstats directly in QML, separate from this API. Webcam, audio stream control, Wi-Fi writes, Bluetooth writes and MPRIS transport have no bridge write endpoints. The UI uses native QML adapters for the implemented audio/radio/media actions. A failed or absent helper need not disable those adapters.
