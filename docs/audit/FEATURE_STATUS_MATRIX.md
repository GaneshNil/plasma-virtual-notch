# Feature Status Matrix

Commit audited: `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`.

**How to read the statuses.** Nothing could be run on the target Plasma session, so **no UI or hardware feature is marked PASS**. A PASS here means something that was actually executed in the sandbox (syntax checks, the bridge server). `FAIL` means a defect proven by reading the code or by an exhaustive search of the repository, with the bug id given in the last column. `UNTESTED` means it needs the target machine; some of these have suspected defects, which are noted. `?` in a column means unverified.

Totals over 68 rows: PASS 4, PARTIAL 7, FAIL 7, MOCK 1, MISSING 8, UNTESTED 41.

| Feature | UI exists | Backend exists | Actual action works | External sync | Error handling | Status | Notes |
|---|---|---|---|---|---|---|---|
| Compact notch (clock, lens, weather or CPU text) | Yes | n/a | n/a | n/a | n/a | **UNTESTED** | Code path present; needs a Plasma session. |
| Activity pulse state (EventQueue) | Yes | n/a | Partial | n/a | Partial | **PARTIAL** | Duplicate and unbounded pulses: BUG-021, 022, 023. |
| Expanded dashboard card (4 tabs) | Yes | n/a | n/a | n/a | n/a | **UNTESTED** |  |
| Morph and slide animations | Yes | n/a | n/a | n/a | n/a | **UNTESTED** |  |
| Click-through overlay | Yes | n/a | ? | n/a | n/a | **UNTESTED** | BUG-037 (suspected). |
| Slide-away on hover (KWin hover helper) | Yes | KWin script | ? | Config IPC | No | **UNTESTED** | BUG-036 (suspected). |
| Top-edge activation and dwell | Yes | KWin script | ? | Config IPC | No | **UNTESTED** |  |
| Hover-zone geometry in sync with QML | n/a | KWin script | No | No | No | **FAIL** | Static proof: BUG-025. |
| Keyboard navigation (Left/Right/Home/End/Space/Enter/Esc) | Yes | n/a | ? | n/a | No | **UNTESTED** | BUG-029 (suspected). |
| Multi-monitor | Partial | KWin script | Partial | No | No | **PARTIAL** | Screen 0 only: BUG-026 (documented limitation). |
| Screen re-attach and suspend/resume recovery | Yes | n/a | ? | n/a | No | **UNTESTED** | BUG-038 (suspected). |
| Plasma restart recovery | n/a | n/a | ? | n/a | n/a | **UNTESTED** | Stored `hover` value: BUG-036. |
| Stat: CPU temperature | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** | Source is genuine (`cpu/all/averageTemperature`). |
| Stat: CPU load | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** |  |
| Stat: GPU temperature | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** | Placeholder 'sleeping' risk on iGPU: BUG-031. |
| Stat: GPU load | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** |  |
| Stat: RAM | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** |  |
| Stat: SSD temperature | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** | Sensor id comes from installer discovery. |
| Stat: Battery percentage | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** |  |
| Stat: Fan speed | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** | Fixed 6000 rpm scale. |
| Stat: Uptime | Yes | ksystemstats | ? | Live sensor | No | **UNTESTED** |  |
| Missing, invalid and stale sensor handling | Partial | n/a | Partial | No | Partial | **PARTIAL** | Unconfigured rows are hidden; invalid readings show 0: BUG-031. |
| Media: player discovery and active-player choice | Yes | MPRIS (plasma-workspace) | ? | Live | Partial | **UNTESTED** | Two Mpris2Model instances: BUG-021. |
| Media: metadata and artwork | Yes | MPRIS | ? | Live | Partial | **UNTESTED** | Long titles are elided. |
| Media: play/pause, next, previous | Yes | MPRIS | ? | Live | Partial | **UNTESTED** |  |
| Media: track-change pulse | Yes | MPRIS | Partial | Live | No | **PARTIAL** | Posted twice: BUG-021. |
| Microphone-in-use indicator | Yes | PulseAudio/PipeWire | ? | Live | No | **UNTESTED** | Duplicate stack: BUG-021. |
| Microphone: application identification and ignore rules | Yes | PulseAudio/PipeWire | ? | Live | No | **UNTESTED** | BUG-047 (suspected). |
| Notification pulse | Yes | Plasma notification model | ? | Live | No | **UNTESTED** | BUG-033 (suspected). |
| Notification list panel | Yes | Plasma notification model | Partial | Partial | No | **PARTIAL** | Read-only, 6 items, non-reactive: BUG-034. |
| Notification dismiss, clear and actions | No | No | No | No | No | **MISSING** |  |
| Audio: master volume and mute | Yes | plasma-pa PreferredDevice | ? | Live | Partial | **UNTESTED** | Sets sink properties directly (real path). |
| Audio: microphone volume and mute | Yes | plasma-pa PreferredDevice | ? | Live | Partial | **UNTESTED** |  |
| Audio: output and input device switching | No | No | No | No | No | **MISSING** | Only the preferred device is shown. |
| Audio: volume pulse | Yes | plasma-pa | Partial | Live | No | **PARTIAL** | Queue flood: BUG-022. |
| Wi-Fi: status and SSID | Yes | plasma-nm | ? | Live | Partial | **UNTESTED** |  |
| Wi-Fi: enable/disable | Yes | plasma-nm | ? | Live | No | **UNTESTED** | BUG-027 (suspected: read-only property). |
| Wi-Fi: network list, connect, disconnect | No | No | No | No | No | **MISSING** | control_bridge.py:8 claims AP listing; no handler. |
| Bluetooth: adapter state and connected devices | Yes | bluez-qt | ? | Live | No | **UNTESTED** | BUG-028 (suspected). |
| Bluetooth: power toggle | Yes | bluez-qt | ? | Live | No | **UNTESTED** |  |
| Bluetooth: scan, pair, connect and disconnect devices | No | No | No | No | No | **MISSING** |  |
| Brightness: set from slider | Yes | control_bridge.py (Solid) | ? | No | No | **UNTESTED** | Blocked by BUG-008 (backend not started). |
| Brightness: read-back and hardware-key sync | Yes | control_bridge.py (Solid) | No | No | No | **FAIL** | Static proof: BUG-012. |
| Clipboard: history view | Yes | control_bridge.py (Klipper) | ? | Poll 3.5 s | No | **UNTESTED** | Blocked by BUG-008; exposure: BUG-001. |
| Clipboard: copy entry and clear history | Yes | control_bridge.py (Klipper) | ? | No | No | **UNTESTED** | Optimistic clear: BUG-010. |
| Clipboard: `enableClipboard` setting | No | n/a | No | n/a | n/a | **MISSING** | Declared, never used (BUG-040). |
| Power profile: set (cycle) | Yes | control_bridge.py (PowerProfiles) | ? | No | No | **UNTESTED** | Blocked by BUG-008; tuned-ppd/ppd both expose the API. |
| Power profile: read-back and external-change sync | Yes | control_bridge.py (PowerProfiles) | No | No | No | **FAIL** | Static proof: BUG-012. |
| Docker: status | Yes | No | No | No | No | **MOCK** | Hard-coded 'Docker Desktop Running' (BUG-039). |
| Docker: container controls | No | No | No | No | No | **MISSING** |  |
| Wallpapers: discovery, thumbnails and search | Yes | control_bridge.py | ? | Poll | No | **UNTESTED** | Blocked by BUG-008; limits: BUG-019, 020. |
| Wallpapers: apply | Yes | control_bridge.py + external script | ? | Optimistic | No | **UNTESTED** | Needs `~/bin/set-dynamic-wallpaper.sh`: BUG-016. |
| Wallpapers: current-wallpaper detection | Yes | control_bridge.py | Partial | Partial | No | **PARTIAL** | BUG-017. |
| Wallpapers: MaterialYou/Matugen theming | Text only | No | No | No | No | **MISSING** | No matugen code in the repository. |
| Bridge HTTP server starts and routes (sandbox, no D-Bus) | n/a | Yes | Yes | n/a | Partial | **PASS** | Ran on a scratch port; see TEST_PLAN T-007. |
| Backend lifecycle (autostart, supervision, shutdown) | n/a | No | No | No | No | **FAIL** | Static proof: BUG-008. |
| Bridge access control | n/a | Yes | No | n/a | No | **FAIL** | Confirmed: BUG-001, 002, 003. |
| Weather (Open-Meteo) | Yes | Internet | ? | 15 min poll | Partial | **UNTESTED** | BUG-041. |
| Settings pages (General, Appearance, Modules) | Yes | kcfg | ? | Config | Partial | **UNTESTED** | Persistence across restart not verified. |
| Module toggles take effect (Network/Bluetooth/Audio) | Yes | n/a | No | n/a | n/a | **FAIL** | Static proof: BUG-024. |
| Fillet radius 0 honoured | Yes | kcfg | No | n/a | n/a | **FAIL** | Static proof: BUG-032. |
| Sensor ids editable in the GUI | No | kcfg | No | n/a | n/a | **MISSING** | BUG-046. |
| install.sh parses (bash -n) | n/a | n/a | Yes | n/a | n/a | **PASS** | Not executed (audit rules). |
| install.sh run on the target | n/a | n/a | ? | n/a | Partial | **UNTESTED** | BUG-043. |
| uninstall.sh run on the target | n/a | n/a | ? | n/a | No | **UNTESTED** | BUG-044. |
| KWin script parses (node --check) | n/a | n/a | Yes | n/a | n/a | **PASS** |  |
| Metadata JSON and config XML are valid | n/a | n/a | Yes | n/a | n/a | **PASS** |  |
| Preview/GIF render tools | n/a | n/a | ? | n/a | n/a | **UNTESTED** | `qml6` missing in the sandbox. |
