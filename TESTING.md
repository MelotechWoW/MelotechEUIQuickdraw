# Client acceptance

## 1.0.0 local candidate

The user accepted 86e698f in game. The follow-up removes diagnostic chat and its settings row. Verify the remaining checkbox and silent operation. Verify settings persistence, aim and release, A/B, movement, camera restoration and a submenu in ordinary combat. Watch for Lua errors or blocked actions. Avoid opening another window while the menu is active in combat. Native CurseForge packaging remains unverified until the first approved tag.

## Visible cursor

23 Dec 2026, 0.11.5 (bc608ab). Out of combat, the user confirmed success with Open At set to Cursor. The log showed slot 4 previewed, the pointer hiding during A, native Quickdraw firing slot 4, and the temporary default and latch clearing. Combat cursor transitions remain unverified.

Outside combat, open at Cursor with the mouse visible and stationary. Hold B briefly and release. Reopen with the cursor visible, aim at a harmless action with the stick, release the stick and hold A briefly then release. Verify the highlighted action fires and controls return. Repeat at Fixed Position for comparison if needed.

## Combat submenus (0.14.0)

In-game result (e74c183). The user reached all nine raid marker choices in combat. A applied the selected marker, B canceled normally, the camera stayed still and no errors were reported.

- [ ] Post-release backlog — refine aiming precision. The user found lining up individual markers awkward. Retest all nine choices after adjustments.

With harmless actions in a full circular menu, enter combat and aim at the parent. Center the stick and sweep across each ring. Verify the selected child remains highlighted after centering, A fires only that child, B cancels and camera control returns. Check reopening, leaving the submenu and no selection on the parent. Compare the nine-child sweep with ordinary navigation.

The secure handler matches eqdCAngle with the parent slot, validates eqdGBase, eqdGNum and eqdCR row data and sets eqdArmed. EUI owns child rendering and its native Select resolves the action. No ordinary Lua slot is passed into secure code.

## 0.15.0 compatibility checks

In-game pass (fcbf072). The user opened the world map with an action highlighted, closed the map and reopened Quickdraw both in and out of combat. No unexpected action fired. A and B worked normally after reopening, with no reported errors.

Simulated cases cover switching between two menus outside combat, a binding takeover, typing or timeout during A, reopening with a default in combat and exhausting the secure sample budget. These simulated cases still need live verification. Use harmless actions. Test changing menus, interruption and recovery, and check for blocked actions or Lua errors. Combat focus changes on unprotected frames and wall-clock timing still require live review.

## Selection expiry

On 0.15.0 and 0.15.1 the user observed no unintended action but camera rotation resumed before Quickdraw closed. Test after 25 seconds with the menu still focused. Check movement, camera suppression, B, camera restoration and fresh selection on reopen. The ordinary selection expires after 20 seconds. In combat the protected sample budget governs confirmation.

0.15.3 live trace showed a 47.425 second opening outside combat. Selection expired at 20.003 seconds. Both stick and camera events reached the listener afterward. Delivery alone does not verify suppression. In 0.15.4 (dc17dab), the user reported that the out-of-combat 25-second retest passed. Highlighting resumed, the camera stayed stationary and B closed the menu. Combat expiry uses a separate secure budget and still needs live verification.

Automated combat expiry regression (0.15.4). The Lua harness advances 1,500 simulated frames with a secure pulse every 12 frames. It runs all 90 samples, holds A across expiry, checks movement and camera routing after 25 simulated seconds, verifies the B binding and checks idle state after mocked EUI closure. Passed. The cadence is a test input. Native camera behavior and EUI teardown are not measured by this simulation. No timed manual combat encounter is required.

## Baseline and evidence

- 0.13.0 (309f2fd). User confirmed existing behavior passed in game.

- 0.12.0 (0cd6c92). User reported normal operation in and out of combat except combat submenu navigation. This limitation was documented in 0.11.5. No timing measurements were taken.

- 23 Dec 2026, 0.9.2 (6b53dea). The user reported apparent success testing release before A. Three combat openings highlighted and fired slot 1 with 24, 9 and 8 secure samples. Each cleared the default and restored bindings. Stick position at button-down was not logged. The user confirmed A did nothing before aiming. Subsequent changes from slot 3 to 1 fired slot 1. Two cancellations fired no slot.
- 0.9.3, 7ca8c6e — user reported faster response. Ten combat highlights spanned all three slots and ended on slot 1, which fired. Default cleared and bindings restored. No measured latency claim.
- 0.9.4, 84c4d34 — two map interruptions released stick handling. The map was unprotected. A no longer routed to Quickdraw while the map was visible. Slot 2 remained retained in the first run. Both canceled with no slot and restored bindings.
- 0.9.5, 2f8bead — four-slot combat ARC. Map redirected A. On closing the map, A returned with slot 2 retained and preview stopped. B canceled without execution, 35 samples recorded and bindings restored.
- 0.9.6, deb4e0d — four-slot combat ARC resumed on slot 2 after map closure, moved to 3 and 1, then canceled with no action.
- 0.10.0, c427044 — four-slot ARC opened nine native children in two rings. User reached only the two outer icons.
- 0.10.1, 4b57142 — user confirmed full-tilt navigation across the raid-marker submenu.
- 0.11.0, 4f60068 — both checkboxes displayed on the custom canvas, but A did not enter the panel.
- Beta 1, 0.11.1 (0d92383) — user reported stability after the native settings change. Re-enabling from a disabled login remains unverified in game.
- Release blocker — simulated map focus stopped the visual listener but a latched menu still accepted secure A for the prior slot. No live action test requested. Close with B before switching focus.

- 23 Dec 2026, 0.9.1 (bfec4cb). User confirmed combat A while holding aim. Menu 1 previewed and fired slot 1, closed, cleared the temporary default and restored PAD1, PAD2 and Escape. All 350 right-stick events had matching camera interceptions. Releasing the stick before pressing A remains unsupported.

- 23 Dec 2026, 0.9.0 (5afee37). User confirmed stationary camera and walking during combat aim. Two openings recorded 380 and 35 intercepted Camera events, 2 and 28 passed (magnitudes unknown), 166 and 20 Movement events. Both canceled without firing and restored bindings. Subsequent out-of-combat A fired slot 3. Event order remains undocumented.
- 0.8.4, 1058128 — user reported unchanged rotation. Later log showed unchanged yaw/pitch of 1.3/1.0 during aim.
- 0.8.3, 5298fad — GamePadCameraStick returned nil. No override applied. Camera moved, highlighting and B worked.
- 0.8.2, 5364b1b — cursor control dropped at samples 0 and 5. Camera moved. Walking, highlighting and cancellation worked.
- 0.8.1, 25d3c4f — cursor enabled at opening but off by first aim. Camera rotated in combat. All three slots highlighted, B escaped without firing and bindings returned.
- 0.8.0, 1a38965 — all three slots previewed. User observed camera rotation and walking. Cursor enabled at open. Preview stopped at combat exit four seconds before menu close. Timing of camera movement unknown.

- 23 Dec 2026, 0.7.1 (0b1ca7f). In combat, menu 1 (three-slot ARC) reached PostClick stage requested. B matched native Cancel (EUIQuickdrawButton1:MiddleButton). The user confirmed closure. The log showed escaped, no slot, PAD1 and PAD2 unbound and Escape restored to TOGGLEGAMEMENU.
- 0.7.0, 7e970a7 — combat menu 1 prepared but PAD2 was unbound while native Cancel was active. B cleared the target and left Quickdraw open.
- 0.6.2, 7eefc83 — live menu 1 exposed native Select and Cancel during combat. Escape closed without a slot or visible error.
- 23 Dec 2026, 89ac679, 0.6.1 — the secure combat state driver saw numeric right-stick coordinates. Stick motion, retention and execution remain unverified.

- Git baseline `df95e01`, version 0.2.6. WoW Forever interface 16001. Exact client build was not captured.
- Earlier prototypes, 23 Dec 2026, installed EUI 10.2.3. The user observed walking while aiming, camera return on close, map focus release, native highlighting on two and three slots, and matching dry checks for the first two macros. These observations apply to those experiments only.
- 23 Dec 2026, commit `021db60`, 0.2.6. B produced PAD2 (mapped index 6). B did not cancel. Normal toggle closed with no slot executed.
- 23 Dec 2026, e8bfb2c. Highlighted and centered B returned escaped with no slot or latch. Normal bindings returned. Map focus released the listener and B closed the map. Combat only simulated.

- 23 Dec 2026, bfe237b. A matched all three slots while aiming. After timeout A jumped. In a fresh trial centered A reported no direction and B canceled cleanly.
- 23 Dec 2026, b5a562a. Centered A matched retained slots 1 and 2. A on a new opening reported no direction. Both B exits restored bindings and cleared the latch.
- 23 Dec 2026, 8090d1a. Centered A on slot 3 sat the character down. B canceled and restored bindings. No visible Lua errors on the repeat test.
- 23 Dec 2026, 5fb9c11. Sit and automatic close worked with restored bindings. This was an isolated action test, not native Quickdraw confirmation.
- 0.5.0, 4b18e31. Slot 3 with no cursor movement had no native default. Select and configured Cancel resolved correctly. B canceled and bindings returned.
- 23 Dec 2026, 5da4fb8, 0.6.0. One opt-in covered three openings. The log shows B canceled without a slot, then A fired slot 3 and cleared the temporary default. Bindings returned after both closes. The user confirmed Sit, B cancel after reload and no visible errors.
- 23 Dec 2026, 5da4fb8, 0.6.0. /meqd released input immediately while open. The user confirmed camera control, continued disablement on reopening and no visible errors. After re-enabling, all three slots previewed and B canceled without firing. Bindings returned.
- 0.5.1 (2db88a5), Dec 23 2026, EUI 10.2.3 menu 1 — sit and highlight executed and closed the menu. Reload forwarded after temporary default cleanup. The log ends before the final result. Movement and camera worked after reload.

## Record each client run

Record commit, manifest version, client build, EUI version, date, steps, observed result and untested cases. Keep simulations separate. Never commit account files or macro bodies.

- [ ] Clean install, existing saved data, reload, silent operation and clean removal
- [ ] Native controller movement, camera suppression, centered stick, rapid direction changes, stable selection and immediate release
- [ ] Map, chat focus, other addons, unexpected close, timeout, disconnect, combat entry/exit and logout
- [ ] Verify no stuck input, protected-action errors, taint, or polling while idle
- [ ] Multiple menus, standalone integration, supported layouts and filtered or empty slots
- [ ] Confirm the exact intended action and cancel without execution, including stale or mismatched targets

## 0.16.1 release review

- Reproduced in the 0.16.0 simulator. The map closed while Settings was visible. Once Settings closed, the highlight was nil and A forwarded slot 2. The one-shot map callback had given up.
- Regression passed in 0.16.1. Combat preview follows the secure slot while movement and camera hooks yield to another window. The same menu and A/B routes must return before stick input resumes. The harness checks delayed binding restoration, overlapping Settings, typing, an intervening selection change and a protected panel opening between press and release.
- Remaining risk. The secure click can only check panels already protected and registered before combat. An unprotected window or text field may still receive overlapping inputs. Simulated success cannot establish native safety, taint behavior or real rendering. Keep the player warning. Check these cases during normal play before recommending release.
- Local DevKit snapshot verified after extraction. One MelotechEUIQuickdraw folder with the TOC, Probe.lua, MelotechSmall.tga, LICENSE and BRANDING.md, all matching source hashes. The external Lua harness passed against the extracted payload. The source benchmark again had zero short-window misses in 414 simulated phases and no measured retained growth after 10,000 cycles.
- Outstanding distribution work includes live performance comparison, clean client install and upgrade, attribution review and an upload-disabled build of the official release workflow. The local snapshot does not exercise BigWigsMods Packager. There is no publishing workflow in this revision.

## Automated acceptance and performance audit (0.16.0)

The 0.15 suite now exercises fresh, invalid and saved settings, login in combat with missing dependencies, 100 toggles, deferred opening after close, empty and unsupported layouts, hidden or changed cells, focus interruptions, fixed cursor behavior, disconnect and logout. Earlier coverage includes two ordinary menus, conflicts, stale confirmations, combat expiry, recovery and submenu selection. The simulated client uses mock frames, input, EUI and protected APIs. Real taint, native routing, unprotected focus in combat and standalone EUI integration remain unverified.

Run normal validation with `pwsh -NoProfile -File .tools/check.ps1`. To include the benchmark, set `$env:MEQD_BENCH='1'` in a fresh PowerShell session before running validation. The harness and benchmark are excluded from the addon.

### Simulated scheduling

Compared 0.15.4 at f1885c4 with 0.16.0, on the same host and harness. Each trial starts centered, waits a different number of update frames, sends a right-stick tilt before the next update and holds until the highlight appears. Delay counts full frame intervals through the first paint. A short miss means the highlight took longer than floor(Hz / 30) frames. It is a modeled window, not a measured human input. A tilt released entirely between updates can still be missed.

| Hz | Median ms before / after | p95 ms before / after | Short misses before / after | Held reads in 10 s before / after |
| --- | --- | --- | --- | --- |
| 60 | 33.33 / 16.67 | 50.00 / 16.67 | 20 / 0 | 200 / 200 |
| 90 | 33.33 / 11.11 | 55.56 / 11.11 | 36 / 0 | 180 / 180 |
| 120 | 33.33 / 8.33 | 58.33 / 8.33 | 52 / 0 | 171 / 172 |
| 144 | 27.78 / 6.94 | 55.56 / 6.94 | 72 / 0 | 180 / 180 |

Only one selection paint per ten-second steady hold. The new wakeup affects center crossings outside combat. Motion between directions while tilted retains periodic sampling. Combat sampling is unchanged.

### Host Lua cost

LuaJIT 2.1.1736781742 in interpreter mode on Windows. Median and p95 are over 21 batch means from os.clock after warmup. Gross Lua allocation per operation uses 1,000 iterations with collection stopped. Numbers include mock costs. The blank callback measured 0.00 / 0.01 microseconds, and a mocked device read alone allocated 400 bytes. Coarse timing makes small differences inconclusive.

| Operation | Batch size | Median µs before / after | p95 µs before / after | Gross bytes after |
| --- | --- | --- | --- | --- |
| Open and close | 2000 | 1.50 / 1.50 | 2.00 / 2.00 | 600 |
| Ordinary frame at 60 Hz | 20000 | 0.35 / 0.35 | 0.35 / 0.35 | 133.2 |
| Held input frame at 60 Hz | 20000 | 0.35 / 0.40 | 0.40 / 0.40 | 133.2 |
| A down, release and mock cleanup | 3000 | 2.33 / 2.67 | 2.67 / 2.67 | 1112 |
| Combat preview frame | 20000 | 0.25 / 0.25 | 0.30 / 0.30 | 0 |
| Secure pulse | 10000 | 0.50 / 0.50 | 0.60 / 0.60 | 400 |

Both runs showed zero new frames and 0.00 KiB net Lua growth after collection across 10,000 additional open/close cycles. Disabled and closed states had no addon OnUpdate. Enabled idle keeps a registered combat driver. Host timing excludes native driver costs, display, actual action execution and rendering. The live EUI-only comparison and end-to-end timing remain open.

## 1.0.0 readiness audit

Static review of 0.11.5 (bc608ab). Local validation and simulated Lua tests passed. No live performance measurements or new combat results are implied.

### Correctness before optimization

- [ ] Verify that combat A cannot fire an unseen selection. See the 0.16.1 review for protected panel guards and unprotected focus risks. Test typing, other panels, interruption between press and release, timeout, combat transitions and stale input after reopening. Record actual EUI results and confirm normal controls return. Narrow supported behavior if safe confirmation cannot be guaranteed.
- [ ] Reconcile the 20-second preview deadline and 90 secure samples with EUI's own menu lifetime. Verify expiry, B and reopen including after a map interruption. Do not simply remove safety bounds.
- [ ] Test cursor hiding in combat separately. Outside combat verify real mouse movement, changed slots, failed clicks and cleanup of temporary eqdGX, eqdGY and eqdDefault. Verify multiple menus, conflicts, existing defaults and unsupported layouts preserve native controls.

### Performance and simplicity

- [x] 0.12.0 removes routine telemetry. The 1.0.0 candidate also removes optional chat output.
- [x] 0.12.0 removes duplicate mapped reads during secure aim. Simulated tests cover repaint recovery. Live latency measurement remains pending.
- [ ] Measure disabled, enabled with menu closed, sustained aiming, rapid open/close and combat on the same client and hardware. Compare the beta and candidate against EUI alone. Record sample counts, instrumentation overhead, CPU, frame time, allocations, median and p95 latency to highlight, confirm and restore. Count wrong actions and dropped presses separately. Verify no idle OnUpdate, stuck overrides or accumulating callbacks after repeated toggles. Include the registered combat driver in idle measurements.

### EUI integration boundary

0.13.0 separates arcSlot, buildSweep and childSlot from the controller session. The geometry argument supplies Quickdraw's ChildRingPos and HitTest. The live view still owns selection and rendering. The tests feed identical directions through ordinary Lua (radians) and restricted combat handlers (degrees), center the stick and confirm through each route.

For integration within EUI, use its existing menu lifecycle and selector. Retain the gamepad direction and camera handling. A native secure selection path could validate the retained slot against the current menu and clear it on teardown, eliminating external frame discovery, binding verification and temporary default and pointer changes. Never pass an insecure preview into protected execution. Combat submenus still require independent secure validation.

- [ ] Keep stick direction, retention, submenu navigation and camera handling independent of addon settings and logging. Isolate private EUI frame discovery, route validation and temporary attribute changes. Keep rendering, menu data, bindings and action execution with Quickdraw. Document secure and ordinary selection parity with shared input cases.
- [ ] For an EUI port, identify where Quickdraw could accept a stick-selected slot in its own secure selector and clear it with its own menu state. List standalone workarounds that could then disappear. Avoid introducing a second menu model or a generic framework.
- [ ] Declare the tested scope in the player README and complete the distribution checks below.

## Before distribution

- [ ] Replace the diagnostic entry point with reviewed production code. Exclude test logging and tools.
- [ ] Verify LICENSE and BRANDING.md are included in the ZIP. Review third-party terms, attribution and any required notices before distribution.
- [ ] Review the pinned BigWigsMods Packager, build with uploads disabled and inspect the ZIP file list and hashes. Test an extracted clean install.
- [ ] Verify exact tag, approved commit, manifest, changelog, compatibility, protected credentials and authorized destinations. No development tags.


## Implementation notes for beta testing

**Experimental live confirmation.** A delegates the selected slot to Quickdraw's secure Select button. Any configured action in that slot can execute. B follows Quickdraw's Cancel route. For a stationary pointer and a menu without a configured default, the addon temporarily supplies the slot via EUI's internal eqdDefault attribute during the click. If a visible cursor hides during stick use outside combat in Cursor mode, the addon also temporarily aligns eqdGX and eqdGY with the stable hidden pointer during Select. It does not edit profiles. This private interface can change on EUI updates.

For toggled ARC menus opened in combat, B uses Quickdraw’s native Cancel button when PAD2 was free at setup. Quickdraw owns cleanup on close. This requires its secure PostClick timing, internal secureButtons table, eqdLatched, eqdOwner and cancel frame reference. With the native B route verified, the right stick previews a slot for up to 20 seconds. Combat preview uses two frames with fixed input propagation to let movement pass before consuming the camera event. This relies on the undocumented event order observed by [ConsolePort](https://github.com/seblindfors/ConsolePort/blob/3aeaa652b028198934b03e8790ae34e0f09df2b1/ConsolePort/Controller/Radial.lua#L29-L33). No persistent settings are written. If combat ends with the menu open, the normal stick listener resumes for the remaining preview time. Experimental combat A requires a full circle with no default, a stationary pointer and a free PAD1 at setup. Wait for the intended slot to highlight, center the stick and press A. The [Forever state driver](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua#L86-L118) normally evaluates changes every 0.2 seconds. A private secure header requests up to 90 samples per opening and retains the last valid direction. This depends on observed driver behavior. Quick flicks may be missed. Confirm only the visible highlight. The preview times out after 20 seconds but Quickdraw owns the combat bindings until closure. **Close with B before switching windows.** If the map closes while the same combat menu still owns A and B, preview resumes within the original time limit. The secure choice can change while the map is open. Verify the highlight before confirming. The combat guard can check already-protected panels registered before combat. Unprotected windows remain a known focus risk. Test only with harmless slots. Toggle support outside combat.

Aim at a submenu entry, center the stick, then aim at a child icon. For multiple rings, sweep at full tilt across the submenu. All children share one sweep in angular order, with wider aiming zones for closely spaced icons. Center again to retain the child. B closes Quickdraw. A delegates a verified child to native Select. This uses Quickdraw's internal eqdArmed attribute, claim geometry and HitTest. Combat submenu testing is tracked above.

WoW reads the Lua file to display settings and provide `/meqd`. When disabled at login, no controller frames, hooks or gameplay events are initialized. Disabling mid-session stops input, event handling and secure sampling. Already installed hooks remain dormant until `/reload`. Disable the entire addon in WoW’s addon manager to prevent loading its settings too.

If disabled, run `/meqd` once to enable controller support for this account. It stays enabled across reloads and logins. Run `/meqd` again to disable it immediately. Outside combat, a centered choice expires after 20 seconds of inactivity. Tilt again to resume. Outside combat, open Quickdraw normally, aim and release the stick. Keeping the mouse still, tap A on a harmless action within 20 seconds. If the menu stays open, cancel with B. No profile edits are required. Unsupported or conflicting bindings skip the trial.

## Native CurseForge pilot

Configure the public GitHub source, automatic packaging for tags only and the private webhook per [CurseForge instructions](https://support.curseforge.com/support/solutions/articles/9000197281-automatic-packaging). Confirm the required EllesmereUI relation (1477613) on the first file. Never store the webhook URL or token in this repository.

Before creating any remote tag, check the approved SHA on origin, run the checks and preview the DevKit release with RELEASE.md. Reserve tags for approved releases only. Plain version tags are stable on CurseForge. Do not publish this beta with DevKit's plain tag. Keep tag creation restricted. Never use a test tag on the connected repository.

The tag may trigger CurseForge before GitHub assets are available. Check deliveries, both file listings, Forever detection, notes, dependency, license and extracted runtime files independently. If either side fails, preserve the tag and repair only the missing side at the same SHA. Never retag or blindly retry. GitHub's permanent ZIP remains independent. The archives may have different hashes. No separate upload integration runs for this pilot.


## Live frame audit, 0.16.1 (0ca4b7c), 2026-12-24

Forever, interface 16001. DevKit full observer with menu visibility counters on a temporary copy. In 60 seconds of normal play, 15,375 frames averaged 3.902 ms. P95 was at most 5 ms, maximum 18 ms and none exceeded 50 ms. Two visible openings totaled 647 frames over 2.507 seconds (3.875 ms mean). The other 14,728 frames averaged 3.904 ms. Estimated observer body cost was 3.488 microseconds/frame. All five runtime hashes matched clean source after restoration.

No evident frame-time regression during these brief openings. This whole-client observation cannot isolate addon CPU, memory, combat costs or input latency. No matched disabled baseline was captured.
