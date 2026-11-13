# Test Plan

Commit audited: `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`.

Part A lists what was executed. Everything in part A ran in a Linux sandbox that has Python 3, Node and curl but no Plasma session, no session D-Bus services, no `python-dbus`, no `qmllint`, no `ShellCheck` and no `qml6`. Part B lists the tests that need your Fedora 45 / Plasma 6.8.2 machine. The ones in the last column marked as changing system state were **not** run and need your approval.

Result counts for part A: PASS 8, FAIL 9, UNTESTED 0. Part B: 28 tests, all UNTESTED, of which 14 change system state or install packages.

## Part A. Executed

| Test case ID | Feature | Preconditions | Test procedure | Expected result | Actual result | Result | Required manual verification |
|---|---|---|---|---|---|---|---|
| T-001 | Python syntax | Repo checkout | `python3 -I -m py_compile backend/control_bridge.py` | No errors | No errors | **PASS** |  |
| T-002 | JSON validity | Repo checkout | Parse package/metadata.json and kwin-script/metadata.json with `json.load` | Both parse | Both parse | **PASS** |  |
| T-003 | XML validity | Repo checkout | Parse package/contents/config/main.xml | Well-formed | Well-formed | **PASS** |  |
| T-004 | Shell syntax | Repo checkout | `bash -n` on install.sh, uninstall.sh, tools/*.sh | No errors | No errors | **PASS** | ShellCheck itself was not available. |
| T-005 | KWin script syntax | Node available | `node --check kwin-script/contents/code/main.js` | No errors | No errors | **PASS** |  |
| T-006 | Config schema cross-reference | Repo checkout | Compare `Plasmoid.configuration.*` reads in QML with `<entry>` names in main.xml and with `cfg_*` aliases | Every key read exists in the schema; every setting has a UI | `activeTab` is read but not in the schema; 7 schema keys have no settings UI (gpu/battery/fan/ssd sensors, enableUsb, enableClipboard, hover) | **FAIL** | See BUG-013, BUG-046. |
| T-007 | Bridge starts and serves | Python 3, scratch port 29842, sandbox (not the target machine) | Import the module and run `run_server(29842)`; `curl /` | 200 JSON status | 200 `{"status": "running", ...}` | **PASS** |  |
| T-008 | CORS policy | sandbox (not the target machine) | `curl -H 'Origin: https://evil.example' /` and an OPTIONS preflight | No cross-origin access | `Access-Control-Allow-Origin: *` on every response; preflight answered 200 | **FAIL** | BUG-001. |
| T-009 | Cross-origin simple POST | sandbox (not the target machine) | POST `Content-Type: text/plain` with a JSON body and a foreign `Origin` to `/api/set_wallpaper` | Rejected | Processed and answered | **FAIL** | BUG-001. |
| T-010 | Path validation | sandbox (not the target machine) | POST `{"path": "/etc/hostname-not"}` to `/api/set_wallpaper` | Generic rejection | `File not found: /etc/hostname-not` (existence oracle for any path) | **FAIL** | BUG-002. Only non-existent paths were used. |
| T-011 | Malformed Content-Length | sandbox (not the target machine) | POST with `Content-Length: abc` | 400 response | Connection dropped, traceback in the server log | **FAIL** | BUG-004. |
| T-012 | Non-numeric fields | sandbox (not the target machine) | POST `{"pct":"abc"}` and `{"tab":"abc"}` | 400 response | `http_code=000` (no response), traceback | **FAIL** | BUG-004. |
| T-013 | Unknown route handling | sandbox (not the target machine) | POST `{"action":"get_wallpapers"}` to `/api/anything` | 404 | 200 with the action executed | **FAIL** | BUG-003. |
| T-014 | Missing python-dbus is surfaced | sandbox (not the target machine) (python-dbus absent) | `GET /api/state` | Clear failure state the UI can show | `{"error": "No module named '_dbus_bindings'", "current_wallpaper": ""}`; QML ignores `error` | **FAIL** | BUG-014, BUG-009. |
| T-015 | Backend start mechanism exists | Repo checkout | Search the whole repository for `control_bridge`, `19842`, `--daemon` | install/uninstall/QML/unit start and stop it | Only the backend file and the port constant in BackendBridge.qml reference it | **FAIL** | BUG-008. |
| T-016 | QML to endpoint coverage | Repo checkout | List every `httpGet`/`httpPost` call and match it to a handler | Every call has a handler | 7/7 matched (`state`, `wallpapers`, `set_wallpaper`, `set_brightness`, `set_power_profile`, `copy_clipboard`, `clear_clipboard`); `toggle_*` endpoints are unused by QML | **PASS** |  |
| T-017 | Source tree unmodified | Repo checkout | `git status` after the audit (before the reports were added) | Clean | Clean after removing the `__pycache__` created by T-001 | **PASS** | Only `docs/audit/` was added afterwards. |

The bridge tests (T-007 to T-014) used a copy of the server on port 29842 in the sandbox. Only read-only routes and non-existent paths were used; no wallpaper script was launched and no endpoint that changes brightness, power profile or clipboard was able to reach a real service (python-dbus was absent).

## Part B. Needs the target machine

| Test case ID | Feature | Preconditions | Test procedure | Expected result | Result | Needs your approval (changes system state) |
|---|---|---|---|---|---|---|
| M-001 | Lint all QML | Install `qt6-qtdeclarative-devel` (provides `qmllint`) | `qmllint -I ... package/contents/ui/**/*.qml` | No unresolved types (check `Screen`, BluezQt, PlasmaNM) | UNTESTED | Package install |
| M-002 | ShellCheck | Install `ShellCheck` | `shellcheck install.sh uninstall.sh tools/*.sh` | No warnings of note | UNTESTED | Package install |
| M-003 | Widget loads and overlay appears | Plasma session; widget installed | Watch `journalctl --user -b \| grep -i virtualnotch` | No QML errors | UNTESTED | Install or run |
| M-004 | Compact, activity and expanded states | Plasma session | Play music, start a mic app, open the card | Matching states and animation | UNTESTED | No |
| M-005 | Hover and top-edge activation | KWin script loaded | Approach the notch; hold the cursor at the top edge for 600 ms | Slide-away, then the card opens | UNTESTED | No |
| M-006 | Geometry sync | Default settings | Open the Wallpapers tab; hover the outer columns and the bottom row | Card stays open (expected to FAIL: BUG-025) | UNTESTED | No |
| M-007 | Geometry with custom size | Settings page | Set card width 500 and notch width 300 | Hover zones follow (expected to FAIL) | UNTESTED | Changes widget settings |
| M-008 | Sensors | ksystemstats running | `busctl --user call org.kde.ksystemstats1 /org/kde/ksystemstats1 org.kde.ksystemstats1 allSensors` and open the Stats card | Rows match real sensors; no zeros for missing ones | UNTESTED | No (read-only) |
| M-009 | MPRIS | Two players | Play on both, switch, close one | Correct active player; no duplicate pulses | UNTESTED | No |
| M-010 | Microphone indicator | A recording app | Start and stop a recording | Indicator tracks capture; no duplicate pulse | UNTESTED | No |
| M-011 | Notifications | `notify-send` available | Send a notification and an HTML-bearing one | Pulse; no markup rendered | UNTESTED | No |
| M-012 | Volume, mic volume and mute | PipeWire | Change in the island and externally | Both reflect the real device | UNTESTED | Changes real audio state |
| M-013 | Wi-Fi toggle | NetworkManager | Click the Wi-Fi tile | State changes (BUG-027 expects no change) | UNTESTED | Changes real Wi-Fi state |
| M-014 | Bluetooth toggle and device list | BlueZ | Click the tile; connect a device | State and device name update | UNTESTED | Changes real Bluetooth state |
| M-015 | Brightness | Backend started manually | Move the slider; press the hardware keys | Backlight changes; UI follows hardware keys (expected to FAIL: BUG-012) | UNTESTED | Changes real brightness |
| M-016 | Power profile | power-profiles-daemon or tuned-ppd | Cycle the profile; change it from the system tray | Real profile changes; UI follows (expected to FAIL: BUG-012) | UNTESTED | Changes real power profile |
| M-017 | Clipboard | Klipper running | Copy items; use the history, copy-back and clear | Works; empty state shown | UNTESTED | Clears real history |
| M-018 | Wallpaper apply | Script present | Click a wallpaper | Desktop wallpaper changes | UNTESTED | Changes real wallpaper |
| M-019 | Backend absent | Backend not running | Open Controls and Wallpapers | UI shows 'unavailable' (expected to FAIL: BUG-009, 020) | UNTESTED | No |
| M-020 | Brightness D-Bus introspection | Plasma session | `busctl --user introspect org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl` | Interface and methods exist (BUG-015) | UNTESTED | No (read-only) |
| M-021 | Klipper D-Bus introspection | Klipper running | `busctl --user introspect org.kde.klipper /klipper` | Methods used by the backend exist | UNTESTED | No (read-only) |
| M-022 | Power profile D-Bus introspection | System bus | `busctl introspect net.hadess.PowerProfiles /net/hadess/PowerProfiles` | `ActiveProfile` writable | UNTESTED | No (read-only) |
| M-023 | Keyboard navigation | Card open | Left/Right/Home/End/Space/Enter/Esc; type in the wallpaper search | No tab change while typing | UNTESTED | No |
| M-024 | Settings persistence | Settings page | Change every option, restart Plasma, check | Values persist and apply | UNTESTED | Restarts Plasma |
| M-025 | Suspend/resume and Plasma restart | Laptop | Suspend; resume; `systemctl --user restart plasma-plasmashell` | Notch returns, no stale hover state | UNTESTED | Suspends or restarts the session |
| M-026 | Multi-monitor | Two displays | Place the cursor at the top-centre of each | Behaviour tied to the right screen | UNTESTED | No |
| M-027 | Idle resource use | Plasma session | `top`/`pidstat` on plasmashell with the notch closed, compact and open for 5 minutes | Idle CPU close to baseline | UNTESTED | No |
| M-028 | Installer and uninstaller | Test session | `./install.sh`, then `./uninstall.sh` | Clean install and removal | UNTESTED | Changes the session and installs packages |
