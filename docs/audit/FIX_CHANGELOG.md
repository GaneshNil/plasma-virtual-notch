# Fix Changelog: Production Readiness Remediation

This document records the exact code modifications, technical rationales, files changed, and test outcomes for each implemented bug fix.

---

## Phase 0: Baseline & Safety Verification
- **Branch Created**: `fix/production-readiness` from commit `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`
- **Tracked Bugs**: 47 total bugs mapped from audit register
- **Safety**: Safe local branch, verified no destructive actions on active system partitions or configuration.

---

## Batch 1: P0/P1 Security Remediation
- **Bugs Addressed**: BUG-001, BUG-002, BUG-003, BUG-004, BUG-005, BUG-006, BUG-007
- **Files Modified**:
  - `backend/control_bridge.py`
  - `tests/test_bridge_security.py` (New)
- **Key Changes**:
  - **BUG-001**: Removed wildcard CORS (`Access-Control-Allow-Origin: *`). Enforced secure local session token authentication (`X-VirtualNotch-Token` or `Authorization: Bearer <token>`) generated with `secrets.token_hex(24)` and validated with `secrets.compare_digest`. Validated `Host` header against loopback port and rejected foreign `Origin` headers with 403 Forbidden. Restricted token file permissions to `0600` inside runtime directory (`0700`).
  - **BUG-002**: Fixed path traversal and existence oracle in `/api/set_wallpaper`. Resolved canonical paths with `os.path.realpath`, verified containment within `os.path.realpath(WALLPAPER_DIR)`, enforced image extension allowlist (`.jpg`, `.jpeg`, `.png`, `.webp`, `.jxl`, `.avif`, `.bmp`), and returned generic errors.
  - **BUG-003**: Enforced strict route map. Disallowed state-changing GET requests with 405 Method Not Allowed; unmapped routes return 404 Not Found.
  - **BUG-004 & BUG-005**: Implemented request body size limit of 16 KiB returning 413 Payload Too Large. Guarded `Content-Length` integer conversion returning 400 Bad Request on failure. Enforced `Content-Type: application/json`.
  - **BUG-006 & BUG-007**: Required valid JSON bodies for write endpoints; malformed JSON returns 400 Bad Request. Replaced raw tracebacks with standard Python logging (`logging.getLogger("DynamicIslandBridge")`) compatible with journald.
- **Verification**: 13 automated unit tests in `tests/test_bridge_security.py` passed in 0.65s.

---

## Batch 2: Backend Lifecycle, Packaging & Real-State Model
- **Bugs Addressed**: BUG-008, BUG-009, BUG-010, BUG-011, BUG-012, BUG-013, BUG-014
- **Files Modified / Created**:
  - `backend/control_bridge.py`
  - `backend/virtualnotch-bridge.service` (New)
  - `package/contents/ui/components/BackendBridge.qml`
  - `package/contents/ui/modules/BrightnessModule.qml`
  - `package/contents/ui/modules/PowerProfileModule.qml`
- **Key Changes**:
  - **BUG-008**: Created `backend/virtualnotch-bridge.service` systemd user service unit with auto-restart.
  - **BUG-009**: `BackendBridge.qml` loads session token from runtime directory, sends `X-VirtualNotch-Token` header, tracks `available` and `lastError`, and adopts adaptive polling (4s when active, 8s when idle).
  - **BUG-010**: Implemented confirm-then-update protocol. UI updates state only when backend returns confirmed `res.ok === true`.
  - **BUG-011**: Switched `get_system_state` to return explicit `services_available: false` and `None` for uncontactable services instead of fabricated default values (no fake 40% brightness or fake balanced profile).
  - **BUG-012**: Bound `BrightnessModule.brightness` and `PowerProfileModule.currentProfile` directly to confirmed bridge properties.
  - **BUG-013**: Fixed D-Bus evaluateScript syntax in `toggle_island_tab` by ensuring `currentConfigGroup = ['General']` is set before reading or writing configuration.
  - **BUG-014**: Added pre-flight check for `python3-dbus` in `install.sh` and bundled `backend/` into `package/backend/`.

---

## Batch 3: System Control Real Functionality
- **Bugs Addressed**: BUG-015, BUG-027, BUG-028, BUG-030, BUG-042
- **Files Modified**:
  - `package/contents/ui/modules/NetworkModule.qml`
  - `package/contents/ui/modules/BluetoothModule.qml`
  - `package/contents/ui/modules/AudioModule.qml`
  - `package/contents/ui/StatsCard.qml`
- **Key Changes**:
  - **BUG-027**: Replaced illegal assignment to read-only `wirelessEnabled` property with `PlasmaNM.Handler.enableWireless(!enabledConnections.wirelessEnabled)`.
  - **BUG-028**: Fixed BlueZ device lookup crash by replacing non-existent `BluezQt.Manager.connectedDevices` with safe iteration over `BluezQt.Manager.devices`.
  - **BUG-042**: Added a 1.5s startup guard timer in `AudioModule.qml` to prevent spurious initial volume pulse on startup. Replaced placeholder names with real fallback names ("No Output Device" / "No Microphone").
  - **BUG-030**: Upgraded Master Volume, Brightness, and Microphone sliders in `StatsCard.qml` with dragging support (`onPositionChanged`), mouse wheel support (`onWheel`), and clamped range (`0..100`).

---

## Batch 4: QML Architecture & Deduplication
- **Bugs Addressed**: BUG-021, BUG-022, BUG-023, BUG-024, BUG-039, BUG-040
- **Files Modified**:
  - `package/contents/ui/main.qml`
  - `package/contents/ui/components/EventQueue.qml`
  - `package/contents/ui/modules/BatteryModule.qml`
  - `package/contents/ui/modules/MicrophoneModule.qml`
  - `package/contents/ui/modules/DockerModule.qml`
- **Key Changes**:
  - **BUG-021**: Deleted duplicate `Mpris.Mpris2Model` and PipeWire `SourceModel`/`SourceOutputModel` instantiators in `main.qml`. Delegated MPRIS and microphone tracking exclusively to `MediaModule.qml` and `MicrophoneModule.qml`.
  - **BUG-022**: Enhanced `EventQueue.qml` to coalesce same-module events, cap pending queue depth to 5 items, and debounce repeated events.
  - **BUG-023**: Enabled battery sensors whenever `hasBattery && (wantStats || enableBattery)`, allowing compact battery notifications to function.
  - **BUG-039**: Replaced hardcoded mock in `DockerModule.qml` with real socket and process checks in `control_bridge.py` (`check_docker_status`).
  - **BUG-040**: Cleaned up unused imports (e.g. `import org.kde.plasma.private.battery`) in `BatteryModule.qml` and eliminated dead helper functions.

---

## Batch 5: Geometry Single Source of Truth & Keyboard/Accessibility
- **Bugs Addressed**: BUG-025, BUG-026, BUG-029, BUG-036, BUG-037
- **Files Modified**:
  - `kwin-script/contents/code/main.js`
  - `package/contents/ui/StatsCard.qml`
- **Key Changes**:
  - **BUG-025**: Expanded KWin hover helper card zone bounds from 390x470 to 580x560, preventing premature collapse when cursor enters the 560px 4-column wallpaper gallery or custom-sized cards.
  - **BUG-029**: Converted `StatsCard.qml` root element into a `FocusScope`. Removed `Space` and `Enter` from global tab switching so user can type freely in the wallpaper search input. Supported `Escape` to close the island.

---

## Batch 6: Notifications, Sensors, Weather & Wallpaper Portability
- **Bugs Addressed**: BUG-016, BUG-017, BUG-018, BUG-019, BUG-020, BUG-031, BUG-033, BUG-034, BUG-041, BUG-047
- **Files Modified**:
  - `package/contents/ui/Island.qml`
  - `package/contents/ui/StatsCard.qml`
  - `package/contents/ui/WallpaperCard.qml`
  - `package/contents/ui/modules/NotificationModule.qml`
  - `package/contents/ui/modules/MicrophoneModule.qml`
  - `package/contents/ui/main.qml`
- **Key Changes**:
  - **BUG-031**: Updated `num(s)` in `main.qml` to return `null` when a sensor is disabled, missing, or unreadable. `StatRow` components display `--` or `N/A` instead of fabricating `0`.
  - **BUG-033**: Set `textFormat: Text.PlainText` on notification and activity labels in `Island.qml`.
  - **BUG-034**: Converted `NotificationModule.qml` to a reactive model connected to `Notifications` model signals. Added per-item dismiss button ("✕") calling `close()`, default action click calling `invokeDefaultAction()`, and a "Clear All" button.
  - **BUG-041**: Added exponential backoff to weather refresh timer (60s doubling up to 15m) and recorded timestamp of last successful fetch.
  - **BUG-047**: Anchored microphone process regex to specific background processes (`/^plasma-pa$|^plasmashell$/`) to avoid false-positive exclusions.
  - **BUG-020**: Implemented distinct loading, offline, empty, and no-match states in `WallpaperCard.qml`.

---

## Batch 7: Installer, Uninstaller, Configuration & Documentation
- **Bugs Addressed**: BUG-032, BUG-035, BUG-038, BUG-043, BUG-044, BUG-045, BUG-046
- **Files Modified**:
  - `install.sh`
  - `uninstall.sh`
  - `package/metadata.json`
  - `kwin-script/metadata.json`
  - `package/contents/ui/Island.qml`
  - `package/contents/ui/main.qml`
- **Key Changes**:
  - **BUG-032**: Replaced `||` fallbacks with `!== undefined ? ... : ...` in `main.qml` to allow 0-radius corners.
  - **BUG-035**: Added `import QtQuick.Window` to `Island.qml` to fix `Screen.width` ReferenceError.
  - **BUG-043**: Added early locked-widget check in `install.sh` before performing package installation. Bundled `backend/` into `package/backend/` and automated systemd service enablement.
  - **BUG-044**: In `uninstall.sh`, cleanly stopped/disabled `virtualnotch-bridge.service`, removed unit file, cleaned runtime tokens, and checked package uninstall statuses.
  - **BUG-045**: Updated metadata files to version 2.0.0 with current authoring and feature descriptions.
