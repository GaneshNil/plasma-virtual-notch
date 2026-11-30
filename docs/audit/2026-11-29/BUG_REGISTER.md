# Bug register

**29 November 2026.** Local means the clean [installed-source checkout](</home/ganesh/Projects/Dynamic Island For KDE/plasma-virtual-notch>) at `dc2c8c0`. Public main means the [public revision](https://github.com/GaneshNil/plasma-virtual-notch/tree/532fbd7ddfe041d53b790d0bbdccd156c7f5400e). QML filenames without a prefix are under `package/contents/ui` or its named subdirectory. IDs belong to this audit and are independent of issue numbers embedded in historical comments.

Confirmed describes the stated code defect, test result or mismatch. A consequence qualified as possible has not been observed on the user's desktop. Security reproduction entries use source inspection or synthetic policy tests. No live attack, clipboard read, power change or process takeover was attempted. The notification finding follows KDE's [clear implementation](https://github.com/KDE/plasma-workspace/blob/master/libnotificationmanager/abstractnotificationsmodel.cpp).

## BUG-001 · Public installer leaves the advertised control bridge absent

| Field | Finding |
|---|---|
| Bug ID | BUG-001 |
| Title | Public installer leaves the advertised control bridge absent |
| Severity | High |
| Location | main 532fbd7 · install.sh:27 and :41–99, BackendBridge.qml:15 |
| Evidence | The script provisions the two KPackages and widget configuration. No service or daemon copy/start appears. The QML client targets port 19842. |
| Reproduction | Trace a clean main install in an empty deployment manifest and search for the provider of the QML API. |
| Expected | The declared bridge becomes available or its pages explicitly degrade. |
| Actual | No bridge provider is deployed on the clean path. |
| Root cause | Feature commits added an out-of-process dependency without its installer. |
| Impact | Fresh installs lose brightness, profile, clipboard and gallery functionality. |
| Proposed fix | Bring a reviewed service and client into the same release and check readiness before declaring success. |
| Dependencies | Packaging, unit, QML availability, release lineage. |
| Validation | Fresh install in a disposable Fedora user with no pre-existing service. Verify one owned service and reconciled state. |
| Confidence | Confirmed |

## BUG-002 · Public bridge grants local callers sensitive state and actions

| Field | Finding |
|---|---|
| Bug ID | BUG-002 |
| Title | Public bridge grants local callers sensitive state and actions |
| Severity | High |
| Location | main · backend/control_bridge.py:225,236,252,289 · BridgeHTTPHandler |
| Evidence | Default loopback bind, wildcard CORS response and no identity check before state/action dispatch. |
| Reproduction | Review request entry points and response policies offline. Verify that no principal is established before dispatch. |
| Expected | Only the intended user session can authorize sensitive state and commands. |
| Actual | Code authorizes callers by network reachability alone. Browser access depends on browser and platform policy. |
| Root cause | HTTP transport crosses the desktop session boundary. |
| Impact | Potential clipboard disclosure or settings changes if this separately started version is listening. |
| Proposed fix | Restrict IPC to authorized session users and withhold sensitive state by default. |
| Dependencies | Release branch selection, packaging, transport. |
| Validation | Offline permission-policy test denies a foreign principal and web origin before any provider call. |
| Confidence | Confirmed |

## BUG-003 · Installed credential bootstrap trusts caller-supplied metadata

| Field | Finding |
|---|---|
| Bug ID | BUG-003 |
| Title | Installed credential bootstrap trusts caller-supplied metadata |
| Severity | High |
| Location | local · backend/control_bridge.py:523,554,596 · _validate_request / do_GET |
| Evidence | The bootstrap inspects header metadata and returns a session credential. No OS peer identity participates. |
| Reproduction | Inspect the trust decision against a diagram of TCP peer identity. Use a pure policy mock to validate the replacement. |
| Expected | Authorization identifies the intended user/session or a previously provisioned secret. |
| Actual | A generic local TCP client is indistinguishable at this boundary from the widget by trustworthy credentials. |
| Root cause | Application metadata stands in for a principal. |
| Impact | Potential access by other local callers. Cross-user access and browser compromise were not exercised. |
| Proposed fix | Remove unauthenticated credential delivery. Use user-scoped IPC or private out-of-band provisioning. |
| Dependencies | QML bootstrap, installer, token lifecycle. |
| Validation | Every path returning sensitive state requires the chosen trusted principal. Browser preflight and anonymous bootstrap remain denied. |
| Confidence | Confirmed |

## BUG-004 · PID-file takeover can terminate an unrelated process

| Field | Finding |
|---|---|
| Bug ID | BUG-004 |
| Title | PID-file takeover can terminate an unrelated process |
| Severity | High |
| Location | local · backend/control_bridge.py:120–145 · acquire_pid_lock |
| Evidence | A live PID read from a file receives SIGTERM before any ownership/identity comparison. Ruff F821 flags time.sleep at line 131. |
| Reproduction | Read the takeover branch with a synthetic reused PID. Model signals as a spy in a unit test. |
| Expected | A contender exits or waits without affecting an unrelated process. |
| Actual | PID reuse leads to a signal attempt, then an undefined-name error is swallowed. |
| Root cause | Numeric PID treated as an exclusive lock and identity. |
| Impact | Possible loss of unrelated session work on stale PID reuse. No process was signaled in this audit. |
| Proposed fix | Let systemd supervise one instance. For manual launch use a kernel-held lock. Never signal the recorded PID. |
| Dependencies | Unit, startup and test harness. |
| Validation | Stale, active and simultaneous-start fixtures emit zero termination signals to other PIDs. |
| Confidence | Confirmed |

## BUG-005 · Disabled clipboard still transfers history to every instance

| Field | Finding |
|---|---|
| Bug ID | BUG-005 |
| Title | Disabled clipboard still transfers history to every instance |
| Severity | High |
| Location | local · main.qml:113, BackendBridge.qml:88, control_bridge.py:349,399–408, StatsCard.qml:478 |
| Evidence | Default enableClipboard is false. An isolated fake Klipper with 21 rows returned 15 rows from the aggregate snapshot and received one history call. |
| Reproduction | Invoke the selected get_system_state function with synthetic Klipper data and no view demand. Inspect the default settings path. |
| Expected | Zero history reads outside an enabled, explicitly opened clipboard view. |
| Actual | History is fetched from Klipper and retained in QML during ordinary background refresh. |
| Root cause | Global poll owns a sensitive collection independently of the feature switch. |
| Impact | Private data reaches a continuously running API and UI process unnecessarily. |
| Proposed fix | Remove history from the common snapshot, add explicit opt-in and clear the view model on close/lock. |
| Dependencies | Bridge/client contract, settings and clipboard view. |
| Validation | Fake manager observes zero calls across startup, closed polling and disabled settings. Opening an enabled page makes one scoped read. |
| Confidence | Confirmed |

## BUG-006 · A rotated credential leaves the bridge client in a persistent 401 loop

| Field | Finding |
|---|---|
| Bug ID | BUG-006 |
| Title | A rotated credential leaves the bridge client in a persistent 401 loop |
| Severity | High |
| Location | local · BackendBridge.qml:51,101,122,173 · ensureToken/httpGet/loadState |
| Evidence | Fake XHR returned 401 twice. Both refreshes used the old credential and the available flag stayed true. |
| Reproduction | Seed an old token and run two loadState calls against a fake transport returning unauthorized. |
| Expected | Invalidate stale credentials and recover once after session recreation. |
| Actual | A nonempty credential bypasses bootstrap and any nonzero HTTP status marks the service available. |
| Root cause | Transport reachability and authorization share one flag. No credential invalidation path. |
| Impact | Controls can stop syncing across logout/token regeneration while still appearing available. |
| Proposed fix | Invalidate once, reacquire securely, bound retries and disable until a fresh snapshot arrives. |
| Dependencies | Service identity and credential provisioning. |
| Validation | Rotate fake identity between successful reads. First follow-up recovers once or shows a persistent actionable authorization error. |
| Confidence | Confirmed |

## BUG-007 · Missing or stale hardware state is displayed as actionable

| Field | Finding |
|---|---|
| Bug ID | BUG-007 |
| Title | Missing or stale hardware state is displayed as actionable |
| Severity | High |
| Location | local · BackendBridge.qml:122,173, BrightnessModule.qml:13, PowerProfileModule.qml:13, StatsCard.qml:513,616 |
| Evidence | Brightness falls back to 40 and profile to balanced on null. Failed reads preserve prior values. Widgets bind the values without consistently applying available. |
| Reproduction | Give adapters a null snapshot, then a good snapshot followed by an offline one. Inspect label and dispatch bindings. |
| Expected | Show unavailable or stale and prevent invalid writes until refreshed. |
| Actual | Null produces plausible values and a stale snapshot remains visible as current. |
| Root cause | Provider capability, last success and UI enablement have separate inconsistent rules. |
| Impact | A user can act on the wrong power or display state. |
| Proposed fix | Use explicit unavailable, pending and confirmed states. Bind labels, enabled state and feedback to the same source. |
| Dependencies | Provider schema, setters, page controls. |
| Validation | Null/denied/timeout/removed-device fixtures display no synthetic percentage or profile and dispatch no setter. |
| Confidence | Confirmed |

## BUG-008 · Background polling scans optional services and empty galleries

| Field | Finding |
|---|---|
| Bug ID | BUG-008 |
| Title | Background polling scans optional services and empty galleries |
| Severity | Medium |
| Location | local · BackendBridge.qml:88–98, control_bridge.py:308,349,420 |
| Evidence | Four-second timer ignores open/tab. Empty gallery is the sentinel for both unloaded and loaded-empty. Docker socket checks and fallback pgrep are inside the common snapshot. |
| Reproduction | Inspect timer for two consecutive healthy closed ticks with docker unavailable and gallery empty. |
| Expected | Hidden optional modules stay dormant and a completed empty gallery stays loaded. |
| Actual | Each tick can query services, spawn pgrep and rescan the directory. |
| Root cause | Timer is keyed only to HTTP availability and list length. |
| Impact | Additional wakeups, I/O and private-data handling per widget. |
| Proposed fix | Gate operations by demand, track loaded-empty, subscribe to native state owners. |
| Dependencies | Modules, view visibility, bridge. |
| Validation | Count zero Docker scans and gallery enumerations over 10 closed minutes when dormant. |
| Confidence | Confirmed |

## BUG-009 · QML card and KWin hit rectangles disagree at supported sizes

| Field | Finding |
|---|---|
| Bug ID | BUG-009 |
| Title | QML card and KWin hit rectangles disagree at supported sizes |
| Severity | High |
| Location | local · kwin-script/contents/code/main.js:8,13,23, ui/Island.qml:27, ui/configGeneral.qml:31 |
| Evidence | 700-wide card allowed, expanded hit rectangle is 580 wide. In a Node VM on 800×600, after edge and hold, x=730,y=70 yielded zone 0 on a card spanning x=50…750. |
| Reproduction | Set mock screen 800×600 and card width 700. Move from (400,0) to (400,70) then (730,70). |
| Expected | The card stays open across its visible controls. |
| Actual | KWin emits away and main.qml:152 closes the card. |
| Root cause | KWin hardcodes unrelated geometry and only sees the last zone. |
| Impact | Legitimate interaction collapses the dashboard. Smaller cards can stay open past their edge. |
| Proposed fix | Share actual logical geometry and output identity with KWin. Use one authoritative hit rectangle. |
| Dependencies | Overlay layout, KWin script, user settings. |
| Validation | Min/max widths, animation endpoints, two output origins and 125/150% scale match the visible geometry. |
| Confidence | Confirmed |

## BUG-010 · Expanded overlay can intercept clicks outside the visible notch

| Field | Finding |
|---|---|
| Bug ID | BUG-010 |
| Title | Expanded overlay can intercept clicks outside the visible notch |
| Severity | High |
| Location | local · main.qml:285–296 · overlay Window |
| Evidence | TransparentForInput is removed for the full expanded window, at least 600×540. Standard card width is 380 and there is no explicit input region in this path. |
| Reproduction | In a disposable session open a standard card and use a click counter underneath the transparent margin. Inspect window input region. |
| Expected | Only the visible card intercepts clicks. |
| Actual | The configured input-capable surface extends outside the painted card. Actual compositor dispatch needs the manual test. |
| Root cause | Visual transparency and Wayland input region are managed independently. |
| Impact | Risk of lost tab/window clicks near the top of the display. |
| Proposed fix | Size the input surface to active content or set an explicit synchronized input region. |
| Dependencies | LayerShell/Qt Wayland and KWin coordinates. |
| Validation | Underlying counter receives every margin click, receives no clicks through controls, and regains full input on collapse. |
| Confidence | Probable |

## BUG-011 · Clear notifications passes an empty clear mask

| Field | Finding |
|---|---|
| Bug ID | BUG-011 |
| Title | Clear notifications passes an empty clear mask |
| Severity | Medium |
| Location | local · modules/NotificationModule.qml:77 · clearAll, StatsCard.qml:787 |
| Evidence | Caller uses clear(0). Plasma's clear flags define ClearExpired and the underlying model checks that flag. No flag is set. |
| Reproduction | Follow the button through clearAll into the KDE clear implementation with one expired synthetic entry. |
| Expected | The action clears the defined set and its label identifies that set. |
| Actual | The forwarded empty mask selects no expired entries. |
| Root cause | Numeric zero was assumed to mean clear everything. |
| Impact | Clear control can appear to succeed without clearing history. |
| Proposed fix | Use the supported clear semantics and label them accurately. Handle live/non-closable entries separately. |
| Dependencies | Plasma notification model and role/version support. |
| Validation | Isolated expired, active and resident rows. Verify only eligible rows disappear and selection is stable. |
| Confidence | Confirmed |

## BUG-012 · Unavailable media actions and module-disabled controls stay interactive

| Field | Finding |
|---|---|
| Bug ID | BUG-012 |
| Title | Unavailable media actions and module-disabled controls stay interactive |
| Severity | Medium |
| Location | local · main.qml:28, modules/MediaModule.qml:32, StatsCard.qml:360,438,465 |
| Evidence | Media buttons have pointer handlers with no capability-bound enabled appearance. Network/Bluetooth/adapters remain constructed and setters omit moduleEnabled checks. |
| Reproduction | Bind a player with canGoNext false and toggle off Network in a fixture. Inspect action bindings. |
| Expected | Disabled capabilities are visibly inaccessible and a disabled module cannot dispatch. |
| Actual | Next quietly returns. The wireless handler can still be called from the tile with Network disabled. |
| Root cause | Settings and capability checks generally affect summaries/events, not the whole action surface. |
| Impact | Misleading controls and ignored user preferences. |
| Proposed fix | Apply one feature/capability gate to construction, display and dispatch. |
| Dependencies | Settings, modules, StatsCard. |
| Validation | Disabled-module/capability matrix yields no enabled action and zero provider calls. |
| Confidence | Confirmed |

## BUG-013 · Keyboard navigation reaches pages but misses individual controls

| Field | Finding |
|---|---|
| Bug ID | BUG-013 |
| Title | Keyboard navigation reaches pages but misses individual controls |
| Severity | High |
| Location | local · main.qml:130,290,296, StatsCard.qml:25–58,360–390,575 |
| Evidence | Zero-width host and dwell-only normal entry. Keys.forwardTo handles page navigation. Transport and slider MouseAreas lack tab stops, accessible button/slider actions and keyboard activation. |
| Reproduction | Trace focusable objects from the host to the media controls. Then validate Tab, Space and arrows in nested Wayland. |
| Expected | Keyboard-only users can open, operate every advertised control, then close and restore focus. |
| Actual | Page shortcuts exist but pointer-only actions have no keyboard equivalent. Window focus flags also conflict in intent. |
| Root cause | Custom pointer-only controls and missing accessible entry point. |
| Impact | Core actions are inaccessible to keyboard users. |
| Proposed fix | Add a Plasma shortcut/action, use QQC2 controls, meaningful names, roles and visible focus, and scope key handling to context. |
| Dependencies | Layer-shell focus and QA with Orca. |
| Validation | Complete a media/brightness/clipboard flow using only keyboard, Escape restores previous app focus. |
| Confidence | Confirmed |

## BUG-014 · Clipboard list can extend beyond the visible overlay

| Field | Finding |
|---|---|
| Bug ID | BUG-014 |
| Title | Clipboard list can extend beyond the visible overlay |
| Severity | Medium |
| Location | local · StatsCard.qml:728–747, main.qml:288, Island.qml:35 |
| Evidence | 15 rows × 30 plus 14 × 4 spacing = 506 logical px before header, navigation, margins and Back/Clear. Overlay height 540. The clipboard column has no viewport with scrolling. |
| Reproduction | Populate a synthetic 15-entry clipboard list and inspect total preferred height against the overlay, then render at 100% and 150%. |
| Expected | All entries and navigation are reachable. |
| Actual | Requested height exceeds the surface. Last rows have no scroll interaction. |
| Root cause | Unbounded column inside a fixed-height window. |
| Impact | History entries below the surface are inaccessible. |
| Proposed fix | Bound page height to available output work area and use a list view. |
| Dependencies | Shared page container, model and input area. |
| Validation | First/last entries reachable by mouse wheel, keyboard and at increased font size. |
| Confidence | Confirmed |

## BUG-015 · Queue overflow replaces a more important waiting event

| Field | Finding |
|---|---|
| Bug ID | BUG-015 |
| Title | Queue overflow replaces a more important waiting event |
| Severity | Medium |
| Location | local · components/EventQueue.qml:60–83 · postEvent |
| Evidence | Isolated execution retained four priority-2 items plus one priority-0 arrival after five priority-2 items had been pending. |
| Reproduction | Hold an active priority-3 item, enqueue five distinct priority-2 producers, then a new priority-0 producer. |
| Expected | Top five eligible waiting events survive, or a documented fairness rule applies. |
| Actual | Existing tail is removed before incoming priority is compared. |
| Root cause | Eviction precedes insertion and sorting. |
| Impact | A low-priority activity can suppress a more important pulse. |
| Proposed fix | Deduplicate, insert, sort by priority/time and truncate. Define freshness and preemption rules. |
| Dependencies | Queue and event producers. |
| Validation | Permutation tests preserve top five, deterministic tie handling and expiration. |
| Confidence | Confirmed |

## BUG-016 · Configured activity duration does not affect built-in event producers

| Field | Finding |
|---|---|
| Bug ID | BUG-016 |
| Title | Configured activity duration does not affect built-in event producers |
| Severity | Low |
| Location | local · main.qml:76, components/EventQueue.qml:38, MediaModule.qml:54, NotificationModule.qml:47 |
| Evidence | All built-in postEvent calls supply explicit durations. Queue only uses the configured duration if a producer omits it or passes a nonpositive value. |
| Reproduction | Set activity duration to 10 s in a config fixture and trace a track pulse with explicit 3500 ms. |
| Expected | Preference changes the advertised activity lifetime. |
| Actual | Track, mic and other built-in pulses continue to use their fixed times. |
| Root cause | Preference controls an unused fallback. |
| Impact | The setting gives misleading customization feedback. |
| Proposed fix | Use the setting consistently or document a multiplier and per-event overrides. |
| Dependencies | Config schema, queue, all producers. |
| Validation | Two different preferences yield the expected timer interval for each built-in event type. |
| Confidence | Confirmed |

## BUG-017 · Service executable path ignores non-default XDG data home

| Field | Finding |
|---|---|
| Bug ID | BUG-017 |
| Title | Service executable path ignores non-default XDG data home |
| Severity | Medium |
| Location | local · install.sh:52–55 and backend/virtualnotch-bridge.service:10 |
| Evidence | Installer resolves XDG_DATA_HOME but ExecStart always uses %h/.local/share/virtualnotch/control_bridge.py. |
| Reproduction | Resolve both destinations with XDG_DATA_HOME pointing outside the default path. Compare executable paths. |
| Expected | Unit launches the newly installed artifact in every supported location. |
| Actual | On custom data home it targets a missing or older executable. |
| Root cause | Deployment and launch paths are computed independently. |
| Impact | Broken startup or version skew after upgrade. |
| Proposed fix | Generate one consistent executable path and verify running version before success. |
| Dependencies | Installer, user unit, cleanup. |
| Validation | Temp custom data/config homes pass clean install, upgrade, restart and removal. |
| Confidence | Confirmed |

## BUG-018 · Uninstaller leaves a credential copy and masks removal failures

| Field | Finding |
|---|---|
| Bug ID | BUG-018 |
| Title | Uninstaller leaves a credential copy and masks removal failures |
| Severity | Medium |
| Location | local · uninstall.sh:9–33, control_bridge.py:98–114 |
| Evidence | Cleanup omits ~/.config/virtualnotch/bridge.token. Package/unregister errors are ignored before unconditional completion text. |
| Reproduction | Compare generated file manifest with removal list. Feed a failed package operation into a mocked uninstaller. |
| Expected | All owned credential copies removed and incomplete teardown reported. |
| Actual | Configuration token remains and failure can be reported as complete removal. |
| Root cause | Cleanup is path-based with no verified manifest or postconditions. |
| Impact | Stale sensitive files and confusing recovery/upgrade. |
| Proposed fix | Track owned artifacts and return actionable failure after postchecks. Preserve unrelated user files. |
| Dependencies | Runtime dir, KConfig, unit and KPackage. |
| Validation | On empty, full and partial fixtures, teardown twice is idempotent and injected failure is visible. |
| Confidence | Confirmed |

## BUG-019 · Brightness response can disagree with the requested hardware write

| Field | Finding |
|---|---|
| Bug ID | BUG-019 |
| Title | Brightness response can disagree with the requested hardware write |
| Severity | Low |
| Location | local · backend/control_bridge.py:454–469 · set_system_brightness |
| Evidence | With fake max=100, an accepted input 0 called setBrightness(1) but returned HTTP 200 and brightness_pct=0. |
| Reproduction | Run the pure setter with zero against a fake D-Bus interface recording its argument. |
| Expected | Response reports effective/observed level or rejects unsupported requests. |
| Actual | Applied and returned values differ. Ordinary UI currently clamps to at least 1%. |
| Root cause | Response echoes input before readback or conversion. |
| Impact | API integrations and readback may disagree even after apparent success. |
| Proposed fix | Respect device minimum, validate types, return observed effective percentage. |
| Dependencies | PowerDevil profile and slider limits. |
| Validation | Cover minimum, fractional device steps, bools, denied and disappeared backlight. |
| Confidence | Confirmed |

## BUG-020 · README points users to another repository and an obsolete runtime model

| Field | Finding |
|---|---|
| Bug ID | BUG-020 |
| Title | README points users to another repository and an obsolete runtime model |
| Severity | Medium |
| Location | both · README.md:28,44,49,93,115,119 |
| Evidence | The install example clones wnibraj, the prose says no separate process and lists two components. Installed local unit is active and service is part of local packaging. UI loads art from player URLs. |
| Reproduction | Follow the documented clone target and compare stated prerequisites, data flows and active processes with the audited fork. |
| Expected | Users can reproduce the audited version and understand its privacy and deployment model. |
| Actual | Instructions lead to the upstream project and omit the helper and optional private QML imports. |
| Root cause | Documentation predates the modular fork. |
| Impact | Wrong installation and inaccurate expectations about network, resources and support. |
| Proposed fix | Align README, demo assets and support matrix with the release hash and actual behavior. |
| Dependencies | Release branch and installer. |
| Validation | In fresh VM a reader reaches intended release using only README and can diagnose each unavailable module. |
| Confidence | Confirmed |

## BUG-021 · Output selection differs between cursor detector and overlay

| Field | Finding |
|---|---|
| Bug ID | BUG-021 |
| Title | Output selection differs between cursor detector and overlay |
| Severity | Medium |
| Location | local · kwin-script/contents/code/main.js:25 and main.qml:311 |
| Evidence | KWin centers on activeScreen and broadcasts to all widgets. On reattach the surface explicitly takes Qt.application.screens[0]. |
| Reproduction | Simulate output B active after reattaching to A. Evaluate the top-edge motion on B and identify target instance. |
| Expected | Only the chosen output and its widget react. |
| Actual | Nothing in the message identifies the output. A zone on B can affect a surface on A. |
| Root cause | No shared per-output state or target identity. |
| Impact | Unexpected opening/collapse on multi-monitor desktops. Physical monitor test pending. |
| Proposed fix | Publish one output selection policy and instance ID, clear stale zone on hotplug. |
| Dependencies | KWin geometry and layer-shell placement. |
| Validation | Mixed scale, negative origins, dock/undock and active window on opposite display pass. |
| Confidence | Confirmed |

## BUG-022 · Wallpaper feedback precedes application and interrupted transitions can lose the latest result

| Field | Finding |
|---|---|
| Bug ID | BUG-022 |
| Title | Wallpaper feedback precedes application and interrupted transitions can lose the latest result |
| Severity | Medium |
| Location | local · main.qml:50–72, components/WallpaperTransition.qml:147,159,453 |
| Evidence | The pulse is posted during selection. A shared finishCallback is overwritten on each selection, and a previous cleanupTimer may still set isRunning=false. |
| Reproduction | Give a fake setter a failure, then select a second image within the previous transition's cleanup period. Trace the callback slot/timer. |
| Expected | One owned transition per request and accurate final feedback. |
| Actual | First pulse is emitted before success. Older cleanup can hide a newer transition; timing-specific visual effect remains unmeasured. |
| Root cause | Animation lifetime, user intent and confirmed wallpaper share mutable global fields. |
| Impact | Wrong success impression or flashing when selections change quickly. |
| Proposed fix | Use request IDs and cancel/replace animation and cleanup together. Report actual operation result. |
| Dependencies | Wallpaper gallery, bridge, effect window. |
| Validation | Three rapid selections plus failed setter leave last accepted wallpaper indicated and overlay cleaned up exactly once. |
| Confidence | Confirmed |

## BUG-023 · Bridge test discovery mutates credential storage

| Field | Finding |
|---|---|
| Bug ID | BUG-023 |
| Title | Bridge test discovery mutates credential storage |
| Severity | Medium |
| Location | local · tests/test_bridge_security.py:17 and backend/control_bridge.py:98–117 |
| Evidence | Importing the backend executes credential provisioning. Tests create a real HTTP listener on a fixed port and authenticated state can access session services. |
| Reproduction | Read imports before test discovery and trace module-level side effects. Verify with mocked filesystem and fake providers. |
| Expected | Discovering unit tests is side-effect free and every test uses isolated synthetic state. |
| Actual | Ordinary import writes credential copies even if no test method runs. |
| Root cause | Process bootstrap is at module scope and the tests share production defaults. |
| Impact | Developer test runs can affect a real session or use private data. |
| Proposed fix | Make initialization explicit, inject providers, use a private temporary runtime and ephemeral ports only where needed. |
| Dependencies | Credential management, test fixtures. |
| Validation | Test discovery records zero filesystem mutations and no bus/network calls. |
| Confidence | Confirmed |

## BUG-024 · Startup can report an active installation after required services failed

| Field | Finding |
|---|---|
| Bug ID | BUG-024 |
| Title | Startup can report an active installation after required services failed |
| Severity | Medium |
| Location | local · install.sh:75–93,129–136 · registration and final status |
| Evidence | Fallback KWin load/start suppresses errors and systemctl enable/restart only warns. Final success depends on creating/configuring the applet. |
| Reproduction | Feed mock service restart failure plus successful widget registration into the installer decision flow. |
| Expected | Report failed or degraded capabilities and offer a recoverable install state. |
| Actual | Installer can announce active while hover or helper-backed controls are unavailable. |
| Root cause | Independent stages lack final verification and rollback. |
| Impact | Partial deployments are difficult to detect and repair. |
| Proposed fix | Preflight, stage files, verify actual helper load and service health, roll back owned changes or report exact incomplete stage. |
| Dependencies | KPackage, service unit, Plasma scripting. |
| Validation | Inject failure after each stage, validate previous working config/versions and truthful exit status. |
| Confidence | Confirmed |

## BUG-025 · Stale geocoding results can overwrite the user's new city

| Field | Finding |
|---|---|
| Bug ID | BUG-025 |
| Title | Stale geocoding results can overwrite the user's new city |
| Severity | Medium |
| Location | local · main.qml:221,245–264 · getJson / refreshWeather / onWeatherCityChanged |
| Evidence | City change drops coordinates but leaves weatherBusy and previous request alive. Callback writes coordinates without checking city identity. |
| Reproduction | Delay geocoding A, switch to B, deliver A's response, trace the next forecast URL. |
| Expected | Only B's response can update the weather shown for B. |
| Actual | A can write its coordinates after the reset and fetch the old forecast under B's label. |
| Root cause | No request generation or cancellation on configuration changes. |
| Impact | Weather can stay assigned to the wrong city until another reset. |
| Proposed fix | Tag requests with generation/city, cancel or ignore stale callbacks and preserve last-good timestamp only for valid forecast. |
| Dependencies | Weather QML, config, fake transport. |
| Validation | Out-of-order A/B replies always produce B or explicit unavailable state. |
| Confidence | Confirmed |

## BUG-026 · External tab and open-state contract is incomplete

| Field | Finding |
|---|---|
| Bug ID | BUG-026 |
| Title | External tab and open-state contract is incomplete |
| Severity | Medium |
| Location | local · backend/control_bridge.py:274,697, main.qml:121,278, package/contents/config/main.xml:8 |
| Evidence | Toggle writes open and activeTab to config, accepts any integer, and reports success without counting widgets. The schema lacks both keys and root owns a separate open flag. |
| Reproduction | Compare persisted key names with schema and trace requesting a different tab twice while hover already equals 3. |
| Expected | Only valid tabs succeed and action reports actual instance/open state. |
| Actual | No reliable acknowledgement or authoritative shared open/tab state. A hover transition can coincidentally open the card. |
| Root cause | Transient commands are encoded as persistent configuration values. |
| Impact | External caller may receive success while nothing changed. |
| Proposed fix | Use typed bounded tab command, target instance, explicit open/close and acknowledgement. |
| Dependencies | KWin/app IPC, config and StatsCard navigation. |
| Validation | Test tabs 0–3, invalid indices, repeated requests and zero/multiple matching instances. |
| Confidence | Confirmed |

## BUG-027 · Slow or failed HTTP requests can complete the same callback twice

| Field | Finding |
|---|---|
| Bug ID | BUG-027 |
| Title | Slow or failed HTTP requests can complete the same callback twice |
| Severity | Medium |
| Location | local · components/BackendBridge.qml:62–83,105–132 · ensureToken/httpGet |
| Evidence | Both DONE with status 0 and onerror call the callback. Isolated simulated Qt event sequence produced two state requests from one failed bootstrap. |
| Reproduction | Feed DONE(0) followed by error into a fake XHR for a single bootstrap. Count continuation calls. |
| Expected | One completion per request, and failed authentication stops downstream work. |
| Actual | Multiple completion paths continue to unauthenticated state requests. |
| Root cause | No once-only completion guard and no short circuit on an empty credential. |
| Impact | Redundant requests and ambiguous pending/error UI after disconnect. |
| Proposed fix | Centralize terminal handling, abort on an empty credential, bound retries. |
| Dependencies | Qt XHR adapter, service recovery. |
| Validation | Both event orderings, abort and timeout each complete exactly once. |
| Confidence | Confirmed |

## BUG-028 · RAM label uses decimal units for a binary conversion

| Field | Finding |
|---|---|
| Bug ID | BUG-028 |
| Title | Memory usage shown in GiB is labeled GB |
| Severity | Low |
| Location | Local package/contents/ui/StatsCard.qml:289, RAM StatRow value binding |
| Evidence | Read-only ksystemstats returned 8,603,811,840 bytes. Dividing by 1,073,741,824 produces 8.0 to one decimal, while the decimal value is 8.6 GB. |
| Reproduction | Evaluate the row's formatter with 8,603,811,840 as the synthetic sensor value. |
| Expected | 8.0 GiB or 8.6 GB, according to the chosen unit convention. |
| Actual | Formatter yields 8.0 GB. |
| Root cause | A binary divisor is paired with a decimal suffix. |
| Impact | Users comparing memory values with another monitor see an unexplained difference. |
| Proposed fix | Use a locale-aware quantity formatter or pair the divisor with the correct unit. |
| Dependencies | StatRow formatting, libksysguard sensor metadata, VN-08. |
| Validation | Use 1,000,000,000 and 1,073,741,824 bytes as fixtures and verify the localized value and suffix. |
| Confidence | Confirmed |
