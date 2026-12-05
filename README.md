# UNFIRED

A Hades-style desktop roguelite built in **Godot 4.7.2**. You are one of the clay
children of a dying underworld god — descend the Kiln-Under, take the gods' boons,
and face the Kilnwarden. Every death returns you to the Potter's workshop a little
stronger.

> **v2.0-art.** Animated clay characters on a CC0 skeletal rig (idle/run/attack/dash/hit/death),
> a framed isometric chamber per biome (Kiln-Under, Ash Terraces, Rime Gardens, Heart of the Kiln,
> the Potter's Workshop) with painted floors, colonnades, braziers, set dressing, abyss and
> weather, striped attack telegraphs, and a gold-trimmed UI. Text is still the v1 writing.

## Play
Download the latest **Windows** build from
[Releases](../../releases) → `UNFIRED-windows.zip`, unzip, run `UNFIRED.exe`.

Windows SmartScreen will warn because the .exe is unsigned: click
**More info → Run anyway**. A **Linux x86_64** build is also provided.

## Controls
| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Attack (3-hit combo) | J / Left-click | X |
| Special (spin) | K | Y |
| Cast (clay shard) | L / Right-click | B |
| Dash (2 charges, i-frames) | Space / Shift | RB |
| Plea (super) | U | LB |
| Interact | E | A |
| Pause | Esc | Start |

Clay shards lodge in enemies — walk over them to reclaim.

## Features (v1)
- Fixed ~50° camera, low-poly terracotta/glaze shader with outlines, kiln lighting + embers.
- 3-hit combo, heavy special, lodging clay-shard cast, i-frame dash with buffering & dash-cancel.
- Hit feel: hitstop, white flash, knockback, damage numbers, screen shake, elite armour.
- 4 telegraphed enemy types + an elite, and the **Kilnwarden** boss (3 phases).
- A run of 9 rooms: combats, a shop, a heal fountain, an Ananke **Fate gate**, then the boss,
  with door previews (power-now vs meta-currency).
- 32 boons across 5 slots (4 gods), statuses (Rime/Scorch/Bloom/Umbra), rarities, Grog level-ups, duos.
- Meta: Shards → Potter's Wheel (A/B nodes), Embers, Fate's Ledger bounties, Oaths (Heat), Soft Clay easy mode.
- Reactive dialogue (Ananke, the gods, Hades, the Kilnwarden) and **8 endings**.
- Menus: title, pause, Options (3D render-scale slider, screen-shake, vsync, window mode, volumes), Controls.

## Build it yourself
Open this folder in Godot 4.7.2. Headless test:
`godot --headless --path . res://tests/test.tscn -- --test`

## Credits
- Characters: Quaternius (CC0): Universal Animation Library, Universal Base Characters, Modular Character Outfits – Fantasy.
- Fonts: Fira Sans and Alegreya SC (SIL Open Font License 1.1).
- Music: generated with Stable Audio Open Small, **powered by Stability AI** (Stability AI Community License); provisional.
- Sound effects, rooms, props, enemies and code: our own work.

Full list with every file, source and licence: `CREDITS.md`.
