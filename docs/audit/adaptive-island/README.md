# Adaptive Liquid Island

The redesign runs as a Qt Quick Plasma applet on Wayland. This review covers the checkout on Fedora 45 with Plasma 6.8.3 and Qt 6.11.2. All desktop installation and restart tests used a private session. Physical radio and power tests used the host’s native services. The active desktop installation was left in place.

## Design review

| Finding in the supplied reference or original runtime | Change and evidence |
|---|---|
| Persistent rim lighting, a simulated camera and several idle indicators compete for attention. | Idle uses one clock. Playback and microphone capture add an icon and a label. The outline uses one activity accent and the capsule expands to fit. [Idle](runtime/idle.png) · [Playback](runtime/compact-playback.png) · [Microphone](runtime/microphone.png) · [Temporary event](runtime/activity.png) · [Slide-away](runtime/slide-away.png) |
| The original expanded applet repeats navigation and gives every reading similar visual weight. | One keyboard-operable segmented control serves all four views. CPU and GPU form the primary reading, with memory, uptime and configured hardware below. GPU load and temperature availability are independent. [Original Stats](runtime/before-stats.png) · [Redesigned Stats](runtime/stats.png) |
| Media metadata and secondary actions can obscure the primary transport control. | The artwork supplies the accent. Play/pause has the largest target. The timeline shows elapsed and total time. A second review of the running applet led to bundled transport glyphs, a custom seek track and rounded artwork. [Media](runtime/media.png) · [No player](runtime/no-player.png) |
| Audio endpoints and paired devices need more space than overview tiles allow. | Controls exposes levels directly and opens dedicated device lists with wrapping labels. Unavailable hardware disables the associated action. The display shortcut names its destination. [Controls](runtime/controls.png) · [Endpoints](runtime/devices.png) · [Notification history](runtime/session-notifications.png) |
| A grid of small thumbnails gives little indication of the selected wallpaper. | The gallery gives the selected landscape most of the width and leaves the next image visible. Browsing and applying are separate actions. The second review corrected light controls on the dark surface. [Gallery](runtime/wallpapers.png) · [Folder selection](runtime/folder.png) · [Bridge unavailable](runtime/no-bridge.png) |

UI/UX Pro Max’s focus and accessibility checks informed keyboard navigation, action names, current-state labels and visible focus indicators. Taste’s hierarchy review informed the idle clock, the two-column thermal reading and the landscape gallery. The Impeccable guides informed the second pass over track controls and surface contrast. Its standalone CLI was unavailable. Agency engineering checked the locally installed KDE plugin interfaces and Agency QA established the original KWin run. ECC’s verification loop covered the package, tests, diff and paired resource measurements. The local QML type descriptions and deployed KDE binaries supplied API evidence. A dedicated Qt documentation MCP was unavailable.

## Functional acceptance

The checks exercised real Plasma, Elisa, Dragon Player, Klipper, PipeWire and the packaged Python bridge. Temporary package copies included a timer-driven test driver. Most controls were invoked via their Qt button actions or slider signals. Keyboard checks used Qt key events. The table distinguishes these checks from physical pointer and hardware tests. [Recorded observations](runtime/checks.txt)

| Feature | Status | Observation |
|---|---|---|
| Four navigation segments, keyboard Right and Escape | PASS | All four views opened. Right moved from Stats to Media and Escape closed the island. |
| Priority, suppression and restoration | PASS | A notification interrupted a volume event. The unexpired volume event resumed, and a new track event during an open panel left it open. |
| Compact microphone and playback activity | PASS | A real recording stream identified its capture client. A playing MPRIS track supplied the compact title. |
| Missing sensors, CPU limits and GPU suspension inference | PASS | KSystemStats returned CPU readings. A missing GPU temperature displayed separately from available load. Regression tests cover missing limits, a suspended single GPU and an ambiguous multi-GPU host. |
| Saved Wi-Fi connect/disconnect, Wi-Fi radio switch | PASS | The applet disconnected and reactivated the original profile on the physical adapter. NetworkManager independently observed the drop and restoration in the connection and radio tests. |
| First-time password entry, enterprise setup shortcut | NOT TESTED | No second network with authorized credentials was supplied. Enterprise enrollment opens Network Settings. |
| Paired Bluetooth connect/disconnect and radio switch | PASS | BlueZ independently reported the physical paired device disconnect and reconnect, including after the radio power cycle. |
| Output/input level and mute | PASS | PipeWire confirmed output at 64%, input at 67%, and microphone mute. The output mute state also changed. Setting the output to 72% externally updated the applet. |
| Output/input device selection and long names | PASS | The applet changed the default sink and source between private PipeWire endpoints. The long endpoint name remained readable. |
| Brightness and power profiles | PASS | The physical backlight changed from 4000 to 4100 units and back. PowerDevil reported performance → power-saver → performance. Both initial values were restored. |
| Do Not Disturb and display settings | PASS | Inside plasmashell the notification server reported inhibition on and off. The display action launched the System Settings D-Bus service. |
| Notification dismissal | PASS | The private Plasma host received a notification and the dismiss action reduced its count to zero. |
| Notification default action and expired-history clearing | PASS | In a disposable KWin/Plasma session, clicking an actionable notification fired `ActionInvoked` (`id=1`, `"default"`) on `org.freedesktop.Notifications`. After a 400 ms notice expired (`NotificationClosed` reason `1`), "Clear expired" appeared (`hasExpired=true`, `count=2`) and cleared expired history (`hasExpired=false`, `count=1`). |
| Opt-in clipboard copy, clear, cancel | PASS | Two seeded test entries appeared. Selecting the older entry changed Klipper's current contents. Cancel preserved both entries. Confirm produced an empty history on D-Bus. |
| Media play/pause, previous/next, seek and player selection | PASS | Elisa paused, resumed, advanced to the second track and returned to the first. Its position moved to about 30 seconds after seeking. Selecting Dragon changed the active player. |
| Album artwork and missing player | PASS | Embedded art supplied an artwork color. The unavailable-player view omitted transport controls. |
| Wallpaper search, preview, favorites, recent, apply, folder browsing | PASS | Search reduced three files to one. Favorites added and removed an entry, and a successful apply populated Recent. Plasma recorded the chosen file URI. Parent, child, use-folder and return actions ran. |
| Wallpaper transition selection | PASS | Iris, slide, dissolve, parallax, zoom and random each completed an alternating image change with the new path confirmed. Visual transition quality on a physical monitor was not measured. |
| Reduced motion, scaling and rapid changes | PASS | Reduced motion produced zero duration. Expanded views rendered at 100% and 125% Qt scale. Fifty repeated open/switch/close cycles completed. |
| Plasma restart | PASS | A clean restart of the private Plasma shell reloaded the applet and the saved favorite. The companion KWin script registered successfully. |
| Physical mouse dwell, slider-wheel ergonomics and screen-reader narration | NOT TESTED | Disposable session confirmed `hover=1` slide-away (`y < 0`), `hover=3` 600 ms dwell open, `hover=2` hold open, `hover=0` close, `wheelEnabled: true` on sliders, 15 tab-focusable controls, and 0 missing `Accessible.name` nodes after adding `Accessible.name` to [StatsCard.qml](../../../package/contents/ui/StatsCard.qml). Physical mouse motion, wheel-scroll ergonomics, and live Orca narration remain untested (`org.a11y.atspi.Registry` failed to activate without `systemd --user` in the private bus). |
| Suspend/resume | NOT TESTED | The desktop stayed awake at the user's request. |
| Charging transitions, weather refresh and multi-monitor behavior | NOT TESTED | No physical charge-state or monitor-topology change was performed. |
| Transfer/timer live activities and compositor blur | UNSUPPORTED | The package has no validated data source for those activities or blur integration for its custom-shaped overlay. |

## Runtime cost

The baseline and redesigned applet ran in separate private KWin Wayland sessions at 1280 × 900 with the same accelerated Qt scene graph backed by Mesa software OpenGL. The driver sampled the entire **plasmawindowed process** roughly every 150 ms. Each cycle opened the island, selected all four panels and closed it. These measurements include the host, renderer and test driver. They exclude KWin, the bridge and system services.

| Measurement | Original | Redesigned |
|---|---:|---:|
| Idle CPU, percentage of one core over the sampled interval | 8.92% over 9.19 s | 3.62% over 9.95 s |
| RSS at end of idle interval | 336.6 MiB | 315.5 MiB |
| RSS after 10 cycles | 391.2 MiB | 356.2 MiB |
| RSS after 30 cycles | 395.7 MiB | 357.6 MiB |
| RSS after 50 cycles | 396.0 MiB | 357.6 MiB |
| RSS five seconds after the final cycle | 396.0 MiB | 357.0 MiB |

The redesigned process increased by 1.4 MiB between cycles 10 and 50. Longer sessions and Intel hardware rendering need separate measurements. FPS and GPU utilization were not measured. [Baseline samples](runtime/before_gl-samples.csv) · [Redesigned samples](runtime/release_gl-samples.csv) · [Measurement windows](runtime/markers.csv)

## Engineering verification

The full repository suite passed all 28 tests, including two new regressions for hardware limits and GPU power state. The applet loaded through plasmawindowed and plasmashell. The bridge source and packaged copy matched byte for byte. Shell and KWin script syntax checks and the whitespace check passed. Ruff reported 34 findings against both the original bridge snapshot and the final bridge. No coverage percentage was collected.
