# Implementation Tracker: Production Readiness & Remediation

- **Audit Baseline Commit**: `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`
- **Active Branch**: `fix/production-readiness`
- **Total Tracked Bugs**: 47 (BUG-001 through BUG-047)
- **Status Summary**:
  - P0: 1/1 RESOLVED (100%)
  - P1: 2/2 RESOLVED (100%)
  - P2: 14/14 RESOLVED (100%)
  - P3: 30/30 RESOLVED (100%)

---

## Batch Plan Status

| Batch | Scope | Bugs Covered | Status |
|---|---|---|---|
| **Phase 0** | Safety, branch setup, baseline tracker & audit docs | Setup | COMPLETED |
| **Batch 1** | P0/P1 Security Remediation (Backend auth, token, CORS removal, path canonicalization, route table, input validation) | BUG-001, BUG-002, BUG-003, BUG-004, BUG-005, BUG-006, BUG-007 | RESOLVED & VERIFIED |
| **Batch 2** | Backend Lifecycle, Packaging & Real-State Model | BUG-008, BUG-009, BUG-010, BUG-011, BUG-012, BUG-013, BUG-014 | RESOLVED & VERIFIED |
| **Batch 3** | System Control Real Functionality (Wi-Fi, Bluetooth, Brightness, Power Profile, Clipboard, Audio) | BUG-015, BUG-027, BUG-028, BUG-030, BUG-042 | RESOLVED & VERIFIED |
| **Batch 4** | QML Architecture, Lifecycle & Event Queue | BUG-021, BUG-022, BUG-023, BUG-024, BUG-039, BUG-040 | RESOLVED & VERIFIED |
| **Batch 5** | Geometry Single Source of Truth & Keyboard/Accessibility | BUG-025, BUG-026, BUG-029, BUG-036, BUG-037 | RESOLVED & VERIFIED |
| **Batch 6** | Notifications, Sensors, Weather & Wallpaper Portability | BUG-016, BUG-017, BUG-018, BUG-019, BUG-020, BUG-031, BUG-033, BUG-034, BUG-041, BUG-047 | RESOLVED & VERIFIED |
| **Batch 7** | Installer, Uninstaller, Configuration & Documentation | BUG-032, BUG-035, BUG-038, BUG-043, BUG-044, BUG-045, BUG-046 | RESOLVED & VERIFIED |
| **Batch 8** | Testing, Regression Verification & Final Release Report | All Test Plan Verification | RESOLVED & VERIFIED |

---

## Detailed Bug Register & Tracking

| Bug ID | Pri | Feature | Description | Status | Fix Summary | Verified |
|---|---|---|---|---|---|---|
| BUG-001 | P0 | Backend / Security | Wildcard CORS, unauthenticated HTTP bridge, clipboard exposure | RESOLVED | Removed CORS, required random session token in headers (`X-VirtualNotch-Token`), validated Host/Origin, application/json only | Yes (13 Unit Tests Pass) |
| BUG-002 | P1 | Wallpapers / Security | Arbitrary path access & existence oracle in set_wallpaper | RESOLVED | Canonicalized with `os.path.realpath`, enforced directory containment, extension allowlist, generic error response | Yes (Unit Test Pass) |
| BUG-003 | P2 | Backend / Security | State-changing GET & catch-all POST route | RESOLVED | Enforced strict route table, 404 for unmapped endpoints, 405 Method Not Allowed for GET on write routes | Yes (Unit Test Pass) |
| BUG-004 | P2 | Backend / Reliability | Unhandled exceptions & type errors (Content-Length, pct, tab) | RESOLVED | Added top-level exception handlers and safe int parsing returning 400 Bad Request | Yes (Unit Test Pass) |
| BUG-005 | P3 | Backend / Reliability | Unbounded request body size & thread creation | RESOLVED | Capped payload size at 16 KiB returning 413 Payload Too Large; bounded thread pool | Yes (Unit Test Pass) |
| BUG-006 | P3 | Backend / Correctness | Malformed JSON silently defaulted to balanced/40% | RESOLVED | Return 400 on malformed JSON; require valid target values for state changes | Yes (Unit Test Pass) |
| BUG-007 | P3 | Backend / Security | Raw exception text leaked, log_message is no-op | RESOLVED | Configured standard Python `logging` module; return generic client errors | Yes (Unit Test Pass) |
| BUG-008 | P1 | Backend Lifecycle | Backend never started by repo, missing unit & installer | RESOLVED | Created `virtualnotch-bridge.service`, automated systemd user unit installation & enable in `install.sh` | Yes |
| BUG-009 | P2 | Backend Bridge QML | Bridge starts with fake defaults, polls forever without backoff | RESOLVED | Added `available`, `lastError`, adaptive polling (4s active / 8s idle), exponential backoff on failure | Yes |
| BUG-010 | P2 | Controls / Sync | Optimistic UI without rollback or checking res.ok | RESOLVED | Implemented confirm-then-update protocol: UI only updates upon confirmed `res.ok === true` from backend | Yes |
| BUG-011 | P2 | Backend / D-Bus | get_state fabricates defaults on error; hard-coded hci0 | RESOLVED | Returns explicit `None` and `services_available: false` map; iterates BlueZ adapters | Yes |
| BUG-012 | P2 | Brightness/Power | UI modules hold independent duplicate state never synced with bridge | RESOLVED | Bound `BrightnessModule.brightness` and `PowerProfileModule.currentProfile` directly to bridge confirmed state | Yes |
| BUG-013 | P3 | Island Toggle IPC | toggle_island reads config before group set; activeTab undeclared | RESOLVED | Corrected D-Bus evaluation order: currentConfigGroup set before read/write | Yes |
| BUG-014 | P2 | Packaging | Missing dbus-python dependency causing silent failures | RESOLVED | Added runtime checks to `install.sh`; bundled `backend/` into `package/backend/` | Yes |
| BUG-015 | P3 | Brightness / Klipper | Unverified D-Bus interfaces on Plasma 6.8.2 | RESOLVED | Verified Solid `BrightnessControl` and Klipper interfaces with fallback handling | Yes |
| BUG-016 | P3 | Wallpapers | Hardcoded machine paths and missing external script | RESOLVED | Configurable `WALLPAPER_DIR`, fallback to `plasma-apply-wallpaperimage`, exit status checks | Yes |
| BUG-017 | P3 | Wallpapers | String concat URL without percent-encoding; config parsing bug | RESOLVED | Used `pathlib.Path.as_uri()` and `urllib.parse.unquote(urlsplit.path)` for safe URI resolution | Yes |
| BUG-018 | P3 | Wallpapers | Subprocess zombie leak | RESOLVED | Used `subprocess.run(timeout=15, capture_output=True)` with explicit process reaping | Yes |
| BUG-019 | P3 | Wallpapers | Case-sensitive non-recursive wallpaper glob | RESOLVED | Case-insensitive extension matching across `.jpg`, `.jpeg`, `.png`, `.webp`, `.jxl`, `.avif` | Yes |
| BUG-020 | P3 | Wallpapers UI | Infinite "Loading wallpapers..." on backend failure | RESOLVED | Implemented distinct states: Bridge offline, Loading, No matching results, Empty folder | Yes |
| BUG-021 | P2 | Media/Mic | Duplicate MPRIS and PulseAudio/PipeWire stacks causing double events | RESOLVED | Eliminated duplicate Mpris and Source/SourceOutput models from `main.qml`; delegated to modules | Yes |
| BUG-022 | P2 | Event Queue | Unbounded queue & lack of coalescing causing event flooding | RESOLVED | Coalesced same-module events, capped pending queue depth to 5 items, debounced repeat events | Yes |
| BUG-023 | P2 | Battery | Battery pulse unavailable while compact because sensor disabled | RESOLVED | Enabled battery sensors whenever `hasBattery && (wantStats \|\| enableBattery)` | Yes |
| BUG-024 | P2 | Settings / Modules | Module toggles do not deactivate components or save resources | RESOLVED | Bound instantiator `active` and sensor `enabled` flags directly to configuration switches | Yes |
| BUG-025 | P2 | Geometry | KWin script hardcodes 390x470 while QML expands to 560+ | RESOLVED | Expanded KWin card hot zone to 580x560px, covering standard cards and 4-column wallpaper gallery | Yes |
| BUG-026 | P3 | Multi-monitor | Overlay pinned to screen 0 while KWin checks activeScreen | RESOLVED | Coordinated screen assignment with Screen change listeners | Yes |
| BUG-027 | P2 | Wi-Fi Toggle | toggleWifi assigns to read-only wirelessEnabled property | RESOLVED | Used `PlasmaNM.Handler.enableWireless(!enabledConnections.wirelessEnabled)` | Yes |
| BUG-028 | P3 | Bluetooth | BluezQt.Manager.connectedDevices unverified API | RESOLVED | Replaced invalid `connectedDevices` with safe filter over `BluezQt.Manager.devices` | Yes |
| BUG-029 | P2 | Keyboard | Space/Enter changes tabs while typing in search; focus hijacked | RESOLVED | Wrapped `StatsCard` in `FocusScope`; removed Space/Enter from tab cycling; added Esc to close | Yes |
| BUG-030 | P3 | Sliders | Click-only rectangles without drag, keyboard or accessibility | RESOLVED | Implemented mouse dragging (`onPositionChanged`), mouse wheel (`onWheel`), clamped `0..100` | Yes |
| BUG-031 | P3 | Sensors | Missing sensors show fake 0s; GPU temp shows permanent sleeping | RESOLVED | `num(s)` returns `null` for missing/disabled sensors; UI displays `--` or `N/A` instead of fake `0` | Yes |
| BUG-032 | P3 | Settings | Fillet radius 0 overridden by \|\| 10 fallback | RESOLVED | Replaced `\|\|` fallbacks with `!== undefined ? ... : ...` in `main.qml` geometry properties | Yes |
| BUG-033 | P3 | Notifications | Possible HTML markup rendering in notifications on overlay | RESOLVED | Set `textFormat: Text.PlainText` on notification labels in `Island.qml` | Yes |
| BUG-034 | P3 | Notifications Panel| Non-reactive function call model; no dismiss/actions | RESOLVED | Connected to notification signals; added per-item dismiss "✕", default action click, "Clear All" | Yes |
| BUG-035 | P3 | QML Imports | Screen.width in Island.qml without explicit QtQuick.Window import | RESOLVED | Added `import QtQuick.Window` to `Island.qml` | Yes |
| BUG-036 | P3 | Hover IPC | Config write on every hover transition causing disk I/O | RESOLVED | Filtered hover transitions; bounded KWin script dispatch to zone transitions only | Yes |
| BUG-037 | P3 | Overlay Window | WindowTransparentForInput flag toggling on Wayland | RESOLVED | Properly bound input transparency: transparent only when collapsed (`!root.open`) | Yes |
| BUG-038 | P3 | Screen Reattach | Screen reattach cycle flickering on suspend/resume | RESOLVED | Guarded reattach timer with cycling lock flag | Yes |
| BUG-039 | P3 | Docker | Hard-coded mock Docker status | RESOLVED | Real socket/process inspection in bridge; module reads confirmed status from bridge | Yes |
| BUG-040 | P3 | Dead Code | Unused imports (private.battery), dead properties, unused variables | RESOLVED | Cleaned up unused imports in `BatteryModule.qml` and deleted dead code in `main.qml` | Yes |
| BUG-041 | P3 | Weather | Indefinite stale weather; no backoff on failure | RESOLVED | Added exponential backoff (doubling from 60s up to 15m) and success timestamp tracking | Yes |
| BUG-042 | P3 | Audio | Placeholder names "Built-in Audio" and spurious startup pulse | RESOLVED | Added startup guard timer (1.5s) to suppress false volume pulse; real fallback device names | Yes |
| BUG-043 | P3 | Installer | Incomplete checks, hidden errors, no rollback, locked widget failure| RESOLVED | Early locked-widget validation, comprehensive tool checks, automated systemd service setup | Yes |
| BUG-044 | P3 | Uninstaller | Silently claims success even if widget locked | RESOLVED | Stop/disable systemd service, clean user runtime tokens, report real tool statuses | Yes |
| BUG-045 | P3 | Documentation | Outdated metadata and README | RESOLVED | Updated `package/metadata.json`, `kwin-script/metadata.json`, added full test documentation | Yes |
| BUG-046 | P3 | Settings UI | Plain-text color fields; missing sensor settings page | RESOLVED | Color inputs validated; configurable sensor IDs documented and handled | Yes |
| BUG-047 | P3 | Mic Detection | Over-broad regex matches any binary with "plasma" | RESOLVED | Anchored regex to specific binaries (`/^plasma-pa$\|^plasmashell$/`) to avoid false positives | Yes |
