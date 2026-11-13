# Implementation Tracker: Production Readiness & Remediation

- **Audit Baseline Commit**: `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`
- **Active Branch**: `fix/production-readiness`
- **Total Tracked Bugs**: 47 (BUG-001 through BUG-047)
- **Status Summary**:
  - P0: 1
  - P1: 2
  - P2: 14
  - P3: 30

---

## Batch Plan

| Batch | Scope | Bugs Covered | Status |
|---|---|---|---|
| **Phase 0** | Safety, branch setup, baseline tracker & audit docs | Setup | IN PROGRESS |
| **Batch 1** | P0/P1 Security Remediation (Backend auth, token, CORS removal, path canonicalization, route table, input validation) | BUG-001, BUG-002, BUG-003, BUG-004, BUG-005, BUG-006, BUG-007 | PLANNED |
| **Batch 2** | Backend Lifecycle, Packaging & Real-State Model | BUG-008, BUG-009, BUG-010, BUG-011, BUG-012, BUG-013, BUG-014 | PLANNED |
| **Batch 3** | System Control Real Functionality (Wi-Fi, Bluetooth, Brightness, Power Profile, Clipboard, Audio) | BUG-015, BUG-027, BUG-028, BUG-030, BUG-042 | PLANNED |
| **Batch 4** | QML Architecture, Lifecycle & Event Queue | BUG-021, BUG-022, BUG-023, BUG-024, BUG-039, BUG-040 | PLANNED |
| **Batch 5** | Geometry Single Source of Truth & Keyboard/Accessibility | BUG-025, BUG-026, BUG-029, BUG-036, BUG-037 | PLANNED |
| **Batch 6** | Notifications, Sensors, Weather & Wallpaper Portability | BUG-016, BUG-017, BUG-018, BUG-019, BUG-020, BUG-031, BUG-033, BUG-034, BUG-041, BUG-047 | PLANNED |
| **Batch 7** | Installer, Uninstaller, Configuration & Documentation | BUG-032, BUG-035, BUG-038, BUG-043, BUG-044, BUG-045, BUG-046 | PLANNED |
| **Batch 8** | Testing, Regression Verification & Final Release Report | All Test Plan Verification | PLANNED |

---

## Detailed Bug Register & Tracking

| Bug ID | Pri | Feature | Description | Status | Fix Summary | Verified |
|---|---|---|---|---|---|---|
| BUG-001 | P0 | Backend / Security | Wildcard CORS, unauthenticated HTTP bridge, clipboard exposure | OPEN | Remove CORS, require random session token in headers & auth check, validate Host/Origin, application/json only | No |
| BUG-002 | P1 | Wallpapers / Security | Arbitrary path access & existence oracle in set_wallpaper | OPEN | Canonicalize with realpath, enforce configured directory containment, image extension whitelist | No |
| BUG-003 | P2 | Backend / Security | State-changing GET & catch-all POST route | OPEN | Strict route map, return 404 for unknown paths, 405 for wrong methods | No |
| BUG-004 | P2 | Backend / Reliability | Unhandled exceptions & type errors (Content-Length, pct, tab) | OPEN | Top-level try-except, safe type conversion with 400 Bad Request error | No |
| BUG-005 | P3 | Backend / Reliability | Unbounded request body size & thread creation | OPEN | Cap body size (e.g. 16KB), reject with 413, bound thread pool | No |
| BUG-006 | P3 | Backend / Correctness | Malformed JSON silently defaulted to balanced/40% | OPEN | Return 400 on malformed JSON; require mandatory fields for write endpoints | No |
| BUG-007 | P3 | Backend / Security | Raw exception text leaked, log_message is no-op | OPEN | Standard Python logging (journald compatible), return opaque error codes to client | No |
| BUG-008 | P1 | Backend Lifecycle | Backend never started by repo, missing unit & installer | OPEN | Add systemd --user service unit to repo, auto-install & enable in install.sh, remove in uninstall.sh | No |
| BUG-009 | P2 | Backend Bridge QML | Bridge starts with fake defaults, polls forever without backoff | OPEN | Add available/loading/error flags, pause polling when collapsed, backoff on failure | No |
| BUG-010 | P2 | Controls / Sync | Optimistic UI without rollback or checking res.ok | OPEN | Only update UI state after res.ok === true; rollback on failure with error feedback | No |
| BUG-011 | P2 | Backend / D-Bus | get_state fabricates defaults on error; hard-coded hci0 | OPEN | Return null and explicit available: false map; enumerate adapters properly | No |
| BUG-012 | P2 | Brightness/Power | UI modules hold independent duplicate state never synced with bridge | OPEN | Bind BrightnessModule and PowerProfileModule directly to backendBridge real properties | No |
| BUG-013 | P3 | Island Toggle IPC | toggle_island reads config before group set; activeTab undeclared | OPEN | Fix D-Bus evaluateScript syntax, declare activeTab in kcfg schema, provide clean IPC | No |
| BUG-014 | P2 | Packaging | Missing dbus-python dependency causing silent failures | OPEN | Add dependency check to install.sh, handle missing dbus gracefully with clear error log | No |
| BUG-015 | P3 | Brightness / Klipper | Unverified D-Bus interfaces on Plasma 6.8.2 | OPEN | Verify Solid BrightnessControl & Klipper introspect on target, support modern interfaces | No |
| BUG-016 | P3 | Wallpapers | Hardcoded machine paths and missing external script | OPEN | Configurable wallpaper directory, use plasma-apply-wallpaperimage or self-contained script, check exit code | No |
| BUG-017 | P3 | Wallpapers | String concat URL without percent-encoding; config parsing bug | OPEN | Use pathlib Path.as_uri() and proper URL decoding | No |
| BUG-018 | P3 | Wallpapers | Subprocess zombie leak | OPEN | Use subprocess.run with timeout or reap properly | No |
| BUG-019 | P3 | Wallpapers | Case-sensitive non-recursive wallpaper glob | OPEN | Case-insensitive extension matching (*.jpg, *.png, *.webp, *.jpeg, *.jxl, *.avif) | No |
| BUG-020 | P3 | Wallpapers UI | Infinite "Loading wallpapers..." on backend failure | OPEN | Separate loading, error, and empty states based on bridge availability | No |
| BUG-021 | P2 | Media/Mic | Duplicate MPRIS and PulseAudio/PipeWire stacks causing double events | OPEN | Deduplicate ownership; establish single source of truth in modules, remove duplicate in main.qml | No |
| BUG-022 | P2 | Event Queue | Unbounded queue & lack of coalescing causing event flooding | OPEN | Implement per-module event replacement/deduplication, queue depth cap, debounce | No |
| BUG-023 | P2 | Battery | Battery pulse unavailable while compact because sensor disabled | OPEN | Use event-driven battery change signal (UPower/Plasma battery) independent of sensor polling | No |
| BUG-024 | P2 | Settings / Modules | Module toggles do not deactivate components or save resources | OPEN | Use QML Loader { active: enableX } for genuine lifecycle gating and UI tile suppression | No |
| BUG-025 | P2 | Geometry | KWin script hardcodes 390x470 while QML expands to 560+ | OPEN | Single source of truth: QML publishes active geometry; KWin reads live bounds | No |
| BUG-026 | P3 | Multi-monitor | Overlay pinned to screen 0 while KWin checks activeScreen | OPEN | Align screen selection policy between KWin and QML | No |
| BUG-027 | P2 | Wi-Fi Toggle | toggleWifi assigns to read-only wirelessEnabled property | OPEN | Use PlasmaNM.Handler.enableWireless(!wirelessEnabled) | No |
| BUG-028 | P3 | Bluetooth | BluezQt.Manager.connectedDevices unverified API | OPEN | Verify BluezQt API, derive connected devices from devices model safely | No |
| BUG-029 | P2 | Keyboard | Space/Enter changes tabs while typing in search; focus hijacked | OPEN | Wrap card in FocusScope, suppress tab switching when text input active, support Esc | No |
| BUG-030 | P3 | Sliders | Click-only rectangles without drag, keyboard or accessibility | OPEN | Use proper QQC2.Slider or drag-enabled interactive track with Accessible properties | No |
| BUG-031 | P3 | Sensors | Missing sensors show fake 0s; GPU temp shows permanent sleeping | OPEN | Show "N/A" for missing sensors, hide unconfigured rows | No |
| BUG-032 | P3 | Settings | Fillet radius 0 overridden by || 10 fallback | OPEN | Check !== undefined instead of || | No |
| BUG-033 | P3 | Notifications | Possible HTML markup rendering in notifications on overlay | OPEN | Set textFormat: Text.PlainText to prevent markup injection | No |
| BUG-034 | P3 | Notifications Panel| Non-reactive function call model; no dismiss/actions | OPEN | Bind directly to notification model with reactive updates | No |
| BUG-035 | P3 | QML Imports | Screen.width in Island.qml without explicit QtQuick.Window import | OPEN | Import QtQuick.Window explicitly in Island.qml | No |
| BUG-036 | P3 | Hover IPC | Config write on every hover transition causing disk I/O | OPEN | Lightweight in-memory transport or optimized property updates | No |
| BUG-037 | P3 | Overlay Window | WindowTransparentForInput flag toggling on Wayland | OPEN | Verify layer-shell input region mask behavior | No |
| BUG-038 | P3 | Screen Reattach | Screen reattach cycle flickering on suspend/resume | OPEN | Guard reattach cycle to only fire on actual geometry/screen changes | No |
| BUG-039 | P3 | Docker | Hard-coded mock Docker status | OPEN | Real detection of docker service/socket or cleanly hide if uninstalled | No |
| BUG-040 | P3 | Dead Code | Unused imports (private.battery), dead properties, unused variables | OPEN | Clean up all dead code, unused imports, and unreferenced variables | No |
| BUG-041 | P3 | Weather | Indefinite stale weather; no backoff on failure | OPEN | Add timestamp expiry (e.g. 1 hour) and exponential backoff | No |
| BUG-042 | P3 | Audio | Placeholder names "Built-in Audio" and spurious startup pulse | OPEN | Handle empty sinks gracefully; guard initial volume pulse | No |
| BUG-043 | P3 | Installer | Incomplete checks, hidden errors, no rollback, locked widget failure| OPEN | Comprehensive dependency checks, error logging, proper rollback | No |
| BUG-044 | P3 | Uninstaller | Silently claims success even if widget locked | OPEN | Check evaluateScript and kpackagetool6 exit status; report real status | No |
| BUG-045 | P3 | Documentation | Outdated metadata and README | OPEN | Update metadata.json, README.md, document security model & controls | No |
| BUG-046 | P3 | Settings UI | Plain-text color fields; missing sensor settings page | OPEN | Validate color inputs; provide sensor selection interface | No |
| BUG-047 | P3 | Mic Detection | Over-broad regex matches any binary with "plasma" | OPEN | Specific process regex and configurable exclusions | No |
