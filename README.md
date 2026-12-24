# Melotech: EUI Quickdraw Gamepad Support

**Beta 1 · 0.11.5**

A controller extension for EllesmereUI Quickdraw on WoW Forever (interface 16001). It uses Quickdraw's own menu, action configuration and selection visuals. No shared Melotech addon or controller remapping is required.

**Experimental live confirmation.** A delegates the selected slot to Quickdraw's secure Select button. Any configured action in that slot can execute. B follows Quickdraw's Cancel route. For a stationary pointer and a menu without a configured default, the addon temporarily supplies the slot via EUI's internal eqdDefault attribute during the click. If a visible cursor hides during stick use outside combat in Cursor mode, the addon also temporarily aligns eqdGX and eqdGY with the stable hidden pointer during Select. It does not edit profiles. This private interface can change on EUI updates.

For toggled ARC menus opened in combat, B uses Quickdraw’s native Cancel button when PAD2 was free at setup. Quickdraw owns cleanup on close. This requires its secure PostClick timing, internal secureButtons table, eqdLatched, eqdOwner and cancel frame reference. With the native B route verified, the right stick previews a slot for up to 20 seconds. Combat preview uses two frames with fixed input propagation to let movement pass before consuming the camera event. This relies on the undocumented event order observed by [ConsolePort](https://github.com/seblindfors/ConsolePort/blob/3aeaa652b028198934b03e8790ae34e0f09df2b1/ConsolePort/Controller/Radial.lua#L29-L33). Forever behavior still needs live verification. No persistent settings are written. If combat ends with the menu open, the normal stick listener resumes for the remaining preview time. Experimental combat A requires a full circle with no default, a stationary pointer and a free PAD1 at setup. Wait for the intended slot to highlight, center the stick and press A. The [Forever state driver](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua#L86-L118) normally evaluates changes every 0.2 seconds. A private secure header requests up to 90 samples per opening and retains the last valid direction. This depends on observed driver behavior. Quick flicks may be missed. Confirm only the visible highlight. The preview times out after 20 seconds but Quickdraw owns the combat bindings until closure. **Close with B before switching windows.** If the map closes while the same combat menu still owns A and B, preview resumes within the original time limit. The secure choice can change while the map is open. Verify the highlight before confirming. The combat guard can check an already-protected world map registered before combat. Unprotected windows remain a known focus risk. Diagnostics record binding and retention state on interruption without executing an action. Test only with harmless slots. Toggle support outside combat.

## Nested ARC menus outside combat

Aim at a submenu entry, center the stick, then aim at a child icon. For multiple rings, sweep at full tilt across the submenu. All children share one sweep in angular order, with wider aiming zones for closely spaced icons. Center again to retain the child. B closes Quickdraw. A delegates a verified child to native Select. This uses Quickdraw's internal eqdArmed attribute, claim geometry and HitTest. Combat submenu support is pending.

## Beta settings

Open **Options → AddOns → Melotech EUI Quickdraw**. Enable gamepad support outside combat. Show diagnostic messages in chat is a separate account setting and defaults off. The bounded test log remains available while enabled.

WoW reads the Lua file to display settings and provide `/meqd`. When disabled at login, no controller frames, hooks or gameplay events are initialized. Disabling mid-session stops input, event handling and secure sampling. Already installed hooks remain dormant until `/reload`. Disable the entire addon in WoW’s addon manager to prevent loading its settings too.

## Try the current diagnostic

If disabled, run `/meqd` once to enable controller support for this account. It stays enabled across reloads and logins. Run `/meqd` again to disable it immediately. Each eligible opening starts a fresh 20-second trial. Outside combat, open Quickdraw normally, aim and release the stick. Keeping the mouse still, tap A on a harmless action within 20 seconds. If the menu stays open, cancel with B. Use `/reload` to flush the bounded log. No profile edits are required. Unsupported or conflicting bindings skip the trial.

Only the installed EUI suite has been exercised. Standalone compatibility and other layouts remain unverified. Disabling this addon leaves Quickdraw's settings in place.

## License

The code and documentation are open source under the [Apache License 2.0](LICENSE). The Melotech name, logos and bundled icon are reserved separately. See [Branding and fork guidelines](BRANDING.md) before redistributing a build.

## Development

See [project instructions](AGENTS.md), [acceptance record](TESTING.md) and [change history](CHANGELOG.md). The manifest is authoritative for version and client compatibility. No release or upload job is enabled.
