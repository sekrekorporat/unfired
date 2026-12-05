# UNFIRED — Credits & Asset Provenance

**UNFIRED** is an original game. All code, design, art and audio in this repository
were written/generated for this project. No third-party game's names, characters,
plot, text, art or music are used.

## Art
- All 3D meshes are built procedurally in code from primitives (`scripts/clay.gd`):
  the clay children, the Kilnwarden, rooms and props. No external model packs.
- Terracotta/glaze look: custom `StandardMaterial3D` with a rim sheen + an
  inverted-hull outline pass. Warm kiln lighting + drifting embers.

## Audio
- All sound effects and the ambient music loops are **procedurally synthesised**
  by our own script `tools/make_sfx.py` (NumPy → OGG). No external samples, no
  AI-generated/paid music. (A richer music/VO pass is planned for v2.)

## Engine
- Godot Engine 4.7.2 (MIT). https://godotengine.org

## Lore / world
- Greek gods are public domain; all personalities, names of invented entities
  (Ananke the Potter, the Kilnwarden), dialogue and designs are our own.
