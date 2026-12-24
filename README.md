# Melotech: EUI Quickdraw Gamepad Support

**1.0.0 · WoW Forever**

Use your right stick to choose actions from your EllesmereUI Quickdraw menus while you keep moving with the left stick. Your menus, actions and opening key stay the same.

## Installation

Install EllesmereUI with Quickdraw enabled. For manual installation, download the addon ZIP from [GitHub Releases](https://github.com/MelotechWoW/MelotechEUIQuickdraw/releases) and extract it into your Forever client's `Interface\AddOns` folder. Check that `MelotechEUIQuickdraw\MelotechEUIQuickdraw.toc` is directly inside that folder. Start WoW and enable the addon in the AddOns list.

## Get started

1. In EllesmereUI, enable **Quickdraw** and set up a circular action menu.
2. Turn on **Toggle Menu Open**, assign keys for **Action Menu Keybind** and **Toggled Menu Select Action**, and set **Default Action** to **None**.
3. Outside combat, open **Options → AddOns → Melotech EUI Quickdraw** and check **Enable gamepad support**.
4. Open Quickdraw with your usual key or macro. Aim at an action, let go of the stick, then press **A**.

## Controls

| Control | What it does |
| --- | --- |
| Left stick | Move your character. |
| Right stick | Highlight an action. Release the stick to keep it highlighted. |
| A | Use the highlighted action. |
| B | Close the entire menu without using an action. |

**To open a submenu**, point at its icon, let the stick return to center, then aim again. If the icons form several rings, push the stick all the way out and sweep it across the submenu. Release when the action you want lights up, then press **A**.

## Tips and limitations

- Keep the mouse still while aiming. If you use **Open At → Cursor**, you can leave that setting on.
- Outside combat, a selection clears after 20 seconds without aiming. Move the right stick again to choose another action. In combat, press **B** and reopen Quickdraw if selection expires.
- If A or B already has a conflicting binding, gamepad support may stay inactive. Check your bindings before trying again.
- In combat, use a full circle and wait for the highlight before pressing **A**. Close Quickdraw with **B** before opening the map or another window. Some submenu icons are close together. Aim at the submenu, center the stick until it opens, then aim at a child and wait for its highlight before pressing **A**. Opening at a visible cursor in combat is still untested.
- Gamepad support has been tested with the full EllesmereUI suite. Standalone Quickdraw and other menu layouts are unverified.

## Settings

Turn gamepad support on or off outside combat with `/meqd` or the checkbox in **Options → AddOns → Melotech EUI Quickdraw**. The change takes effect immediately and applies across your account. Your Quickdraw settings stay intact.

To see troubleshooting messages, enable **Show diagnostic messages in chat** in the same panel. It’s off by default.

## License

The code and documentation are open source under the [Apache License 2.0](LICENSE). The Melotech name, logos and bundled icon are reserved separately. See [Branding and fork guidelines](BRANDING.md) before redistributing a build.
