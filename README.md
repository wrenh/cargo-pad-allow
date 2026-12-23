# Cargo pad allow

A small Factorio mod that adds one checkbox beside the native cargo landing
pad window:

- **Allow inventory pickups**: logistic robots can take items from the pad's
  main inventory.

The checkbox defaults to **enabled** for new landing pads. Each pad has its own
setting, which survives save/load and is not reset when its window is reopened.
Players viewing the same pad see a synchronized checkbox state after changes.

## Download and source

- [Factorio Mod Portal](https://mods.factorio.com/mod/cargo-pad-allow)
- [GitHub releases](https://github.com/wrenh/cargo-pad-allow/releases)
- [Source code and issues](https://github.com/wrenh/cargo-pad-allow)

## Requirements

- Factorio **2.1**.
- **Space Age**.

## Using the controls

Open a cargo landing pad's normal window. The **Logistics** panel
appears on its right by default. Toggle **Allow inventory pickups** to immediately update
that pad. The control uses a native GUI checkbox and does not replace the
landing pad UI.

Use the title-bar arrow to open the placement menu, matching Logistic Request
Editor: **Left**, **Right**, **Above**, **Below**, **Floating**, and **Center**.
Center switches to a centered floating window. Drag a floating window by its
title bar; placement and the last dragged position are remembered per player,
independently of the pad's pickup setting. Display changes recenter floating
windows so their controls remain reachable. Docking is relative to the whole
native landing pad window, not its individual circuit or request sections.

In Floating mode, the title-bar padlock locks or unlocks dragging, using the
same icons and tooltips as Logistic Request Editor. It starts unlocked and
remembers its state per player, including after docking or reopening a pad.
The button is hidden while docked. Center and display-change recovery still
work while locked.

Only logistic robot pickups from the main inventory are affected. Cargo
requests, cargo deliveries, inserters, trash collection and the pad's native
**Trash unrequested** setting are left unchanged.

The mod uses the pad's native provider setting rather than a global toggle or
a polling loop. Existing inventory-pickup settings are preserved. A custom
landing pad without the native provider point gets an explicitly unavailable,
disabled control instead of a misleading working checkbox.

## Local installation

Copy this folder into `%APPDATA%\Factorio\mods\cargo-pad-allow`,
excluding `.git`, `tests` and ZIP files, or install the local release ZIP in
that mods directory. Do not install the folder and ZIP at the same time.

Development source can stay in this project folder. Nothing is published or
installed into an active game by the tests.

The internal mod ID is `cargo-pad-allow`. Earlier local builds used
`cargo-landing-pad-logistics`, which belongs to an unrelated Mod Portal mod.
Remove only our earlier local ZIPs from the mods directory and enable
**Cargo pad allow** under the new ID. When loading an older save, do not
synchronize or install the unrelated mod to restore the previous ID.

Native per-pad pickup settings are not reset. Window placement preferences
belonged to the previous mod ID and start fresh at **Right** under the new ID.

## Packaging and ZIP drops

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\package.ps1
```

This writes the current version's ZIP to both this project folder and
`%APPDATA%\Factorio\mods`. It does not change `mod-list.json` or enable the mod
in a running game. Restart Factorio and enable the mod when ready.

## Tests

Run the focused unit, native robot-behavior and save/reload tests:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\run.ps1 `
  -FactorioPath 'D:\SteamLibrary\steamapps\common\Factorio\bin\x64\factorio.exe'
```

Tests use isolated mods, configuration and save data. Successful runs remove
their temporary directory; failures retain it and report the path. They cover
the enabled default, inventory pickups off/on/off with trash collection
unchanged, per-pad isolation, shared-player synchronization, stale/foreign GUI
events, placement controls, floating locks, position recovery and native save/load
persistence. The persistence check briefly starts a server bound only to
localhost on a dynamically chosen port, then stops it after saving.

Controller focus/navigation still needs a manual check in an interactive game.

## API references

- [Cargo landing pad pickup points](https://lua-api.factorio.com/latest/defines.html#defines.logistic_member_index).
- [LuaLogisticPoint.enabled](https://lua-api.factorio.com/latest/classes/LuaLogisticPoint.html#enabled).
- [Cargo landing pad GUI anchor](https://lua-api.factorio.com/latest/defines.html#defines.relative_gui_type.cargo_landing_pad_gui).

## License

Original code and documentation are MIT licensed; see [LICENSE](LICENSE).
The 144x144 thumbnail uses the supplied Factorio screenshot with transparent
padding to preserve its aspect ratio. Game artwork remains Wube artwork;
see [ARTWORK_NOTICE.txt](ARTWORK_NOTICE.txt).
