# Changelog

## 1.0.0

First release for WoW Forever. Requires EllesmereUI with Quickdraw enabled.

- Aim with the right stick, release it to keep the highlight, then press A to select or B to cancel. The left stick stays available for movement.
- Use circular menus and submenus in and out of combat. To enter a submenu, highlight it, center the stick, then aim again.
- Enable gamepad support under **Options → AddOns → Melotech EUI Quickdraw**. In Quickdraw, turn on **Toggle Menu Open**, bind the menu and select actions, and set **Default Action** to **None**.

In combat, use a full circle and wait for the highlight before pressing A. Close Quickdraw before typing or opening other windows. Some windows cannot block controller actions. If selection expires, press B and reopen the menu.

## 0.16.1

- Keep the combat highlight synchronized across overlapping windows. Resume stick control only after the same menu and bindings return.
- Reject combat confirmation while a registered protected panel is visible. Close Quickdraw before switching windows because unprotected panels can still receive overlapping input.

## 0.16.0

- Check the right stick on the next focused frame when it leaves or returns to center outside combat. Holding a direction keeps the existing sampling rate.
- Expand automated coverage for interruptions, settings and repeated use. Add a development-only benchmark.

## 0.15.4

- Keep stick navigation active outside combat after an idle selection clears. Aim again without reopening the menu. Remove the temporary camera trace and per-opening timer.

## 0.15.3

- Record temporary startup and menu setup checkpoints so skipped openings can be distinguished from missing input events.

## 0.15.2

- Temporary local diagnostics for camera control after expiry. Retain at most three menu summaries, with no action contents.

## 0.15.1

- Keep camera suppression and B available when selection expires while Quickdraw still has focus. Follow the secure selection budget in combat.

## 0.15.0

- Recheck A and B bindings before confirming outside combat. Discard a previous combat selection when another menu opens, including menus with their own default action.
- Stop combat confirmation when the secure sampling budget expires. Preserve the existing submenu aiming behavior.

## 0.14.0

- Add experimental combat submenu navigation for full circular Quickdraw menus. Center the stick after highlighting the parent, then aim at a child and press A. B closes the whole menu.
- Validate the child against EUI’s secure submenu geometry and delegate execution to Quickdraw.

## 0.13.0

- Separate stick navigation from menu state and consolidate Quickdraw integration checks. Preserve native actions, controls and settings.
- Check matching selection and confirmation across combat and ordinary menus at sector boundaries.

## 0.12.0

- Remove routine saved traces, button and stick counters, movement speed tracking and diagnostic timers. Optional chat messages remain available.
- Use the secure combat selection directly for preview. Check for a lost highlight without polling the device a second time.

## 0.11.5

- Preserve the stick slot when a visible cursor hides off-center. Reject subsequent displacement from that hidden position. Out-of-combat Cursor mode only.

## 0.11.4

- Handle a hidden pointer snapping to screen center after opening at a visible cursor outside combat. Temporarily align EUI's internal eqdGX/eqdGY for native Select and restore them after the click. Client verification pending.

## 0.11.3

- Restore a cleared stick highlight out of combat in Cursor mode while the pointer remains at its opening position. Preserve conflicting mouse selections.

## 0.11.2

- Trace cursor visibility, position mode and A/B routing during out-of-combat diagnosis. No changes to bindings or EUI settings.

## 0.11.1

**Beta 1** — First beta for WoW Forever. Includes ARC navigation, retained combat selection, native A and B actions, out-of-combat submenus and gamepad-accessible settings.

- Use native settings-list checkboxes so Forever can focus both options from the AddOns sidebar with a gamepad.

## 0.11.0

- Add a native AddOns options panel with saved gamepad and chat toggles. Chat defaults off. Keep /meqd synchronized with the panel.
- Defer controller initialization until enabled. Disable runtime events, input listeners and the secure sampling driver on opt-out.

## 0.10.1

- Make every row of an ARC submenu reachable at full stick tilt by ordering children by angle. Leave single-row hit testing unchanged.

## 0.10.0

- Add out-of-combat steering for native Quickdraw ARC submenus. Use Quickdraw’s own child hit testing and filtered slot list.

## 0.9.6

- Restore combat steering and display the secure selection after the map closes when the same menu regains focus and both bindings. Preserve the original timeout.

## 0.9.5

- Avoid reinitializing the combat menu on native Cancel and Select presses. Log A routing after the map closes during an interrupted opening.

## 0.9.4

- Check world map visibility when available to secure code. Log interrupted combat selection state and ignore delayed observations from closed menus.

## 0.9.3

- Display changed combat selections on the first focused frame after secure sampling. Release the stick listener when secure sampling ends. Warn if another window interrupts combat preview.

## 0.9.2

- Test secure stick retention for combat A on full-circle menus. Paint the retained slot through Quickdraw and reject a conflicting live direction.

## 0.9.1

- Test secure combat A delegation for full-circle ARC menus. Capture stick direction at A press and forward on release. Centered presses are ignored.

## 0.9.0

- Remove temporary camera settings. Test separate movement and camera event handling during combat preview using fixed propagation flags.

## 0.8.4

- Test temporary gamepad yaw and pitch speeds as a pair during combat preview. Log baseline, aim and release values.

## 0.8.3

- Replace cursor requests with a scoped temporary camera-stick mapping during combat preview. Skip unsupported, locked and secure settings.

## 0.8.2

- Log early cursor loss and retry once on the same focused combat ARC menu after the opening input settles.

## 0.8.1

- Resume normal stick handling if combat ends during preview. Preserve the original timeout and log cursor state during combat aim.

## 0.8.0

- Preview and retain right-stick aim in combat using the existing Quickdraw ARC highlight. Test temporary cursor control for camera suppression. Combat A remains unsupported.

## 0.7.1

- Request combat B after Quickdraw processes the opening click and log the secure setup stage.

## 0.7.0

- Add experimental B cancellation through Quickdraw’s secure cancel owner for toggled ARC menus opened in combat. Toggle support outside combat.

## 0.6.2

- Replace the secure stick diagnostic with read-only verification of native ARC bindings and close results in combat.

## 0.6.1

- Check secure right-stick availability once on combat entry while opted in. Combat controls remain disabled.

## 0.6.0

- Use `/meqd` once to opt in across menu openings and reloads. Repeat to disable.
- Keep the 20-second limit per opening and isolate callbacks between openings.

## 0.5.1

- Test live out-of-combat Select delegation for an unmoved pointer and an empty default. Supply only the retained slot for the duration of the hardware click. Quickdraw owns execution and closure.

## 0.5.0

- Remove the action-specific test, local action resolution and forced close. Observe Quickdraw's active menu and Select command, and delegate B to the verified Cancel route. A compares targets without executing anything.

## 0.4.1

- Ask Quickdraw to close via its own internal close routine after dispatching the verified sit emote. Keep the menu open for dry checks and B available if automatic closure is unsupported.

## 0.4.0

- Test a single out-of-combat /sit request through a dedicated secure button when both A edges agree on Quickdraw's sit emote. Other actions remain dry checks. B closes the menu.

## 0.3.2

- Retain the last highlighted ARC slot when the stick centers so the same thumb can press A. A remains a dry check. Clear the selection on release of menu ownership.

## 0.3.1

- Test A against live stick direction, highlight and prepared action without executing it. Skip the trial if either button already has a binding.

## 0.3.0

- Test a temporary B binding to the active palette's verified Escape route. Skip conflicting bindings and use a secure state driver for combat cleanup.
- Remove the general gamepad button listener. Confirmation remains a dry check.

## 0.2.6

- Observe controller button events alongside mapped inputs during the opt-in B-button test.
- Use Quickdraw's ARC selection visuals and compare the highlighted slot with prepared actions without executing them.
- Retain movement while steering with the right stick in the tested native gamepad setup.
- Establish the repository baseline, read the version from the manifest and add development checks.

Earlier experiments predate the Git baseline. This version is a development build.
