# UNFIRED — Credits & Asset Provenance

**UNFIRED** is an original game. All code, design, writing and level art were made for this
project. No third-party game's names, characters, plot, text, art or music are used. Every file
under `art/` and `audio/` is listed below with its source and licence (CC0, CC-BY, OFL or own work).

## Art (what is in the build now)
- **Rig + animations: Quaternius "Universal Animation Library"**, **CC0 1.0** (public domain) —
  https://quaternius.itch.io/universal-animation-library · https://quaternius.com
  File: `art/chars/mannequin.glb`. All characters use this skeleton and its clips.
- **Bodies, hair and outfits: Quaternius "Universal Base Characters"** (Superhero Male/Female full
  bodies, hair, beards, eyebrows, eye/skin textures) and **"Modular Character Outfits – Fantasy"**
  (Peasant and Ranger pieces), **CC0 1.0** — https://quaternius.itch.io/universal-base-characters ·
  https://quaternius.itch.io/modular-character-outfits-fantasy
  Files: `art/chars/q/base/`, `art/chars/q/hair/`, `art/chars/q/outfits/` (licence text:
  `art/chars/q/LICENSE.txt`). Skinned onto the mannequin rig by `scripts/rig.gd` for the player and
  the speaking gods; textures resized to 1024 px, materials re-tinted, toon-shaded and ink-outlined
  in code.
- **Enemies, the Kilnwarden and the swell pot** are procedural clay constructs built in code on the
  same rig (`scripts/rig.gd`, `scripts/pot.gd`, `scripts/clay.gd`). Own work.
- **Rooms, hub, props, floors, abyss, weather and telegraph VFX** are built procedurally in code with
  our own shaders (`scripts/env.gd`, `scripts/fx.gd`, `scripts/clay.gd`). Own work, no textures.
- **Portraits**: 23 own renders, `art/portraits/*.png` (8 talk portraits: ananke, boreas, charon,
  demeter, hades, hephaestus, kilnwarden, nyx; 11 pose variants: *_offer, *_upgrade, charon_trade,
  hades_reach; 4 player_receive_*), rendered in-engine from the game's own rigs and the CC0 models
  above by `tools/portraits.tscn`. Own work (placeholder until the final art pass).
- **Icon** `icon.svg`: own work.
- Look: toon-shaded `StandardMaterial3D` with triplanar mottling, rim light and an inverted-hull
  ink outline. Style reference: the *ideas* in Hades' art direction (see `docs/research_art.md`);
  no Supergiant assets, names or text are used.

## Fonts (all SIL Open Font License 1.1, licence texts in `art/fonts/`)
- **Fira Sans** Medium, SemiBold, Bold — Carrois Apostrophe / Mozilla (`art/fonts/OFL-FiraSans.txt`).
  Loaded by `scripts/ui.gd` (body, dialogue, HUD) and `scripts/damage_number.gd`.
- **Alegreya SC** Bold — Huerta Tipográfica / Juan Pablo del Peral (`art/fonts/OFL-AlegreyaSC.txt`).
  Loaded by `scripts/ui.gd` for titles. (Alegreya SC Medium and Alegreya Sans Bold/Medium were never
  loaded and were removed from the repo in round 4.)
- All from https://github.com/google/fonts.

## Audio
- **Sound effects** (`audio/sfx/*.ogg`: hit, heavy, dash, hurt, death, cast, clear, plea, special,
  pickup, explode, shatter, tell, ehurt, whiff, bossphase, ui, step1, step2) = **own work**, synthesised by
  `tools/make_sfx.py` (NumPy → OGG). No samples, no third-party sounds.
  Round 5: `step1.ogg` / `step2.ogg` (footsteps) new, `heavy.ogg` re-made (70 Hz body + double crack);
  own work, same script.
  Round 6: `door.ogg` (clay-bell chime, 660 Hz + 2.76x partial) = **own work**, `tools/make_sfx.py`.
  Round 6: `choose.ogg` (low knock + rising 180→900 Hz tick) = **own work**, `tools/make_sfx.py`.
  Round 6: `boon.ogg` (3-note rising bell arpeggio from 523 Hz + bell tail) = **own work**, `tools/make_sfx.py`.
  Round 6: `buy.ogg` (two coin clinks, 2.2 kHz + 3.1 kHz) = **own work**, `tools/make_sfx.py`.
- **Music** (`audio/music/hub.ogg`, `run.ogg`, `boss.ogg`) = generated for this project on
  5 Dec 2026 with **Stable Audio Open Small** (Stability AI),
  https://huggingface.co/stabilityai/stable-audio-open-small — **Stability AI Community License**
  (free for commercial use under US$1M annual revenue). **Powered by Stability AI.**
  Provisional: awaiting review. Licence + notice: `audio/music/LICENSE-stable-audio-open.txt`;
  prompts, seeds and how the loops were made: `audio/music/MUSIC_README.md`.
- If the game is ever sold, the licence asks for a free registration at
  stability.ai/community-license first.

## Engine
- Godot Engine 4.7.2 (MIT). https://godotengine.org

## Lore / world
- Greek gods are public domain; all personalities, names of invented entities
  (Ananke the Potter, the Kilnwarden), dialogue and designs are our own.
