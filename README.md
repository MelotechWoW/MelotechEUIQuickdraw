# Melotech: EUI Quickdraw Gamepad Support

An experimental controller extension for EllesmereUI Quickdraw on WoW Forever (interface 16001). It uses Quickdraw's own menu, action configuration and selection visuals. No shared Melotech addon or controller remapping is required.

**Prototype only.** The stick drives the highlight on an ARC menu. Quickdraw's secure confirmation can still follow the mouse. Do not use Select to fire the preview. A can request the exact /sit emote once per trial through a dedicated secure button. All other actions are dry checks. Both PAD1 and PAD2 must be unbound. B cancellation is experimental and requires an unbound PAD2 and a latched menu with Quickdraw’s verified Escape route.

## Try the current diagnostic

Enable EllesmereUI and Quickdraw. In a safe spot outside combat, run `/meqd` and open your usual Quickdraw toggle within 60 seconds. Wait for the ready message and aim at the /sit emote, release the stick and tap A. The last highlight stays selected until you aim elsewhere or the trial ends. The sit request should close Quickdraw automatically. If it stays open, tap B to cancel. The probe releases on hide, a recognized focus change, combat or a 20-second timeout. Use `/reload` to flush the bounded log to MelotechEUIQuickdrawDB.

Only the installed EUI suite has been exercised. Standalone compatibility and other layouts remain unverified. Disabling this addon leaves Quickdraw's settings in place.

## Development

See [project instructions](AGENTS.md), [acceptance record](TESTING.md) and [change history](CHANGELOG.md). The manifest is authoritative for version and client compatibility. No release or upload job is enabled.
