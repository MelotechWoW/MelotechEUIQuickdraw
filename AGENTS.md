# Melotech EUI Quickdraw development

The user wants EUI's quality standards to be the benchmark for this addon.
Check applicable upstream guidance, including the installed EllesmereUI/PLUGINS_API.md.
The checks below are project requirements, not an official EUI certification.

- Keep Quickdraw responsible for rendering, profiles, selection and secure action execution wherever possible. Never edit installed EUI files. Prefer public APIs and document any dependency on internal frames or fields.
- Preserve native Forever gamepad movement, bindings and other addons' input state. Stay idle outside a visible, focused Quickdraw menu. Avoid persistent settings changes and competing writes. Fail safely if integration is unavailable.
- Verify release on close, focus loss, combat transitions, errors, reload and logout. Check for taint, protected-action errors, stale overrides and idle polling. Test multiple menus and standalone Quickdraw before claiming support.
- Keep experimental builds opt-in. Preserve the user's /meqd macro. Use bounded local logs and concise in-game tests. Distinguish simulated results from observed client behavior. Validate each milestone before advancing.
- Keep the addon independently removable. Exclude development instructions and test-only diagnostics from release packages.

## Performance

Hyper performance is a core requirement. Treat responsiveness and resource use as release criteria. Preserve secure action correctness and native movement while optimizing.

- Keep addon polling and stick handling off when idle. Scope active work to visible, focused menus.
- Keep frequent input handlers small. Avoid per-event allocations, repeated lookups, redundant repaints and production logging in hot paths.
- Measure stick-to-highlight latency separately from confirmation and cleanup. Distinguish secure sampling time from addon processing and rendering time.
- Compare CPU time, frame time and allocation rates against native Quickdraw under equivalent conditions. Record evidence in TESTING.md. Flag unmeasured costs and regressions explicitly. Simulated timing alone cannot establish live performance.

## Development loop

Use this repository as source. The AddOns folder is a runtime deployment target only. Read [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md). Keep the TOC version authoritative and update CHANGELOG.md for each version. Use 0.x.y during development.

From the repository root run the same validation command locally and in CI:

```powershell
pwsh -NoProfile -File .tools/check.ps1
```

Requires PowerShell 7.2+, Git and lua5.1 on PATH. Windows can also use the installed 64-bit OBS Lua 5.1 library. The tests simulate WoW frames and cannot establish secure behavior in the client.

Review the diff, commit locally and obtain confirmation for pushes. To deploy a validated working tree, pass the actual Forever AddOns directory:

```powershell
pwsh -NoProfile -File .tools/deploy.ps1 -AddOns 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns'
```

The deploy script refuses unexpected entries and verifies SHA-256 after copying. Record in-game results by commit in TESTING.md. Keep the runtime lists in the manifest, checks and deployment in sync. No development tags or uploads. The current .pkgmeta describes the prototype layout only. Review the release checklist before enabling any distribution.
