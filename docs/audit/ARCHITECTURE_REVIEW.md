# Architecture Review

Commit audited: `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`. This is a static review; no runtime behaviour on Plasma 6.8.2 was observed.

## 1. Existing architecture

Three cooperating parts, plus an unmanaged fourth:

1. **Plasmoid** (`package/`, id `io.github.wnibraj.virtualnotch`). `main.qml` is a `PlasmoidItem` that is 0 px wide in a panel (L104-113) and opens a child `Window` that is a layer-shell overlay (L293-332). The overlay holds `Island.qml`, which holds `StatsCard.qml` and `WallpaperCard.qml`.
2. **KWin script** (`kwin-script/contents/code/main.js`). Watches `workspace.cursorPosChanged` and tells the plasmoid a hover level 0-3.
3. **Feature modules** (`package/contents/ui/modules/*.qml`), instantiated eagerly in `main.qml:28-38`.
4. **Python HTTP bridge** (`backend/control_bridge.py`), called by `components/BackendBridge.qml`. **Nothing in the repository starts it** (BUG-008).

## 2. Data flow

```
 user input                QML interface              module / state holder           service / backend               operating system
 ----------                -------------              ---------------------           -----------------               ----------------
 cursor at top  ---> KWin main.js check() ---> evaluateScript(plasmashell) ---> writeConfig('hover') ---> main.qml hoverLevel ---> open=true
                                                                                                                              |
 click tab/tile --> StatsCard.qml MouseArea --> module function                                                                   v
   Wi-Fi tile        NetworkModule.toggleWifi --> PlasmaNM.EnabledConnections (in-process QML plugin) --------------------> NetworkManager
   Bluetooth tile    BluetoothModule.toggleBluetooth --> BluezQt.Manager (in-process) --------------------------------------> BlueZ / rfkill
   Volume/Mic        AudioModule.setVolume --> Vol.PreferredDevice sink/source (in-process) -------------------------------> PipeWire (pulse API)
   Media buttons     MediaModule.playPause --> Mpris2Model.currentPlayer ---------------------------------------------------> MPRIS player
   Brightness        BrightnessModule.setBrightness --> BackendBridge.httpPost --> control_bridge.py --> D-Bus (Solid) -----> powerdevil
   Power profile     PowerProfileModule.setProfile --> BackendBridge.httpPost --> control_bridge.py --> D-Bus (system) ------> power-profiles-daemon / tuned-ppd
   Clipboard         StatsCard --> BackendBridge --> control_bridge.py --> D-Bus (Klipper) ----------------------------------> Klipper
   Wallpaper         WallpaperCard --> BackendBridge --> control_bridge.py --> bash ~/bin/set-dynamic-wallpaper.sh --------> plasma / external tools

 state back to UI
   in-process plugins push property changes straight to bindings (Wi-Fi, Bluetooth, audio, MPRIS, notifications, sensors)
   bridge features: BackendBridge.syncTimer (3.5 s) --> GET /api/state --> bridge.brightnessPct / powerProfile / clipboardHistory ...
                    ...but BrightnessModule.brightness and PowerProfileModule.currentProfile never read those bridge fields (BUG-012)
```

## 3. Backend lifecycle

| Question | Finding |
|---|---|
| Who starts the backend? | No one in this repository (BUG-008). Possibly a manual command or an autostart entry on the author's machine; the code hard-codes `/home/ganesh` in a comment and `~/bin/set-dynamic-wallpaper.sh` (backend L10, L18). |
| Started by the installer? | No. install.sh was last changed in f912457, before the backend was added in aa58ce3. |
| Runs after login? | Only if configured outside the repository. |
| Stopped when the widget is removed? | There is nothing to stop; uninstall.sh does not mention it. |
| Duplicate instances? | A second instance fails to bind port 19842 with an unhandled `OSError`; there is no pid lock. |
| Crash recovery? | None. The QML poll continues and swallows failures (BUG-009). |
| Health check? | `GET /` returns a status string (backend L244) but the QML never calls it. |
| Timeouts and shutdown? | QML sets 2.5 s and 4 s timeouts. The server has no request timeout, no signal handler for SIGTERM and no graceful shutdown. |
| Runs under the current user? | Yes if started from the session; the port is reachable by every local user (BUG-001). |

## 4. D-Bus architecture

| Integration | Bus | Where | Notes |
|---|---|---|---|
| Power profile | system | control_bridge.py:111-113, 176-178 | `net.hadess.PowerProfiles`; both power-profiles-daemon and tuned-ppd expose it. Writable `ActiveProfile`. |
| Brightness | session | control_bridge.py:119-122, 188-192 | Legacy `Solid.PowerManagement.Actions.BrightnessControl`; not verified on 6.8.2 (BUG-015). |
| Klipper | session | control_bridge.py:129-131, 202-215 | Interface `org.kde.klipper.klipper`; not verified. |
| NetworkManager | system | `get_state` reads `WirelessEnabled` (L138-140) and the QML uses its own PlasmaNM plugin | Two sources of truth for Wi-Fi; the bridge value is never read. |
| BlueZ | system | `get_state` reads `hci0` (L146-148) and the QML uses BluezQt | Same duplication; `hci0` hard-coded. |
| Plasma shell | session | control_bridge.py:67-96, kwin main.js:15, install.sh | `evaluateScript` is used as a general IPC channel (BUG-013, BUG-036). |

The bridge opens a fresh failure path for each D-Bus call but never distinguishes "service absent" from "call failed" (BUG-011).

## 5. Module dependencies

- `main.qml` creates every module and passes `host: root`. Modules read `host.eventQueue`, `host.cAccent`, `host.v_batPct` and the card reads `card.n.<module>`. This is a bidirectional dependency (root <-> module) with an untyped `var n` in `Island` and `StatsCard`.
- `BrightnessModule`, `PowerProfileModule` and `DockerModule` are created with `moduleEnabled: true` and no setting.
- `BatteryModule` depends on sensors that live in `main.qml` and are disabled while the card is closed (BUG-023).
- `BackendBridge` is a sibling of the modules, not a dependency of them; modules call `host.backendBridge` directly.

## 6. Duplicate responsibilities

| Responsibility | Implementations | Used by UI |
|---|---|---|
| MPRIS model | `main.qml:90` and `MediaModule.qml:16` | `main.qml` for state, `MediaModule` for control (inconsistent) |
| Mic detection | `main.qml:130-181` and `MicrophoneModule.qml:17-71` | `main.qml` only; module is dead except for a second event |
| Track-change event | `main.qml:97-101` and `MediaModule.qml:51-55` | Both fire (BUG-021) |
| Wi-Fi state | `NetworkModule` (PlasmaNM) and `get_state` | PlasmaNM only; bridge value unused |
| Bluetooth state | `BluetoothModule` (BluezQt) and `get_state` | BluezQt only; bridge value unused |
| Clock | `Island.qml` Timer (10 s / 1 s) and `StatsCard.qml` Timer (1 s) | Both |
| Brightness / profile state | `BackendBridge` fields and module fields | Module fields only, never synced (BUG-012) |

## 7. Architectural weaknesses

1. **A localhost HTTP service as the privilege boundary** with no authentication (BUG-001), no lifecycle (BUG-008) and fabricated fallbacks (BUG-011).
2. **State duplicated** between modules and the bridge with no synchronisation (BUG-012).
3. **Geometry duplicated** between QML and KWin with no shared source (BUG-025).
4. **Config persistence used as IPC** from KWin to the plasmoid (BUG-036), and from the backend to the plasmoid (BUG-013).
5. **Module interface is naming only**: no activation mechanism, so disabled modules still consume resources (BUG-024).
6. **Event arbiter has no coalescing** (BUG-022).
7. **Optimistic UI** with no confirmation protocol (BUG-010).

## 8. Recommended architecture

For a user-local desktop widget, the safest design has the fewest privileged components and no network socket.

1. **Remove the HTTP bridge.** Use the same QML plugins that Plasma's own applets use, wherever one exists: `PlasmaNM.Handler` for Wi-Fi, `BluezQt` for Bluetooth, `Vol.PreferredDevice` for audio, and the plugins used by the Battery and Brightness and Clipboard applets for brightness, power profile and clipboard. Caveat: these are `org.kde.plasma.private.*` modules with no API stability guarantee, so pin the supported Plasma range in metadata and verify with `qmllint` on each Plasma release. I did not verify the exact module names for 6.8.2 in this audit.
2. **If a helper process is unavoidable**, make it a `systemd --user` service that is D-Bus- or socket-activated, owned by the user, with a 0600 Unix socket under `$XDG_RUNTIME_DIR` (or a session D-Bus name) instead of TCP. If TCP stays: no CORS, per-session token, `Host` check, JSON-only POST, route table, body cap, structured logging, and a read-only status route.
3. **One state holder per domain.** Each module owns its state and exposes `available`, `value`, `error` and an async `set(value)` that only updates after confirmation. The UI binds to the module, never to a copy.
4. **Module loading through `Loader { active: enableX }`** so a disabled module costs nothing; `BaseModule` becomes a real interface (`id`, `available`, optional activity events).
5. **Event arbiter keyed by module** with replace-on-post, a queue cap and per-source debounce.
6. **Geometry published once.** QML computes the island and card rectangles from settings and content size and writes them to a small set of declared config keys that the KWin script reads; the script keeps no constants.
7. **Hover transport**: replace `evaluateScript` per transition with a lighter channel (for example a D-Bus method exported by the plasmoid or KWin writing one declared property), and reset hover on start.
8. **Input region by mask**, not by toggling window flags.

## 9. Migration strategy

1. **Safety first (small, reversible).** Fix BUG-001/002/003/004 in the existing bridge, add a `Host` and token check and a route table, and add a minimal systemd user unit and an installer step. Add an `available` flag in `BackendBridge` and change writes to confirm-then-update. This stops the exposure and makes failures visible without a redesign.
2. **Single source of truth.** Delete the duplicated MPRIS and mic code from `main.qml` and the dead modules; bind Brightness and Power modules to the bridge state; fix the Wi-Fi toggle; fix the battery pulse source.
3. **Geometry.** Move the KWin constants to config keys published by QML; extend to the Wallpapers width and measured height.
4. **Replace the bridge feature by feature** with native plugins (brightness first, then power profile, clipboard, wallpaper). Remove each bridge route as its replacement lands; delete the backend when none remain.
5. **Quality gates.** Add `qmllint` and `ShellCheck` to a CI job, a headless QML load test using the existing `tools/preview.qml` approach, and unit tests for the bridge routes while it exists.
