# Implementation backlog

Planning only. IDs refer to this backlog. Numeric defect references refer to this audit's BUG register, independent of older IDs in source comments. S = localized work, M = coordinated work across components, L = cross-process or compositor/deployment change. Estimates by milestone are in the [roadmap](DEVELOPMENT_ROADMAP.md). The first milestone comprises VN-01 through VN-06. Keep each change independently reviewable.

## VN-01 · Establish the release candidate and isolated harness

| Field | Issue specification |
|---|---|
| Problem | 001, 020, 023. GitHub main, installed copy and historical reports describe different builds. Test discovery can touch the running environment. |
| Target components | Both KPackages, backend startup, tests/test_bridge_security.py, release metadata |
| Required changes | Review the ten local commits as a candidate. Record manifest/hash. Move module initialization into service startup. Inject providers and private paths in tests. |
| Prerequisites | None |
| Priority / complexity | P0 / M |
| Acceptance criteria | Import and collection perform zero writes or bus calls. Applet, KWin, unit and helper manifest all identify one commit. |
| Verification | T01, T04, T09. Compare both deployment manifests, import in a fixture with filesystem/bus spies. |

## VN-02 · Remove PID-based process termination

| Field | Issue specification |
|---|---|
| Problem | 004. A stale PID can refer to another user-owned process. |
| Target components | backend/control_bridge.py acquire/release_pid_lock, service file |
| Required changes | Use systemd ownership and a kernel-held lock if manual launch is required. Clean up only an acquired lock. Bound shutdown. |
| Prerequisites | 01 |
| Priority / complexity | P0 / S |
| Acceptance criteria | Two starts cannot both listen. Zero external termination signals on stale/reused PID or bind failure. |
| Verification | T03 with mocked processes and a disposable service. |

## VN-03 · Control access to the service and rotate credentials safely

| Field | Issue specification |
|---|---|
| Problem | 002, 003, 006. Loopback and caller-supplied headers do not identify a session user. |
| Target components | Python handler, BackendBridge, install.sh, main.xml, main.qml |
| Required changes | Specify same-user trust, remove public credential delivery, choose user-private IPC or owner-only provisioning, consolidate storage and handle rotation without replay of writes. |
| Prerequisites | 01, 02 |
| Priority / complexity | P0 / M |
| Acceptance criteria | Anonymous/foreign identity cannot obtain credentials or state. A valid instance recovers on rotation. No secret in logs or general settings. |
| Verification | T03–04. Fake peer identity, stale secret and two users. Check owned file modes offline. |

## VN-04 · Make clipboard history explicitly opt-in

| Field | Issue specification |
|---|---|
| Problem | 005. Sensitive history is part of background state. |
| Target components | get_system_state, clipboard operations, BackendBridge, configModules, StatsCard |
| Required changes | Remove history from snapshots, add gated on-demand fetch and separate enabled preference. Drop cached entries on disable/close/lock; confirm clear. |
| Prerequisites | 01, 03 |
| Priority / complexity | P0 / M |
| Acceptance criteria | Spy shows zero closed/disabled history calls. No history in general response. Cancel clear retains all sample rows. |
| Verification | T02, T06 with synthetic sensitive-looking placeholders. |

## VN-05 · Recover a truthful client snapshot

| Field | Issue specification |
|---|---|
| Problem | 006, 007, 027. Failed auth and transport errors look healthy or continue twice. |
| Target components | BackendBridge ensureToken/httpGet/httpPost/loadState, BrightnessModule, PowerProfileModule, StatsCard |
| Required changes | Separate connectivity, authorization, per-service capability and freshness. Add request IDs, single completion and explicit deadline/abort. Preserve displayed last observation only when marked stale. |
| Prerequisites | 03 |
| Priority / complexity | P0 / M |
| Acceptance criteria | Failed refresh disables unsafe actions. One bounded refresh on recovery. Zero duplicate completions and late overwrite. |
| Verification | T01, T03 with delayed DONE/error, stale token and service reappearance. |

## VN-06 · Make installation and rollback verifiable

| Field | Issue specification |
|---|---|
| Problem | 001, 017, 018, 024. Custom paths, partial deployment and removal can diverge. |
| Target components | install.sh, uninstall.sh, backend unit, package metadata and packaged backend |
| Required changes | Stage in temp directory, avoid writing source tree, install coherent versions, preflight required imports, report optional absences, verify KWin/service/instance, rollback owned files and clean each owned token copy. |
| Prerequisites | 01–05 |
| Priority / complexity | P0 / L |
| Acceptance criteria | Clean/repeat/upgrade/custom XDG yield one active instance/service. Every staged failure is reported and last working deployment recoverable. Removal twice is idempotent. |
| Verification | T09 in disposable VM with locked desktop, missing component and injected registration failure. |

## VN-07 · Synchronize native media/audio/radio controls

| Field | Issue specification |
|---|---|
| Problem | 012. Disabled or unsupported actions are offered. |
| Target components | StatsCard, MediaModule, MicrophoneModule, AudioModule, NetworkModule, BluetoothModule |
| Required changes | Bind appearance and dispatch to enabled flags, transient device presence, player capability and policy. Reconcile with external changes. Separate connected SSID from radio enabled. |
| Prerequisites | 05 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Unavailable actions cannot dispatch. Mock external device, session change and radio block update the correct control. |
| Verification | T06 and T14 on a test user with browser plus another MPRIS player. |

## VN-08 · Report physical sensor and power capabilities accurately

| Field | Issue specification |
|---|---|
| Problem | 007, 019, 028 and sensor unit handling. Unsupported profiles and unknown sensors get plausible labels. |
| Target components | main.num, BatteryModule, BrightnessModule, PowerProfileModule, StatsCard, Python setters |
| Required changes | Enumerate available profiles and device limits, distinguish AC from charging, format using sensor units, guard null/empty explicitly. Coalesce brightness updates and read back effective value. |
| Prerequisites | 05 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Absent sensor is unknown, bytes displayed with correct unit, full-on-AC distinct from battery discharge, setter returns actual effective level. |
| Verification | T01, T06, T14 with low-step backlight and two-profile machine. |

## VN-09 · Fix notification and clipboard interactions

| Field | Issue specification |
|---|---|
| Problem | 011, 014. Clear mask, long lists and unsupported actions confuse users. |
| Target components | NotificationModule, StatsCard clipboard/notification views, BackendBridge |
| Required changes | Implement appropriate history semantics, check default-action availability, resolve row identity during reorder, use bounded list and feedback after confirmed copy/clear. |
| Prerequisites | 04, 05 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Eligible notifications clear, live entries follow documented policy, last of 15 rows reachable, failed copy keeps context. |
| Verification | T06, T10–11 with expiring notification and long text. |

## VN-10 · Resolve weather, wallpaper and external tab races

| Field | Issue specification |
|---|---|
| Problem | 022, 025, 026. Old callbacks and competing open/tab owners can overwrite current intent. |
| Target components | main.qml weather/controller, WallpaperTransition, WallpaperCard, BackendBridge, toggle_island_tab |
| Required changes | Version forecast and transition requests, cancel stale timers, bind result to specific output/activity. Bound tab commands to valid instances and report no-target errors. |
| Prerequisites | 05 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Reordered cities and three quick wallpaper picks converge to latest intent. Failure produces feedback. Invalid/external tab commands never blank the card. |
| Verification | T01, T07, T12 with fake clock, rejected helper and disconnected display. |

## VN-11 · Unify pointer geometry and input regions

| Field | Issue specification |
|---|---|
| Problem | 009, 010, 021. Visible card and active pointer area diverge. |
| Target components | KWin main.js, main.qml overlay/dwell, Island size, configGeneral |
| Required changes | Transmit instance/output and logical visible geometry once per change. Replace transient KConfig hover writes. Use a bounded input surface and clear stale state on remap. |
| Prerequisites | 06, 07 |
| Priority / complexity | P0 / L |
| Acceptance criteria | 700px card stays open at x=730 on the geometry fixture. Closed/margin clicks pass to underlying app, even during transition. No cross-output opening. |
| Verification | T08, T10, T12, including negative origin and top panel. |

## VN-12 · Stop optional background work

| Field | Issue specification |
|---|---|
| Problem | 008. Broad polling runs while closed and duplicates native subscriptions. |
| Target components | Python state, BackendBridge, StatsCard, DockerModule, main.qml sensors |
| Required changes | Gate snapshots by demand, distinguish loaded-empty gallery, cache service capabilities, remove duplicate radio probes and coalesce updates. Expose counters only to local tests. |
| Prerequisites | 04, 05 |
| Priority / complexity | P1 / M |
| Acceptance criteria | No hidden clipboard/gallery/Docker reads, one in-flight refresh per scope; external changes reconcile on open or owner signal. |
| Verification | T02, T03 and T15 counters over ten closed minutes. |

## VN-13 · Make queue admission and duration predictable

| Field | Issue specification |
|---|---|
| Problem | 015, 016. New low priority can evict more urgent activity and duration preference is ignored. |
| Target components | EventQueue, module postEvent producers, main config |
| Required changes | Define priority, tie, preemption and stale expiry rules. Compare before eviction, add timestamps, use a common duration policy. |
| Prerequisites | 01 |
| Priority / complexity | P1 / S |
| Acceptance criteria | The five most eligible distinct pending items survive every arrival order. Changing configured duration affects built-in activity as documented. |
| Verification | T05 deterministic clock/permutation suite. |

## VN-14 · Isolate pages and profile image lifetimes

| Field | Issue specification |
|---|---|
| Problem | Large eager card and gallery increase dependency and rendering cost. |
| Target components | StatsCard, main, BaseModule, WallpaperCard, WallpaperTransition |
| Required changes | Extract page boundaries with narrow models and actions, gate optional imports with Loaders, virtualize large galleries and load the chosen effect. Preserve selection on reopen. |
| Prerequisites | 07–12 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Missing optional module leaves core visible. A 500-row model creates delegates proportional to viewport. Repeat open/close returns to stable post-warmup memory. |
| Verification | T06, T12, T15 with empty/large gallery and missing module. |

## VN-15 · Make full workflows keyboard and screen-reader operable

| Field | Issue specification |
|---|---|
| Problem | 013. Page shortcuts alone cannot reach pointer-only actions. |
| Target components | main overlay, Island, StatsCard, WallpaperCard, config UI |
| Required changes | Provide focusable entry/shortcut, named Qt controls, keyboard slider steps, reliable focus return and contextual Back/Escape. Enlarge icon hit areas. |
| Prerequisites | 09, 11 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Keyboard-only user can open, choose player transport, change level, browse history, edit search and close. Orca announces name/role/value. |
| Verification | T10–12 with focus traces and real assistive technology. |

## VN-16 · Respect theme, text scaling and reduced motion

| Field | Issue specification |
|---|---|
| Problem | Fixed typography, custom palette and full-screen effects do not adapt consistently. |
| Target components | configAppearance, Island, Equalizer, StatsCard, StatRow, WallpaperCard/Transition, tools |
| Required changes | Create semantic color roles, use native type sizes, add motion policy/Off, preserve orange mic cue, update sample scenes to current host contract. |
| Prerequisites | 11, 14, 15 |
| Priority / complexity | P1 / M |
| Acceptance criteria | All essential state visible with animation disabled. No unreachable text/actions at large font and min width. Current fixtures render without missing-host warnings. |
| Verification | T10–12 plus light/dark screenshot review. |

## VN-17 · Add native audio route selection

| Field | Issue specification |
|---|---|
| Problem | A volume change can target an unexpected device. |
| Target components | AudioModule and audio page |
| Required changes | List appropriate sinks/sources, set default through verified model API, indicate pending/denied, reselect on hotplug. |
| Prerequisites | 07, 15 |
| Priority / complexity | P1 / M |
| Acceptance criteria | Newly selected default matches native settings and unplug rebinds. Changing default never initiates recording. |
| Verification | T06, T14 plus headset/USB hotplug. |

## VN-18 · Add player choice and then seek

| Field | Issue specification |
|---|---|
| Problem | Multiple media owners and podcasts require target selection and position. |
| Target components | MediaModule, media page |
| Required changes | Add automatic/explicit player choice, then capability-gated time slider with stale-track protection. |
| Prerequisites | 07, 15; player choice before seeking |
| Priority / complexity | P1 / M |
| Acceptance criteria | Two-player test addresses correct owner. Seek disabled for live streams; old drag cannot move a new track. |
| Verification | T06, T14 with nonseekable/seekable players and termination. |

## VN-19 · Add optional paired-device and saved-network views

| Field | Issue specification |
|---|---|
| Problem | Radio toggle alone does not reconnect a known endpoint. |
| Target components | BluetoothModule, NetworkModule, controls page |
| Required changes | Deliver each picker separately; bind pending connection state, use native auth agents, hand off advanced pairing/new credentials to KDE. |
| Prerequisites | 07, 15, product decision after first feature |
| Priority / complexity | P2 / M each |
| Acceptance criteria | Only chosen paired/known target is acted on. External denial and disappearing target visible. No credentials stored by widget. |
| Verification | T06 and T14 for both device classes, feature off independently. |

## VN-20 · Select subsequent optional modules individually

| Field | Issue specification |
|---|---|
| Problem | Additional features compete for area and maintenance time. |
| Target components | configModules, main, StatsCard, NotificationModule; relevant adapters per proposal |
| Required changes | Choose one of output preference, notification groups, ordering, clipboard search or focus timer from usage feedback. Follow its bounded acceptance criteria in Feature proposals. |
| Prerequisites | 11–16; user demand |
| Priority / complexity | P2 / S–M per proposal |
| Acceptance criteria | Chosen module meets its named acceptance case and retains working compact mode when disabled. Unselected items remain deferred. |
| Verification | Run the per-feature test in FEATURE_PROPOSALS.md plus T10–13. |

## VN-21 · Run versioned packaging and recovery gates

| Field | Issue specification |
|---|---|
| Problem | A pass on one running workstation cannot establish release compatibility. |
| Target components | Tests, both KPackages, unit, installer and uninstaller |
| Required changes | Exercise current and oldest claimed Plasma/Qt versions, schema migration, cold startup, service loss, suspend and rollback. Narrow supported versions if needed. |
| Prerequisites | 06, 07–16, each enabled new feature |
| Priority / complexity | P0 release gate / M |
| Acceptance criteria | Actual tagged artifacts pass T09–16 on named versions. All high severity findings affecting enabled features closed or launch deferred. |
| Verification | Archive version manifests, independent readbacks, isolated logs and performance samples. |

## VN-22 · Publish accurate installation and privacy documentation

| Field | Issue specification |
|---|---|
| Problem | 020. Upstream URL, screenshots, helper lifecycle and network claims are obsolete. |
| Target components | README.md, demo fixtures, metadata, release notes |
| Required changes | Document correct fork/revision, true availability, dependencies, motion/monitor limits, clipboard and artwork behavior, troubleshooting, safe rollback. Rebuild demos from current release in isolated output. |
| Prerequisites | 21 |
| Priority / complexity | P1 release gate / S |
| Acceptance criteria | A new tester following only README installs matching files, identifies unavailable capability, and rolls back to a documented version. |
| Verification | Fresh-user rehearsal and review of screenshot vs actual tab arrangement. |
