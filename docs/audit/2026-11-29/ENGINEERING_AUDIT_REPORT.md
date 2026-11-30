# Virtual Notch for KDE Plasma 6 · engineering audit

**29 November 2026 · Release recommendation: hold the stable release.** The installed widget has working service registration, native media/audio integration paths and a distinctive compact interface. Its two most urgent installed defects are a credential handshake that cannot authenticate the caller's OS identity and a clipboard history read that runs with the feature disabled. The public installer also omits the helper on which several controls depend. Start with a release candidate pairing the exact applet, KWin script and service, then close the privacy and recovery gaps before adding a feature.

## What was audited

| Source of evidence | Result |
|---|---|
| GitHub | Default `main` and `feature/modular-dynamic-island` both pointed to `532fbd7ddfe041d53b790d0bbdccd156c7f5400e`. Live `git ls-remote --heads` reported those two heads. [Public source at audit revision](https://github.com/GaneshNil/plasma-virtual-notch/tree/532fbd7ddfe041d53b790d0bbdccd156c7f5400e) |
| Developer checkout | [Local source](</home/ganesh/Projects/Dynamic Island For KDE/plasma-virtual-notch>) on `fix/production-readiness` at `dc2c8c084931ad0d0ff92c3f60be07baeecb185b`. Clean tracked worktree before audit, ignored Python caches. Ten commits ahead, zero behind main. A diff covered 35 files. |
| Recent history | Public commits added controls, clipboard/profile/brightness actions and a wallpaper gallery. Local `db53804` attempted broad remediation, `86b6f43` moved service deployment, `ef34000` changed lifecycle/handshake, and `dc2c8c0` changed transition rendering. No current remote head included those last ten commits. |
| Installed payload | Recursive comparisons of the installed applet/KWin package against the local checkout had no source differences. Local source, packaged backend and service executable shared SHA-256 `fa3a37e0cc1ab7f494e57aa98886987636c8720ebc02cf625e1c456a55e4cb36`. Public Python source hash starts `7d27d056`. Installed user unit matched the local unit. This establishes on-disk identity. |
| Runtime | Fedora 45 Wayland, Plasma Workspace 6.8.3, KWin 6.8.1, Qt Declarative 6.11.2, Intel Core Ultra 5 225H and integrated Intel graphics. Plasma reported one instance, KWin reported the helper loaded, and systemd reported the bridge active with zero restarts. The public health endpoint returned healthy, version 2.0.0. No live system setting or desktop process was changed. |
| Prior reports | Eight local historical documents include a claim that all 47 previous issues were resolved. The current audit independently verified current paths and found counterexamples involving credentials, idle polling, missing values and removal. Reuse those documents as history, not test results for this revision. |
| Evidence limits | The review inspected all tracked paths, focused on executable/configuration sources, viewed historical rendered samples, ran static/fixture tests, queried non-sensitive runtime APIs and sampled the running helper. Live power, media, Wi-Fi, Bluetooth, clipboard and wallpaper mutations, screen-reader traversal, suspend and frame pacing remain validation work. |

## Project health · 5.0 / 10

Equal weighting across seven dimensions, rounded to one decimal. Scores reflect release readiness of the installed candidate. On this scale, 5 means functional architecture with significant verification or correctness gaps and 8 requires repeatable end-to-end evidence on the claimed targets. This is engineering judgment, separate from numerical performance measurements.

| Dimension | Score | Basis |
|---|---:|---|
| Functionality | 6 | Real native action paths, working registration and weather observations. Capability presentation, clear notifications, control availability and clipboard gating are incomplete. |
| Code quality | 5 | Cohesive native adapters and useful null handling in the bridge. Ruff catches an undefined name, state is duplicated, and the dashboard handles many unrelated actions. |
| Stability | 5 | Service up in observed session and isolated KPackage upgrade succeeded. Token rotation, PID reuse, interruption, suspend and rollback need attention. |
| Performance | 5 | Modest bridge CPU in one 30 s sample. Broad polling, background file/process queries and eager gallery delegates persist. No frame-pacing or whole-widget idle baseline. |
| Usability | 5 | Glanceable compact state, direct controls and a four-page dashboard. Pointer geometry, inaccessible actions, misleading ready states and fixed-height history undermine daily use. |
| Security and privacy | 4 | Improved local request validation, loopback bind and constrained file actions. Caller identity and unconditional sensitive collection remain release blockers. |
| Maintainability | 5 | Source grouped by service with installer and tests, but strong host coupling, private KDE imports, diverged release branches and outdated instructions raise support cost. |

## Ten problems to address first

| Order | Defect(s) | Release consequence |
|---:|---|---|
| 1 | BUG-001/002/020 · public packaging and bridge policy | A new user can get a different fork or a dashboard with no provider. Starting the old helper independently exposes sensitive actions without user authentication. |
| 2 | BUG-003 · installed credential bootstrap | Header metadata cannot prove that a local caller belongs to the intended user session. |
| 3 | BUG-005 · background clipboard collection | Every ordinary snapshot can include 15 private entries while clipboard is disabled. |
| 4 | BUG-004 · PID-file signaling | A stale PID can cause a signal to an unrelated process before startup. |
| 5 | BUG-006/007/027 · failed auth and stale state | Rejected or offline data can leave plausible controls active. Duplicate completion can issue more requests. |
| 6 | BUG-017/018/024 · partial deployment | Custom data paths, ignored service errors and leftover credential copies undermine upgrades and removal. |
| 7 | BUG-009/010/021 · pointer and output geometry | The supported 700px card can collapse under the pointer; transparent open margins require a real click-through test. |
| 8 | BUG-012/013 · disabled controls and keyboard access | Some controls remain available under disabled modules; keyboard navigation cannot complete routine actions. |
| 9 | BUG-008 · unconditional work | An inactive dashboard continues to probe Docker, BlueZ and other providers. |
| 10 | BUG-011/014 · notification clear and long clipboard lists | Clear uses empty flags and a full clipboard list exceeds the available height. |

The [bug register](BUG_REGISTER.md) documents 28 defect records with exact locations, evidence, confidence, reproduction, proposed fix and verification. The probable compositor-specific outcome is distinguished from source-confirmed behavior. No confirmed crash, privilege escalation, memory leak or browser compromise was observed.

## Functional completeness and measurement

The [feature matrix](FEATURE_STATUS_MATRIX.md) has 38 capability groups, including deployment and scoped subfeatures. One group is working and verified, 19 partially working, three broken and confirmed, seven implemented but untested, seven missing, and one unsupported by this Wayland implementation. These overlapping groups are unsuitable as a completion percentage.

The strongest end-to-end observations were service registration, loaded KWin script, recorded weather refreshes and target API availability. Three existing bridge test methods passed with synthetic providers and in-memory transport. Isolated tests verified parts of dispatch, including media Pause/Next and duplicate hover suppression. The actual desktop results of mutating controls remain unverified. Brightness and profile use desktop D-Bus APIs, radios use native QML, Docker is collected but has no visual consumer. Full tray hosting, network/device selection and media seek are absent.

In a 30-second uncontrolled sample, the service used two CPU ticks at 100 Hz, equivalent to **0.067% of one core**, and process RSS was **28,492 KiB** at both endpoints. This excludes Plasma, KWin, children and GPU activity. An independent state fixture reproduced 15 unwanted history entries from 21 synthetic rows. The geometry fixture reproduced an erroneous away event inside a 700px-wide card. [Measurements and threat analysis](PERFORMANCE_AND_SECURITY.md) · [Test evidence](TEST_PLAN.md)

## README and implementation

| Claim or expectation | Current evidence |
|---|---|
| Install the fork by following README | Clone example selects wnibraj upstream. The GitHub fork and installed fix branch also differ. |
| Two small pieces and no separate process | True architecture of installed build includes a systemd-managed Python process and two QML windows. |
| All clicks pass through | Closed input transparency is explicit. Expanded mode accepts input across a larger window. Actual open-margin behavior still needs a compositor check. |
| Only CPU temperature while closed | Battery subscriptions, bridge polling and optional file/service queries can remain active. |
| No network access without city | Loopback requests occur independently of weather. Remote art URLs supplied by a media player may trigger external image requests. |
| Installer checks listed QML dependencies | Installer checks commands, desktop availability and dbus-python. It does not comprehensively verify imported QML modules. |
| Screenshots reflect current UI | Sample card shows combined media/stats; current code has four pages and newer controls. No evidence the current mock context renders the entire applet correctly. |
| Survives sleep and Plasma 6.0+ | Screen change handling exists. The current hardware session alone establishes neither suspend recovery nor the full version range. |

## Recommended technical direction

Keep native KDE owners for audio, media, networking, Bluetooth and notifications. Give each page explicit capability, freshness, pending and error states. Move sensitive work behind explicit user action; let systemd own service lifecycle. Share one output and visible geometry definition between KWin and QML. Keep preferences in KConfig and deliver cursor events as ephemeral runtime state. Split the dashboard along its existing four pages and stop optional subscriptions when hidden. [Architecture and inventory](ARCHITECTURE_REVIEW.md) · [UI and motion](UI_UX_AUDIT.md)

After stabilization, the most valuable additions are audio route selection, explicit media player selection and guarded seeking, in that order. The proposals rank ten additions, evaluate the other requested candidates, identify private versus public APIs and compare this project with Plasma, Apple's Live Activities pattern and Linux notch implementations. [Feature proposals and comparison](FEATURE_PROPOSALS.md)

**First milestone:** establish the versioned candidate, remove side effects from test discovery, retire PID takeover, secure credential delivery/rotation, take history out of background snapshots, restore truthful failure states and verify clean install/rollback. Complete VN-01 through VN-06 before introducing a new module. [Development roadmap](DEVELOPMENT_ROADMAP.md) · [Implementation backlog](IMPLEMENTATION_TASKS.md)
