# Client acceptance

## Visible cursor

23 Dec 2026, 0.11.5 (bc608ab). Out of combat, the user confirmed success with Open At set to Cursor. The log showed slot 4 previewed, the pointer hiding during A, native Quickdraw firing slot 4, and the temporary default and latch clearing. Combat cursor transitions remain unverified.

Outside combat, open at Cursor with the mouse visible and stationary. Hold B briefly and release. Reopen with the cursor visible, aim at a harmless action with the stick, release the stick and hold A briefly then release. Compare the saved button routes and EUI results after reload. Repeat at Fixed Position for comparison if needed.

## Baseline and evidence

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

- [ ] Clean install, existing saved data, reload, bounded logging and clean removal
- [ ] Native controller movement, camera suppression, centered stick, rapid direction changes, stable selection and immediate release
- [ ] Map, chat focus, other addons, unexpected close, timeout, disconnect, combat entry/exit and logout
- [ ] Verify no stuck input, protected-action errors, taint, or polling while idle
- [ ] Multiple menus, standalone integration, supported layouts and filtered or empty slots
- [ ] Confirm the exact intended action and cancel without execution, including stale or mismatched targets

## Before distribution

- [ ] Replace the diagnostic entry point with reviewed production code. Exclude test logging and tools.
- [ ] Verify LICENSE and BRANDING.md are included in the ZIP. Review third-party terms, attribution and any required notices before distribution.
- [ ] Review the pinned BigWigsMods Packager, build with uploads disabled and inspect the ZIP file list and hashes. Test an extracted clean install.
- [ ] Verify exact tag, approved commit, manifest, changelog, compatibility, protected credentials and authorized destinations. No development tags.
