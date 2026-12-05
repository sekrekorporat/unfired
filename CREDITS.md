# UNFIRED — Credits & Asset Provenance

**UNFIRED** is an original game. All code, design, art and audio in this repository
were written/generated for this project. No third-party game's names, characters,
plot, text, art or music are used.

## Art (v2 art pass)
- **Character body + animations: Quaternius "Universal Animation Library"** (mannequin rig and
  its idle/run/attack/roll/hit/death/spell clips), **CC0 1.0** (public domain) —
  https://quaternius.com · https://quaternius.itch.io/universal-animation-library
  File: `art/chars/mannequin.glb`. Every character (the clay child, lunger, lobber, cone brute,
  elite, Ananke, the Kilnwarden) is this one body, re-proportioned and dressed in our own
  procedural clay armour, pots, weapons, crowns and glazes (`scripts/rig.gd`).
- The swell exploder (`scripts/pot.gd`), all rooms, the hub, props, floors, abyss, weather and
  telegraph VFX (`scripts/env.gd`, `scripts/fx.gd`, `scripts/clay.gd`) are built procedurally in
  code with our own shaders. No external model packs or textures.
- Look: toon-shaded `StandardMaterial3D` with triplanar mottling, rim light and an inverted-hull
  ink outline. Style reference: the *ideas* in Hades' art direction (see `docs/research_art.md`);
  no Supergiant assets, names or text are used.
- **Fonts:** Marcellus (Brian J. Bonislawsky) and Cinzel (Natanael Gama), both **SIL Open Font
  License 1.1** — `art/fonts/` (licence texts included).

## Audio
- All sound effects and the ambient music loops are **procedurally synthesised**
  by our own script `tools/make_sfx.py` (NumPy → OGG). No external samples, no
  AI-generated/paid music. (A richer music/VO pass is planned for v2.)

## Engine
- Godot Engine 4.7.2 (MIT). https://godotengine.org

## Lore / world
- Greek gods are public domain; all personalities, names of invented entities
  (Ananke the Potter, the Kilnwarden), dialogue and designs are our own.

## Fonts (v2.1)
- Alegreya SC (Bold, Medium) and Alegreya Sans (Bold, Medium) by Huerta Tipográfica / Juan Pablo del Peral — SIL Open Font License 1.1 (art/fonts/OFL-AlegreyaSC.txt, OFL-AlegreyaSans.txt). From github.com/google/fonts.

## Fonts (v2.2)
- Fira Sans (Medium, SemiBold, Bold) by Carrois Apostrophe / Mozilla — SIL Open Font License 1.1 (art/fonts/OFL-FiraSans.txt). Used for all body/dialogue/HUD text for readability; Alegreya SC stays for titles.

## Character models (v2.2)
- **Quaternius "Universal Base Characters"** (Superhero_Male/Female_FullBody, hair, beards, brows) and
  **"Modular Character Outfits – Fantasy"** (Peasant and Ranger pieces), **CC0 1.0** (public domain) —
  https://quaternius.itch.io. Files: `art/chars/q/`. They share the Universal Animation Library
  skeleton, so `scripts/rig.gd` skins them onto the mannequin rig: the player (in clay) and the
  speaking gods use them; enemies and the Kilnwarden stay procedural clay constructs.
  Textures were resized to 1024 px; materials are re-tinted, toon-shaded and ink-outlined in code.

## Portraits (v2.1, v2.2)
- art/portraits/*.png are rendered in-engine from the game's own rigs (tools/portraits.tscn), using the CC0 models above from v2.2. Placeholder, no third-party game art.
