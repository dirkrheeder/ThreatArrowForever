# Threat Arrow Forever

<img src="assets/logo.png" alt="Threat Arrow Forever logo" width="180">

**Know which enemy needs your attention, even in the middle of a large pull.**

Threat Arrow Forever is a lightweight, standalone tanking addon for World of Warcraft: Forever. It displays a prominent, customisable downward arrow above the visible enemy with the highest available threat warning. The arrow follows changing threat conditions without replacing your nameplate addon or automatically changing your target.

[CurseForge project](https://www.curseforge.com/wow/addons/threat-arrow-forever) · [Report an issue](https://github.com/dirkrheeder/ThreatArrowForever/issues)

## Features

- A single configurable arrow prioritises enemies with lost or insecure threat.
- Automatically updates as threat warnings change; stays on the current enemy when priorities are equal.
- Live warnings require combat and your assigned group role to be Tank.
- Raid groups and raid instances are excluded by default. Enable **Show in raid** if desired.
- In-game settings window with an appearance preview, adjustable arrow width, height, vertical offset, opacity and colour presets.
- Manual show/hide controls and preview and demo modes for testing alone.
- Settings saved automatically between sessions; no mandatory external addon dependencies.

## Companion addon

Works particularly well alongside [Target Brackets Forever](https://github.com/dirkrheeder/TargetBracketsForever):

- **Target Brackets Forever** identifies your current target.
- **Threat Arrow Forever** identifies the enemy with the highest readable threat warning.

Both addons are independent and can be used separately.

## Compatibility

| Client or nameplate renderer | Support |
| --- | --- |
| WoW Forever 1.60.1 (Interface 16001) | Supported |
| Standard Blizzard nameplates | Supported by the native anchoring path |
| BlizzThreatPlates-Forever 2.x (Coherent renderer) | Supported by the custom anchoring path |
| Other nameplate addons or WoW client flavours | Not specifically tested |

Live behaviour has been tested in group combat in WoW Forever. Nameplate compatibility is also covered by simulated tests. Custom nameplate layouts may require adjusting the vertical offset.

### Threat information and API restrictions

WoW Forever can expose precise threat percentages and raw threat values as secret values: addons can display certain restricted numbers but cannot compare them in Lua. Threat Arrow Forever uses the readable threat warning categories, combining `UnitThreatLeadSituation` and `UnitThreatSituation` when available.

Priority order:

1. Enemies you are not tanking (standard threat status 0 or 1).
2. Enemies where you are not leading on threat (lead warning 3).
3. Critically low/insecure threat (lead warning 2 or standard threat status 2).
4. Reduced threat lead (lead warning 1).

When warnings are tied, the current recommendation remains selected rather than flickering between enemies. The arrow hides when there are no readable warnings. It cannot rank exact threat percentages within the same warning category. Missing or secret threat values are not treated as readable threat information.

The addon is only a visual aid: it does not change targets, taunt or perform any combat actions.

## Installation

Install the addon through [CurseForge](https://www.curseforge.com/wow/addons/threat-arrow-forever) when the release is available, or extract a release ZIP into the WoW Forever `Interface/AddOns` directory.

For manual installation, the runtime files must be placed in the following folder:

```text
Interface/AddOns/
└── ThreatArrowForever/
    ├── Arrow.tga
    ├── ThreatArrowForever.lua
    └── ThreatArrowForever.toc
```

Enable the addon in the in-game AddOns list. Fully restart the game for a new installation, and use `/reload` after subsequent updates.

## Configuration

Type `/taf` to open the settings window. Changes apply immediately and are saved automatically.

| Setting | Description |
| --- | --- |
| Enable threat arrow | Enable or disable live threat warnings. |
| Show in raid | Allow live warnings in a raid group or raid instance; unchecked by default. |
| Arrow width / height | Adjust the indicator dimensions. |
| Vertical offset | Adjust the distance above the nameplate. |
| Opacity / arrow colour | Adjust the indicator's appearance. |
| Test on target / Demo cycle / Live mode | Switch between testing and actual monitoring. |
| Reset defaults | Restore all settings, including disabling raid warnings. |

### Slash commands

| Command | Purpose |
| --- | --- |
| `/taf` | Open or close the settings window. |
| `/taf show` / `/taf hide` | Enable / disable warnings. `on` and `off` are aliases. |
| `/taf raid on` / `/taf raid off` | Allow / suppress warnings in raids. |
| `/taf preview` | Toggle a test arrow above the current attackable target. |
| `/taf demo` | Cycle the arrow between visible enemies every two seconds. |
| `/taf live` | Return to real threat monitoring. |
| `/taf status` | Display mode, role, raid state, renderer and readable threat data. |
| `/taf width 30`, `/taf height 42`, `/taf offset 28` | Adjust arrow dimensions and vertical spacing, in UI units. |
| `/taf alpha 1` | Set opacity (0.1–1). |
| `/taf color 1 0.08 0.08` | Set a custom RGB colour (each component 0–1). |
| `/taf reset` | Restore default settings. |

Preview and demo modes are deliberately synthetic and bypass the role, raid and combat restrictions, but respect the enabled setting. They do not alter actual targets and are not saved across reloads. `/taf show` does not override the live Tank-only or raid settings.

## Troubleshooting

If no live arrow appears:

1. Confirm that the addon is enabled and `/taf live` is active.
2. Confirm your assigned group role is Tank, enemy nameplates are visible, and you are in combat.
3. If in a raid, enable **Show in raid** in settings.
4. Remember that secure threat on the entire pack is not a warning: no arrow is expected.
5. Try `/taf preview` or `/taf demo` to check the indicator placement independently of threat.
6. Run `/taf status` while the problem is occurring. If necessary, enable Lua errors with `/console scriptErrors 1` and run `/reload`.

When [reporting an issue](https://github.com/dirkrheeder/ThreatArrowForever/issues), include the addon version, client build, nameplate addon and version (if applicable), diagnostic output and relevant Lua errors/screenshots. Remove personal information before sharing.

## Development

The three addon runtime files live at the repository root. Documentation, artwork and tests are not required by the game.

Run the mocked WoW API smoke tests from the repository root:

```sh
lua tests/smoke.lua
```

`texlua tests/smoke.lua` is an alternative if LuaTeX is installed. Tests cover threat priorities, stable ties, role and raid restrictions, secret/missing values, show/hide commands, settings controls, saved-setting migration, preview/demo modes and native/Coherent nameplate anchoring. They do not replace in-game testing.

To package a committed revision for manual release:

```sh
git archive --format=zip --prefix=ThreatArrowForever/ \
  -o ../ThreatArrowForever-0.2.0.zip HEAD \
  ThreatArrowForever.toc ThreatArrowForever.lua Arrow.tga
```

Update the version in the TOC, changelog and archive filename for future releases. Submit changes through a pull request rather than pushing directly to `main`.

See [CHANGELOG.md](CHANGELOG.md) for release history.

## Licence

Released under the [MIT License](LICENSE).
