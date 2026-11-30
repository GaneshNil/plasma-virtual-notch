# Test results, test plan and release gates

**Exact baseline:** installed-source checkout `dc2c8c0`; public distribution comparison `532fbd7`. Tests below separate what ran from the proposed release suite. The target was Fedora 45 Wayland, Plasma Workspace 6.8.3, KWin 6.8.1 and Qt 6.11.2. The README's minimum Plasma 6.0 / Qt 6.7 combination remains unverified.

## Completed observations and tests

| Check | Result and evidence boundary |
|---|---|
| Revision and deployment | Clean local branch ten commits ahead of public main, zero behind. Installed applet and KWin files match the local package trees, excluding generated Python cache. Source, packaged and running unit's deployed executable path contain matching bridge files. The unit file matches. |
| Static syntax | Four shell scripts parsed via bash -n, KWin JS passed node --check, both local Python copies and the test file parsed via ast.parse, two JSON metadata files and XML configuration parsed. Syntax does not resolve runtime types. |
| Static Python analysis | Ruff F821 confirmed the undefined time at backend/control_bridge.py:131. Python AST parsing alone passed. |
| Package management | Both applet and script installed and upgraded at the same version under temporary XDG locations with desktop bus disconnected. This covers KPackage mechanics only. Full installer, rollback and uninstaller need a test session. |
| Runtime presence | KWin isScriptLoaded returned true. Plasma's getter-only script counted one applet. Bridge service active, NRestarts=0. Bus ownership confirmed for KWin, PlasmaShell, PowerDevil, Klipper and ksystemstats. |
| API shape | Runtime introspection saw legacy brightness getters and setter, Klipper history/copy/clear methods, NetworkManager WirelessEnabled and BlueZ ObjectManager. Both power-profile service naming schemes were available on this machine with tuned-ppd. Read ActiveProfile was balanced. 18 imported QML module names had qmldir manifests. Presence does not exercise each type or guarantee compatibility with earlier minors. |
| Weather | Two real weather update messages in the boot journal. No query was issued by the auditor. City change and retry races remain fixture tests. |
| Geometry | Executed actual KWin script in Node VM with fake workspace and D-Bus sink. On 800×600, positions (400,0), duplicate (400,0), (400,70), (730,70), (400,40), (0,50) emitted 3,2,0,1,0. Duplicate suppressed. (730,70) is still inside a centred 700px card. |
| Event engine | Executed actual EventQueue function bodies with a fake timer. Active urgent + five distinct medium entries + one ambient entry retained four medium entries and the ambient entry. Also checked same-producer replacement and preemption in isolated logic. |
| Media dispatch | Actual MediaModule JS with a fake player and canPause/canGoNext true recorded Pause and Next, and skipped unsupported Previous. Spotify/browser, artwork requests, session termination and service state changes remain untested live. |
| Bridge fixtures | Actual functions isolated from module initialization with fake D-Bus. A fake max backlight of 100 and requested 0 wrote 1 and returned success/0. Synthetic 21-row Klipper input yielded 15 history entries in routine state. Synthetic gallery files verified numeric sorting and URI encoding. Fake XHR with a rotated credential retried stale auth twice, preserving prior values. Simulated DONE+error produced duplicate continuation. These tests did not use real session data. |
| Current bridge tests | Three existing test methods passed against the real handler using an in-memory transport, a fixture token, disconnected fake providers and no listener: public health, authenticated empty-capability state and unknown route. The first harness attempt omitted POST content headers and got 415 for the last case. Matching the repository request framing returned the expected 404. No source change. |
| Live public health | GET /api/health returned healthy, version 2.0.0 and dbus_available=true. No credential or private state requested. |
| Performance | 30 s CPU/RSS sample plus one unit snapshot. Detailed values and limitations in [Performance and security](PERFORMANCE_AND_SECURITY.md). |
| Unavailable/unrun | qmllint, qmlformat and ShellCheck executables were absent from the discovered toolchain. No packages installed. No full QML render, AT-SPI traversal, live setter, browser attack, restart, suspend, display disconnect or long-run performance test. |

A separate live ksystemstats read returned 8,603,811,840 used bytes, 52.9676% and 1,969 seconds uptime. The RAM formatter emits “8.0 GB” for those bytes. The binary unit is GiB.

### Reproducible read-only commands

Run these from the local source revision. Ruff is expected to return a diagnostic at this baseline.

```bash
git --no-optional-locks status --short --branch
git rev-list --left-right --count 532fbd7...dc2c8c0
git diff --stat 532fbd7 dc2c8c0
for script in install.sh uninstall.sh tools/render-demo-gif.sh tools/render-screenshots.sh; do
  bash -n "$script" || exit 1
done
node --check kwin-script/contents/code/main.js
ruff check --no-cache --select F821 backend/control_bridge.py
python3 -B - <<'PY'
import ast, json, pathlib, xml.etree.ElementTree as ET
for source in ('backend/control_bridge.py', 'package/backend/control_bridge.py', 'tests/test_bridge_security.py'):
    ast.parse(pathlib.Path(source).read_text(), source)
for meta in ('package/metadata.json', 'kwin-script/metadata.json'):
    json.loads(pathlib.Path(meta).read_text())
ET.parse('package/contents/config/main.xml')
PY
```

In a KDE session, the following read only service state and supported method signatures.

```bash
systemctl --user show virtualnotch-bridge.service -p ActiveState -p NRestarts -p MemoryCurrent
busctl --user --auto-start=no call org.kde.KWin /Scripting org.kde.kwin.Scripting isScriptLoaded s virtualnotch
busctl --user --auto-start=no introspect org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl --xml-interface
busctl --user --auto-start=no introspect org.kde.klipper /klipper --xml-interface
```

With SDK tools available, run qmllint against every QML file with distro import paths and local component paths. Record unresolved private types separately from syntax failures. Check qmlformat --help for a check-only mode, otherwise format to stdout and compare, preserving the source. Run ShellCheck on the four scripts and validate the unit with systemd-analyze --user verify inside a staged installation.

The existing `tests/test_bridge_security.py` imports production bootstrap, writes credential copies, uses a fixed port and can reach real desktop providers. Its 14 defined tests were inspected. The earlier report's 13/13 claim was not used as a current result. After moving initialization out of import and injecting fake providers, run `python3 -B -m unittest discover -s tests -v` in an isolated test user/container with a private runtime, temporary filesystem including /tmp, and disconnected host buses. Use an ephemeral port for integration and make policy tests pure functions. Preserve regression assertions while avoiding live attack or privileged-action probes.

## Test matrix for implementation

| ID / environment | Setup and exercise | Measurable pass condition |
|---|---|---|
| T01 · automated unit | Fake HTTP/IPC and providers. Valid and invalid types, zero/boundary values, missing method, denied service, null and reordered callbacks. | One terminal callback per request. No success echo when hardware differs, no coercion of invalid types, correct error class and fresh readback. |
| T02 · automated privacy | Spy on history provider while applet starts, collapses, disables clipboard, locks, opens and closes a synthetic history page. | Zero hidden/disabled reads; enabled page reads once, clears on close, no content in logs or general snapshots. |
| T03 · automated service | Fake owner changes, stale credentials, offline startup and disconnect during write. Model two instances and concurrent drags. | Automatic bounded recovery, independent module remains usable, latest confirmed action wins, stale replies ignored, no retry storm. |
| T04 · automated security | Mock peer identity, capability and origin policies, file ownership, path containment and subprocess invocation. Model unsupported file and denied action. | Unauthorized principals never reach providers. Approved files use canonical contained paths and argument vectors; restrictions remain in force even on errors. |
| T05 · automated pure JS/QML | Fake time, volume then mic then track, burst of >5 producers, identical repeats, clear disabled module, change duration and close/open card. | Correct priority, tie policy, TTL and dedup. No stale activity after expiry, capacity ≤5, no duplicate replay on reopen. |
| T06 · automated platform models | Isolated session/system buses with fake MPRIS players, NetworkManager, BlueZ, PowerDevil, PPD, Klipper and notification model. Change ownership, permissions, current player and default audio device. | Read → write → signal/readback agrees with independent fake state. No unsupported action enabled. History/default actions target correct entries after reorder. |
| T07 · automated configuration | Load old settings, missing keys, legal zero, custom color, disabled modules and invalid tab/geometry. Change city A→B with delayed callbacks. | Defaults stable, zero preserved, values bounded, no disabled provider reads, only latest city accepted. Reopen after restart preserves durable settings. |
| T08 · automated pure geometry | Test top, near, card, outside, fast cross and repeated motion. Include zero/negative output origins, scale factors and 300/380/560/700 widths. | Emit exactly one transition per zone crossing for the correct instance. Every visible point stays hittable. |
| T09 · isolated KPackage and installer | Disposable Wayland VM user. Clean install, repeat, change XDG directories, locked desktop, no panel, missing optional import, broken unit, interrupt each stage. | One instance and unit. Optional failure localized. Required failure visible. Previous deployment recoverable. Uninstall twice, no owned tokens/artifacts, unrelated settings survive. |
| T10 · nested KWin plus real desktop | Test underlying browser tabs with click counter, expand 100 times, enter margins, click/wheel/drag controls, swipe and reverse mid-transition. | 100/100 closed underlying clicks delivered, 100/100 control clicks stay within card, all margin clicks pass. Slider release reliable and area follows visible geometry. |
| T11 · real desktop accessibility | Open by shortcut, Tab and Shift+Tab through all pages, use Space/Enter, adjust sliders, type spaces and arrows in search, Escape twice, inspect with Orca. | Each action has name/role/state and visible focus, all reachable, no trap or focus theft, focus returns to the initiating app. |
| T12 · real graphics/display | Mixed-DPI outputs, busy top panel, top/bottom/side arrangements, dock/undock and screen removal during transition. Full galleries, long labels, empty lists, high text scale, light/dark and reduced motion. | Widget on selected output, no invisible input zone, last control reachable, no double overlays; status still legible with animation disabled. |
| T13 · disposable desktop/reliability | Suspend/resume, lock/unlock, restart Plasma/KWin/bridge separately in test session, lose network, unplug sink/backlight, simulate missing sensors and service owner. | No duplicate watcher, stuck credential, old private preview, unrecoverable control or false success; other modules function. |
| T14 · hardware integration | On test user play Spotify/browser, switch tracks while seeking, toggle radio with admin policy, connect paired headset, change profiles/brightness inside and outside notch. Compare native widget or independent readback. | Capability-dependent actions target intended player/device; changes reflect back and denials leave correct status. Restore test settings and document exact hardware/API. |
| T15 · performance lab | Baseline shell without widget, compact, activity, expanded, dormant gallery and cold full-size transition. Long idle, bursts and sustained CPU load. | Meet locally established CPU/PSS/frame budgets. Zero off-view privacy reads. No sustained PSS slope after warmup. Publish repetitions and percentile timing with exact versions. |
| T16 · release | Repeat smoke paths on oldest claimed and current Fedora/Plasma environments. Install actual tagged artifact in a new user. Exercise clean upgrade and rollback. | Matching source, unit and app versions, no high-severity open defect in enabled paths. README exactly reproduces install and known limitations. |

Automation can prove dispatch, state machines and packaging mechanics. A nested compositor can verify surfaces and input regions. Physical display mapping, recording devices, real screen brightness, suspend and perceptible frame pacing require the Fedora Wayland laptop or comparable hardware. Archive results by commit and environment, keeping screenshots and logs free of personal notifications/clipboard text.
