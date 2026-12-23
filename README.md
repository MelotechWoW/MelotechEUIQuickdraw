# Melotech: EUI Quickdraw Gamepad Support

An experimental controller extension for EllesmereUI Quickdraw on WoW Forever (interface 16001). It uses Quickdraw's own menu, action configuration and selection visuals. No shared Melotech addon or controller remapping is required.

**Experimental live confirmation.** A delegates the selected slot to Quickdraw's secure Select button. Any configured action in that slot can execute. B follows Quickdraw's Cancel route. For a stationary pointer and a menu without a configured default, the addon temporarily supplies the slot via EUI's internal eqdDefault attribute during the click. It does not edit profiles. This private interface can change on EUI updates.

With controller support enabled, a one-time diagnostic checks for numeric right-stick coordinates in secure code on combat entry. It logs only availability after combat. It does not enable combat selection.

## Try the current diagnostic

Run `/meqd` once to enable controller support for this account. It stays enabled across reloads and logins. Run `/meqd` again to disable it immediately. Each eligible opening starts a fresh 20-second trial. Outside combat, open Quickdraw normally, aim and release the stick. Keeping the mouse still, tap A on a harmless action within 20 seconds. If the menu stays open, cancel with B. Use `/reload` to flush the bounded log. No profile edits are required. Unsupported or conflicting bindings skip the trial.

Only the installed EUI suite has been exercised. Standalone compatibility and other layouts remain unverified. Disabling this addon leaves Quickdraw's settings in place.

## Development

See [project instructions](AGENTS.md), [acceptance record](TESTING.md) and [change history](CHANGELOG.md). The manifest is authoritative for version and client compatibility. No release or upload job is enabled.
