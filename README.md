# Melotech: EUI Quickdraw Gamepad Support

An experimental controller extension for EllesmereUI Quickdraw on WoW Forever (interface 16001). It uses Quickdraw's own menu, action configuration and selection visuals. No shared Melotech addon or controller remapping is required.

**Prototype only.** The stick drives the highlight on an ARC menu. Quickdraw's secure confirmation can still follow the mouse. Do not use Select to fire the preview. A confirmation and B cancellation are not implemented.

## Try the current diagnostic

Enable EllesmereUI and Quickdraw. In a safe spot outside combat, run `/meqd` and open your usual Quickdraw toggle within 60 seconds. Hold B for one second, then close normally. The probe releases on hide, a recognized focus change, combat or a 20-second timeout. Use `/reload` to flush the bounded log to MelotechEUIQuickdrawDB.

Only the installed EUI suite has been exercised. Standalone compatibility and other layouts remain unverified. Disabling this addon leaves Quickdraw's settings in place.

## Development

See [project instructions](AGENTS.md), [acceptance record](TESTING.md) and [change history](CHANGELOG.md). The manifest is authoritative for version and client compatibility. No release or upload job is enabled.
