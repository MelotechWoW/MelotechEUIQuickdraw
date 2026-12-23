# Melotech: EUI Quickdraw Gamepad Support

An experimental controller extension for EllesmereUI Quickdraw on WoW Forever (interface 16001). It uses Quickdraw's own menu, action configuration and selection visuals. No shared Melotech addon or controller remapping is required.

**Binding diagnostic.** Use your usual toggle macro or Quickdraw menu key. B follows the active menu's verified Cancel command, using Escape if no cancel key is set. A compares the highlighted slot with the unmoved pointer default. It never executes actions. Quickdraw's own Select key still uses the mouse, so avoid that key during the test.

## Try the current diagnostic

Outside combat run `/meqd`, open Quickdraw within 60 seconds, aim and release the stick. Keeping the mouse still, tap A then B within 20 seconds. Use `/reload` to flush the bounded log. No profile edits are required. Unsupported or conflicting bindings skip the trial.

Only the installed EUI suite has been exercised. Standalone compatibility and other layouts remain unverified. Disabling this addon leaves Quickdraw's settings in place.

## Development

See [project instructions](AGENTS.md), [acceptance record](TESTING.md) and [change history](CHANGELOG.md). The manifest is authoritative for version and client compatibility. No release or upload job is enabled.
