# Melotech EUI Quickdraw development

The user wants EUI's quality standards to be the benchmark for this addon.
Check applicable upstream guidance, including ../EllesmereUI/PLUGINS_API.md.
The checks below are project requirements, not an official EUI certification.

- Keep Quickdraw responsible for rendering, profiles, selection and secure action execution wherever possible. Never edit installed EUI files. Prefer public APIs and document any dependency on internal frames or fields.
- Preserve native Forever gamepad movement, bindings and other addons' input state. Stay idle outside a visible, focused Quickdraw menu. Avoid persistent settings changes and competing writes. Fail safely if integration is unavailable.
- Verify release on close, focus loss, combat transitions, errors, reload and logout. Check for taint, protected-action errors, stale overrides and idle polling. Test multiple menus and standalone Quickdraw before claiming support.
- Keep experimental builds opt-in. Preserve the user's /meqd macro. Use bounded local logs and concise in-game tests. Distinguish simulated results from observed client behavior. Validate each milestone before advancing.
- Keep the addon independently removable. Exclude development instructions and test-only diagnostics from release packages.
