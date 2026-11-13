# Engineering Audit Report: KDE Plasma Virtual Notch / Dynamic Island

## 1. Executive summary

The project is a visually polished prototype. The island, card and animation code is well structured, and the in-process integrations (audio, MPRIS, notifications, sensors, Wi-Fi and Bluetooth plugins) go straight to the real Plasma components. It is **not ready for production use**. The main reasons:

1. **The Python backend is never started by anything in the repository**, yet brightness, power profile, clipboard and wallpaper features depend on it (BUG-008).
2. **The backend is an unauthenticated HTTP service with `Access-Control-Allow-Origin: *`**. It returns the user's clipboard history to any caller and accepts cross-origin `text/plain` POSTs without a preflight (BUG-001, confirmed in the sandbox).
3. **The UI claims success without checking it.** Brightness and power profile show values that are never read back from the system, and failed writes are not rolled back (BUG-010, BUG-011, BUG-012).
4. **The KWin hover script and the QML disagree about geometry.** Hover zones are hard-coded at 390x470 while the Wallpapers tab is up to 560 px wide, so the card can close under the cursor (BUG-025).
5. Documentation and packaging were not updated for the 13 commits added on top of the upstream project (BUG-043, BUG-045).

What I could not do: run anything on your Fedora 45 / Plasma 6.8.2 machine. Every runtime statement about Plasma, D-Bus, sensors and hardware is therefore **UNTESTED**, and no UI or hardware feature is marked as working. The counts below follow from that rule.

| Metric | Count |
|---|---|
| Bugs listed | 47 (P0 1, P1 2, P2 14, P3 30) |
| Confirmed bugs (reproduced in sandbox) | 5 |
| High-confidence code defects | 31 |
| Suspected bugs (need runtime check) | 11 |
| Feature rows | 68: PASS 4, PARTIAL 7, FAIL 7, MOCK 1, MISSING 8, UNTESTED 41 |
| Executed tests | 17: passed 8, failed 9, untested 0 |
| Manual tests for the target | 28 (all untested; 14 change system state or install packages) |

## 2. Repository and commit information

| Item | Value |
|---|---|
| Repository | `https://github.com/GaneshNil/plasma-virtual-notch` |
| Branch | `main` |
| Commit audited | `532fbd7ddfe041d53b790d0bbdccd156c7f5400e` ("style: finalize WallpaperCard formatting") |
| History available | 17 commits. 4 by `wnibraj` (2026-11-09, the upstream project), 13 by `GaneshNil` (all dated 2026-11-13) |
| Working tree | Clean in my clone. |
| Source size | about 3,600 lines of QML, Python, JS, shell, XML and JSON (excluding docs and images) |

**Important limitation.** I audited a fresh clone of GitHub `main`, not the checkout open in your IDE, which I cannot see. Any uncommitted local changes, your local `~/bin/set-dynamic-wallpaper.sh`, and any autostart entry for the backend on your machine are **unknown to me**. If they exist, BUG-008 and BUG-016 may not show up on your system, but they still would on any other.

Recent history shows how the gaps arose. The KWin script (`main.js`) has not changed since the first upstream commit `910e756`, while the QML geometry changed in the fork. `install.sh` was last touched in `f912457`, before the backend arrived in `aa58ce3`. `README.md` was last updated upstream in `ea60a81`.

## 3. Environment compatibility

Target: Fedora 45, Plasma 6.8.2 (Wayland), Qt 6.11.2, PipeWire 1.6.11, kernel 7.2.11, Dell 15 D15260, Intel Core Ultra 5 225H, Arrow Lake-P iGPU.

| Area | Assessment |
|---|---|
| Qt version | README requires Qt 6.7+; the code uses `Rectangle.topLeftRadius` (6.7), `MultiEffect` (6.5) and `Shape.CurveRenderer` (6.6). Consistent with 6.11.2 by the documentation I know; **not run**. |
| Private Plasma plugins | The widget imports `org.kde.plasma.private.volume`, `.mpris`, `.battery`, `org.kde.notificationmanager`, `org.kde.bluezqt`, `org.kde.plasma.networkmanagement`, `org.kde.ksysguard.sensors` and `org.kde.layershell`. The private ones carry no stability promise. **I could not verify them against Plasma 6.8.2.** The `private.battery` import is unused (BUG-040). |
| D-Bus names | Power profile is the same for power-profiles-daemon and tuned-ppd (Fedora ships tuned-ppd by default in recent releases). Brightness and Klipper names are **unverified** on 6.8.2 (BUG-015). |
| Python | The backend needs `dbus-python` (Fedora package `python3-dbus`), which is not declared (BUG-014). |
| Sensors | `cpu/all/averageTemperature`, `memory/physical/*` and `os/system/uptime` are standard ksystemstats ids. GPU, battery, fan and SSD ids are discovered by the installer. Whether ksystemstats exposes a GPU temperature for Arrow Lake-P is unknown; a missing one would give a permanent 'sleeping' row (BUG-031). |
| Compositor | The overlay uses layer-shell with the `OnDemand` keyboard mode; behaviour with KWin 6.8 focus rules is **untested** (BUG-029). |
| Multi-monitor | Single screen only (BUG-026). Your 1920x1080 laptop display is the supported case. |

## 4. Architecture overview

See `ARCHITECTURE_REVIEW.md` for the diagram, lifecycle table, duplicated responsibilities and the recommended design. In short: an invisible plasmoid hosts a layer-shell overlay window; a KWin script reports the cursor zone through plasmashell's `evaluateScript` and a config write; modules wrap Plasma's QML plugins; and a separate Python HTTP bridge (not started by the repo) handles brightness, power profile, clipboard and wallpapers.

## 5. Existing functionality

Facts taken from reading the code:

- Three visual states (compact, activity pulse, expanded card) with a four-tab card: Stats, Media, Controls, Wallpapers (`Island.qml`, `StatsCard.qml`).
- Hover-driven behaviour (slide away, open after a dwell) driven by `kwin-script/contents/code/main.js`.
- Live system stats from ksystemstats (9 metrics), MPRIS media display and controls, microphone-in-use detection, notification pulses, master and mic volume, Wi-Fi and Bluetooth tiles, Open-Meteo weather.
- Through the bridge: brightness, power profile cycle, Klipper history/copy/clear, wallpaper gallery with search and apply.
- A native settings UI (General, Appearance, Modules) backed by a kcfg schema.
- Installer, uninstaller and offscreen preview renderers.

## 6. Verified working features

Only what was executed in the sandbox:

- `control_bridge.py` compiles, starts, binds to `127.0.0.1` and routes requests (T-001, T-007).
- `package/metadata.json`, `kwin-script/metadata.json` and `main.xml` are well-formed (T-002, T-003).
- `install.sh`, `uninstall.sh` and `tools/*.sh` pass `bash -n`; the KWin script passes `node --check` (T-004, T-005).
- All 7 endpoints called by the QML have handlers (T-016).

No UI feature or hardware feature is classified PASS, because none could be run.

## 7. Partially working features

Per the matrix (7 rows): the activity pulse system (duplicates, unbounded queue, battery pulse), multi-monitor (screen 0 only), missing-sensor handling, track-change pulse, volume pulse, notification list panel, current-wallpaper detection.

## 8. Broken features

Proven by the code or by an exhaustive search (statuses `FAIL`, 7 rows):

- Backend start and supervision (BUG-008).
- Backend access control (BUG-001, 002, 003).
- Brightness and power-profile read-back and hardware sync (BUG-012).
- QML/KWin geometry synchronisation (BUG-025).
- Module toggles for Network, Bluetooth and Audio have no effect on the UI (BUG-024).
- Fillet radius 0 cannot be set (BUG-032).

## 9. Mocked or hardcoded functionality

- **Docker**: `DockerModule.qml:13-14` is fixed to "Docker Desktop Running" and is not read anywhere (BUG-039).
- **Fabricated service state**: `balanced`, 40%, Wi-Fi enabled, Bluetooth powered returned when a service is missing (`control_bridge.py:115, 123-125, 142, 150`) and the same defaults in `BackendBridge.qml:17-21`.
- **Machine-specific paths**: `~/Pictures/Wallpapers`, `~/bin/set-dynamic-wallpaper.sh` (not in the repository) and `/home/ganesh` in a comment (BUG-016).
- **Placeholder names**: "Built-in Audio" and "Built-in Mic" when no device exists (BUG-042).
- **Fixed scales**: fan bar /6000, SSD bar /90 (StatsCard.qml:281, 286).
- **Hard-coded KWin geometry** (BUG-025) and hard-coded `hci0` (BUG-011).

## 10. Missing features

Claimed or implied but not implemented (8 rows): Wi-Fi network list and connect (the backend docstring promises "get APs", `control_bridge.py:8`), Bluetooth device scan, pair and connect, audio device switching, notification dismiss and actions, Docker controls, MaterialYou/Matugen theming inside the repository, a clipboard enable setting, and GUI editing of sensor ids.

## 11. Security findings

Details are in the bug register. Summary:

| ID | Finding | Confidence |
|---|---|---|
| BUG-001 (P0) | Wildcard CORS, no auth, no `Host` check. Clipboard history readable and actions callable by any web page or local process. | Confirmed (server side). Browser-side blocking (for example Chrome's local-network restrictions) was not tested and may reduce exposure from web pages, but not from local processes or other local users. |
| BUG-002 (P1) | Arbitrary file path passed to an external script; existence oracle. | Confirmed |
| BUG-003 (P2) | State-changing GET; catch-all POST route. | Confirmed |
| BUG-004 (P2) | Unhandled exceptions drop connections. | Confirmed |
| BUG-005, 006, 007 (P3) | No body cap or thread cap; invalid JSON becomes defaults (brightness 40%, profile `balanced`); error text leaked and no logging. | High confidence |
| BUG-033 (P3) | Notification text may render markup on the overlay. | Suspected |

Loopback binding (`control_bridge.py:289`) is correct but does not protect against other local users, local malware or browsers. The recommended design removes the socket (see `ARCHITECTURE_REVIEW.md` section 8).

## 12. Backend findings

- Lifecycle: not started by anything (BUG-008); no health use, no pid lock, no shutdown handling.
- Correctness: fabricated fallbacks (BUG-011); `toggle_island` cannot work as designed (BUG-013); machine-specific wallpaper logic with false success (BUG-016, 017); zombie subprocesses (BUG-018); narrow wallpaper discovery (BUG-019).
- Dependencies: `dbus-python` undeclared; the failure is silent (BUG-014, confirmed T-014).
- D-Bus: names for Solid brightness and Klipper unverified on 6.8.2 (BUG-015). Session and system bus use follows the service: power profile and NetworkManager and BlueZ on the system bus, Solid and Klipper on the session bus. This split is correct in principle.
- Docstring promises Wi-Fi and Bluetooth control (`control_bridge.py:8-9`); only reads exist, and the QML never uses them.

## 13. QML findings

- Duplicate MPRIS and microphone stacks and duplicate events (BUG-021); no event coalescing (BUG-022); battery pulse source disabled when closed (BUG-023).
- Module toggles do not deactivate anything (BUG-024); dead interface members and unused imports (BUG-040).
- Wi-Fi toggle probably assigns a read-only property (BUG-027); Bluetooth `connectedDevices` unverified (BUG-028).
- Keyboard handling hijacks keys and may not receive focus (BUG-029); sliders are click-only with no accessibility (BUG-030).
- Zero-valued settings are overridden by `||` fallbacks (BUG-032); missing-sensor placeholders and stale values (BUG-031).
- Possible missing `import QtQuick.Window` in `Island.qml` (BUG-035; needs `qmllint`).
- The notification panel is built from a function result and is not reactive (BUG-034).
- Positive notes: the Image elements set `asynchronous: true` and `sourceSize` (`WallpaperCard.qml:146-154`, `StatsCard.qml:308-313`), so large wallpapers are decoded at thumbnail size; titles are elided; sensors are disabled when the card is closed except CPU temperature.

**Keyboard navigation in StatsCard** (checklist from your brief), by static reading only:

| Check | Result |
|---|---|
| Left/Right | Handled at `StatsCard.qml:37-42`, wraps at the ends |
| Home/End | Handled at L43-48 |
| Enter/Space | Both go to the next tab (L49-51): this takes the keys away from any focused child |
| Four-card navigation | `totalCards = 4`; consistent with the Repeater and the dots |
| Escape | Only leaves the clipboard/notifications sub-view (L32-36); does nothing on the main view |
| Focus retention | `focus: true` without a `FocusScope`; clicking the search field moves focus away and nothing returns it |
| Text input | The search field is a `TextInput` inside the card; bubbled keys can change tabs (BUG-029, suspected) |
| Sliders | Not focusable (BUG-030) |
| Mouse and keyboard together | Both exist; swipe `MouseArea` sits below the controls |

## 14. Performance findings

**No runtime profiling was possible, so there are no measured CPU or RAM numbers in this report.** The findings below come from reading timers and subscriptions.

| Item | Observation |
|---|---|
| Bridge sync timer | Fixed 3.5 s, always running, even when closed or when the backend is absent; each tick is an HTTP call that, in the backend, makes about six D-Bus calls and scans the whole plasma applets config for the current wallpaper (`BackendBridge.qml:40-48`, `control_bridge.py:98-155`). Recommend pausing when compact or going event-driven. |
| Wallpaper list | Re-requested every tick while empty (BUG-020). |
| Sensors | Only CPU temperature runs while closed (5 s); the rest run while open (1.5 s). Reasonable. The battery pulse relies on a sensor that is off while closed (BUG-023). |
| Weather | One call per 15 min plus a 60 s retry loop with no backoff (BUG-041). |
| MPRIS and PulseAudio | Two of each model (BUG-021); each extra model adds D-Bus and Pulse subscriptions. |
| Hover transport | A D-Bus call and `evaluateScript` with config write per zone change (BUG-036). |
| Animations | `Equalizer.qml` runs five JS timers (about 6 Hz each) while music plays and the notch is visible, plus a pulse animation for the mic; a single animation would be cheaper. |
| Clocks | Two clock timers; the compact one at 10 s can show the time up to 10 s late. |
| Image loading | Thumbnails decode at 240x140 asynchronously; fine. The wallpaper list is not virtualised (a `Repeater` in a `Flow`), so a very large folder creates every delegate. |

Essential monitoring: mic detection, media, notifications (events). Optional and suspendable while compact: sensors, bridge polling, weather (could refresh only when visible or on a timer), clipboard polling.

## 15. Packaging and installation findings

- `install.sh` checks only three commands (L27-30) but README:44 says it checks components. Package-install errors are hidden (L37-38). The KWin script load depends on `sleep 1` (L49). The locked-widget check happens after packages are installed. No rollback (BUG-043).
- The backend is not installed or started (BUG-008) and its dependency is not checked (BUG-014).
- Sensor discovery (L59-66) uses anchored regexes over `busctl` output; I did not run it (audit rule) so correctness on your hardware is untested.
- `uninstall.sh` discards all output and can leave a broken applet entry if widgets are locked (BUG-044).
- The installer interpolates the sanitised city and the discovered sensor ids into a JS string (L73-88). The city has quotes, backslashes and newlines removed (L20); sensor ids are regex-limited. I found no injection path.
- Metadata and README still describe the upstream project (BUG-045).

## 16. Maintainability issues

Duplicated logic (BUG-021), dead code (BUG-040), mock module (BUG-039), untyped `var n` host references, geometry constants in two languages (BUG-025), a 800-line `StatsCard.qml` that mixes four screens (and repeated `card.n.x && card.n.x.y` guards), no tests, no CI, no lint step.

## 17. Root-cause analysis

| Symptom | Root cause | Evidence |
|---|---|---|
| Controls that depend on the bridge do nothing on a fresh install | Backend added later and never wired into packaging | grep for `control_bridge`, `19842`, `--daemon` finds no starter; install.sh last changed before the backend commit |
| UI shows brightness 40% and `balanced` regardless of system state | Module-local state never bound to the bridge, and the bridge starts from invented defaults | BrightnessModule.qml:13, PowerProfileModule.qml:13, BackendBridge.qml:17-21; no reader of `brightnessPct` |
| A failed write looks like success | Success inferred from HTTP transport, backend returns 200 with `{"error": ...}` | BackendBridge.qml:133-149 vs control_bridge.py:195 |
| Card closes while the pointer is on the Wallpapers tab | Two copies of the geometry; KWin copy never updated | main.js:11 (390x470) vs Island.qml:28 (up to 560 wide) |
| Duplicate activity pulses | Modularisation copied logic without removing the original | main.qml:97-101 and MediaModule.qml:51-55 |
| Any website can read clipboard history | CORS `*` plus no auth plus permissive routing | control_bridge.py:226-229, 236-244 and probes T-008, T-009 |
| Several settings do nothing | `moduleEnabled` is a property, not a mechanism | BaseModule.qml:6, main.qml:28-38 |

## 18. Prioritized improvement recommendations

Complexity is Low, Medium or High. No hour estimates are given because there is no basis for them.

### Phase 1: Critical fixes

**R1. Close the bridge exposure.** Priority P0. Problem: BUG-001/002/003/004/005/006. Implementation: remove CORS headers, add a per-session token and `Host` check, accept only JSON POST, use a route table (404/405), cap body size, validate and type-check input, restrict wallpaper paths to the configured directory, return 4xx instead of dropping connections. Files: `backend/control_bridge.py`, `components/BackendBridge.qml` (send token). Dependencies: R2 (to deliver the token). Complexity: Medium. Regression risk: Low to Medium (QML must send the token). Acceptance: T-008 to T-013 pass; a request without the token returns 401; `Origin: https://evil.example` gets no ACAO header.

**R2. Give the backend a lifecycle or remove it.** Priority P1. Problem: BUG-008, BUG-014. Implementation: add a `systemd --user` unit (socket or D-Bus activated), install and enable it in `install.sh`, disable and remove it in `uninstall.sh`, check `python3-dbus`, add a pid lock and SIGTERM handling, and call the health route from QML. Alternative: replace with native plugins (R9). Files: `install.sh`, `uninstall.sh`, new `systemd/*.service`, `backend/control_bridge.py`. Dependencies: none. Complexity: Medium. Regression risk: Medium. Acceptance: after install and relogin the service is running; after uninstall it is gone; killing it restarts it; T-015 passes.

### Phase 2: Functional correctness

**R3. Represent availability and confirm writes.** Priority P2. Problem: BUG-009, 010, 011, 012, 020. Implementation: add `available`/`lastError` to `BackendBridge`, return `null` for missing services, update UI only on `res.ok`, restore the last confirmed value otherwise, and bind `BrightnessModule` and `PowerProfileModule` to the bridge (or delete their copies). Files: `BackendBridge.qml`, `BrightnessModule.qml`, `PowerProfileModule.qml`, `StatsCard.qml`, `control_bridge.py`. Dependencies: R1. Complexity: Medium. Regression risk: Medium. Acceptance: with the backend stopped the controls show "unavailable"; a hardware brightness key changes the slider; an external profile change updates the icon (M-015, M-016, M-019).

**R4. Fix the Wi-Fi toggle and verify Bluetooth.** Priority P2. Problem: BUG-027, BUG-028. Implementation: use `PlasmaNM.Handler.enableWireless`; verify bluez-qt properties and derive connected devices from `devices`. Files: `NetworkModule.qml`, `BluetoothModule.qml`. Dependencies: M-001. Complexity: Low. Regression risk: Low. Acceptance: M-013, M-014 pass.

**R5. Make wallpaper handling portable.** Priority P3. Problem: BUG-016 to BUG-020. Implementation: configurable directory, use `plasma-apply-wallpaperimage` or ship the script, check exit status, `Path.as_uri()` and `unquote`, read the real current wallpaper, loading/error/empty states. Files: `control_bridge.py`, `WallpaperCard.qml`, `main.xml`, settings page. Dependencies: R1, R3. Complexity: Medium. Regression risk: Low. Acceptance: M-018 works on a machine without the author's script.

**R6. Make settings effective.** Priority P2. Problem: BUG-024, BUG-032, BUG-046. Implementation: `Loader { active: enableX }` for every module, gate the corresponding UI, remove `||` fallbacks, validate colours, add a Sensors page. Files: `main.qml`, `StatsCard.qml`, `config*.qml`, `main.xml`. Dependencies: none. Complexity: Medium. Regression risk: Medium. Acceptance: M-024; toggling a module removes its tile and its subscriptions.

### Phase 3: Stability

**R7. Share geometry between QML and KWin.** Priority P2. Problem: BUG-025, BUG-026, BUG-036, BUG-037. Implementation: QML writes island and card rectangles to declared config keys; the KWin script reads them (`readConfig`); use the same screen in both; replace the per-transition `evaluateScript` with a lighter channel; reset `hover` at start; use an input mask instead of flag toggling. Files: `main.js`, `main.qml`, `Island.qml`, `main.xml`. Dependencies: none. Complexity: High. Regression risk: High (core interaction). Acceptance: M-005 to M-007, M-025, M-026 pass, including a card width of 500 and the Wallpapers tab.

**R8. Reliable screen recovery.** Priority P3. Problem: BUG-038. Implementation: react only to real screen add/remove; avoid the hide/show cycle when unchanged. Files: `main.qml`. Dependencies: R7. Complexity: Medium. Regression risk: Medium. Acceptance: M-025.

### Phase 4: Performance

**R9. Event-driven updates.** Priority P3. Problem: BUG-009, 023, 041 and the polling timer. Implementation: stop the bridge timer while compact; use change signals (UPower/battery plugin) for the battery pulse; add weather backoff and data age; replace the five equalizer timers with one animation; evaluate replacing the bridge with native plugins. Files: `BackendBridge.qml`, `BatteryModule.qml`, `main.qml`, `Equalizer.qml`. Dependencies: R2/R3. Complexity: Medium. Regression risk: Low to Medium. Acceptance: M-027 shows idle plasmashell CPU close to the baseline without the notch.

### Phase 5: User experience

**R10. Event arbiter and duplicates.** Priority P2. Problem: BUG-021, BUG-022, BUG-042, BUG-033. Implementation: remove the duplicate MPRIS and mic code in `main.qml`; key events by module and replace instead of appending; cap the queue; debounce volume; use `Text.PlainText` for notification text. Files: `main.qml`, `EventQueue.qml`, `MediaModule.qml`, `MicrophoneModule.qml`, `AudioModule.qml`, `Island.qml`. Dependencies: none. Complexity: Low to Medium. Regression risk: Low. Acceptance: M-009 to M-012 show one pulse per event; ten volume steps give at most one trailing pulse.

**R11. Keyboard and accessibility.** Priority P2. Problem: BUG-029, BUG-030, BUG-034. Implementation: a `FocusScope`, navigation only when no text field has focus, Escape closes the island, `QQC2.Slider` with `Accessible.name`, notification list as a real model view. Files: `StatsCard.qml`, `WallpaperCard.qml`, `NotificationModule.qml`. Dependencies: none. Complexity: Medium. Regression risk: Medium. Acceptance: M-023.

### Phase 6: Engineering quality

**R12. Tooling, docs and cleanup.** Priority P3. Problem: BUG-035, 039, 040, 043, 044, 045. Implementation: run `qmllint` and `ShellCheck` in CI; remove the Docker mock and dead code or implement them; installer dependency checks and error logging; uninstaller status reporting; update metadata, README, privacy text; add headless QML load tests and bridge route tests. Files: `install.sh`, `uninstall.sh`, `README.md`, metadata files, new CI workflow, tests. Dependencies: M-001, M-002. Complexity: Medium. Regression risk: Low. Acceptance: CI green; M-028 clean install and uninstall.

## 19. Production readiness assessment

**Not production ready.** There is no evidence for readiness: no runtime verification exists, there are no automated tests, and the code and installer have defects that would be visible to any user other than the author.

| Criterion | Assessment |
|---|---|
| Security | Fails: BUG-001 to BUG-003 |
| Installability | Backend not installed; dependency undeclared; docs outdated |
| Correctness of controls | Brightness, power profile and clipboard depend on an unmanaged service; state sync is missing |
| Reliability | Geometry mismatch, duplicate events, unbounded queue |
| Portability | Machine-specific wallpaper paths and script |
| Observability | No logging, errors swallowed |
| Tests | None in the repository |

## 20. Overall conclusion

The visual layer and the in-process Plasma integrations are a good base. The weak part is the Python bridge: it is unmanaged, unauthenticated and optimistic, and the UI trusts it. The shortest route to a trustworthy product is to fix R1 and R2 immediately (or remove the bridge in favour of native plugins), make the UI reflect real state (R3), synchronise geometry (R7), and then run the manual test plan on your Fedora 45 machine to turn the 41 untested feature rows into pass/fail. Per your instruction I stopped after producing these reports; no source file, system setting or package was changed.

### Top 10 recommended fixes (in order)

1. R1: lock down the bridge (token, no CORS, `Host` check, route table, path allow-list, input validation).
2. R2: start, supervise and uninstall the backend, or remove it.
3. R3: availability state, confirm-then-update, bind brightness and power profile to real state.
4. R7: one source of truth for hover geometry shared by QML and KWin.
5. R10: remove the duplicate MPRIS and mic stacks; coalesce events.
6. R4: correct the Wi-Fi toggle API; verify the Bluetooth API.
7. R6: make module toggles and zero-valued settings effective.
8. R11: keyboard focus scope and real sliders.
9. R5: make wallpaper handling portable and report real exit status.
10. R12: add `qmllint`/`ShellCheck` CI, installer dependency checks and updated docs.

### Tests that need your approval

- M-001 Lint all QML: Package install
- M-002 ShellCheck: Package install
- M-003 Widget loads and overlay appears: Install or run
- M-007 Geometry with custom size: Changes widget settings
- M-012 Volume, mic volume and mute: Changes real audio state
- M-013 Wi-Fi toggle: Changes real Wi-Fi state
- M-014 Bluetooth toggle and device list: Changes real Bluetooth state
- M-015 Brightness: Changes real brightness
- M-016 Power profile: Changes real power profile
- M-017 Clipboard: Clears real history
- M-018 Wallpaper apply: Changes real wallpaper
- M-024 Settings persistence: Restarts Plasma
- M-025 Suspend/resume and Plasma restart: Suspends or restarts the session
- M-028 Installer and uninstaller: Changes the session and installs packages
