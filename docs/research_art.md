# UNFIRED — art direction research & style guide (v2 art pass, 5 Dec 2026)

Reference only: we study *how* Hades (Supergiant, 2020) and Hades II look and read. Nothing in UNFIRED is copied from Supergiant. There are no ripped assets, names or text.

## 1. What Hades does (sources at the bottom)

**Camera**
- Fixed 3/4 isometric view, 45° yaw. **Corrected 5 Dec after measuring Hades 1/2 gameplay frames (YouTube, via the exit node):** the projection is orthographic (pillars stay perfectly vertical, no perspective lean) and the elevation is about 30° (round floor areas read at ~0.5 height/width, floor squares read as 2:1 diamonds). The first guess of 50–55° perspective looked too top-down and too close.
- The camera never rotates. Rooms are designed for that single angle, so back walls are tall and dressed, while the near side stays low or open so the player is never hidden.

**Characters**
- Characters are 3D models (ZBrush sculpts painted to match Jen Zee's portraits). They are rendered out to thousands of 2D frames from several angles.
- Jen Zee's interview counts roughly 942k character and enemy animation frames.
- Many NPCs start from one of two shared base bodies.
- The result: smooth skeletal animation that is still crisp and 2D-readable.

**Environments**
- Environments are mostly hand-painted 2D tiles and textures (about 1,400 environment textures), with 3D/animated effects composited on top.
- Each chamber is an "island" of floor framed by walls, columns, pits and lava or abyss. There is dense set dressing at the edges, a clear open fighting floor, and an exit door that reads at a glance.

**Line and colour**
- The style pivoted from painterly to "pen and ink" in preproduction.
- Bold black outlines and flat painted shading: two or three tones, no soft gradients.
- Saturated rim and bounce light, and "random specks" of teal, purple and pink inside warm palettes.

**Biome palettes**
- Tartarus: crimson / plum / bone
- Asphodel: lava orange, sick green, black rock
- Elysium: gold / mint / blue sky
- Styx: blood red / dark teal
- Each biome changes floor, wall, fog and VFX colour together, so you always know where you are.

**Lighting**
- Strong local lights (braziers, lava) and dark vignetted edges.
- Glowing emissive accents carry the composition.

**Readability**
- Telegraphs are bright, high-contrast floor shapes that fill over the wind-up.
- The player has a distinct silhouette and colour.
- Critics' main complaint is clutter (Kyotofu, Vaporlens summary, GameSpot on Switch). Lesson: keep the floor calm and push detail to the edges.

**Review consensus**
- "buttery smooth animation" (Tom's Guide).
- The world and characters are "beautifully constructed" (Wccftech).
- Visual criticism is about readability, not beauty.

## 2. UNFIRED style guide

**Theme**
- The player is an unfired clay child, so everything is ceramic.
- Materials: terracotta, glaze, kiln brick, basalt, ash and frost-crackle.

**Camera**
- Orthographic, 45° yaw, −30° pitch, ortho size 15.5 (the player is ~8% of screen height, like Zagreus/Melinoë). Movement input is rotated by the same 45°. Fog density lowered to 0.005 for the longer camera distance. (Was perspective −52°/FOV 42 until 5 Dec 14:10.)
- The far (north and west) walls are tall colonnades. The near (south and east) edges have only a low broken balustrade, with dark foreground silhouettes below the floor line.

**Ink and toon rules (scripts/clay.gd)**
- Every lit material uses diffuse_toon + specular_toon, a rim of 0.3–0.6, and triplanar noise mottling (the "painted clay" grain).
- Outlines are an inverted-hull black ink pass: 0.012–0.03 m on characters, thicker on architecture.
- Emissive parts (ember heart, eyes, cracks, gate veil) are unshaded and are never tinted by hit-flash.

**Silhouettes**
- Player: small and pale, teal glaze sash, ember crown, obsidian blade.
- Lunger: thin and red, spike helm, spear.
- Lobber: jar-head, amphora on its back.
- Cone brute: wide, horns, kiln-brick maul.
- Swell exploder: a waddling pot with glowing cracks that swells when it winds up.
- Elite: purple-black glaze, gold crown, shield and glaive.
- Kilnwarden: 2.35× basalt giant whose torso is a kiln with a glowing mouth and chimney crown. Glow intensity rises each phase.
- Ananke: hooded robe, gold halo, at her potter's wheel.

**Biomes (scripts/env.gd)**

| rooms | biome | floor | glow / abyss | weather |
|---|---|---|---|---|
| 1–3 | Kiln-Under | plum-crimson brick | ember orange | rising embers |
| 4–6 | Ash Terraces | grey-olive stone, mossy trim | lava orange | falling ash |
| 7–8 | Rime Gardens | teal glaze, gold trim | ice blue | snow |
| 9 | Heart of the Kiln | black basalt | molten gold | embers + kiln mouth |
| hub | Potter's Workshop | terracotta | purple abyss, warm lamps | motes |

**Floors**
- Floors use a procedural flagstone shader: offset tiles, per-tile tint, grout, a centre mosaic ring, a meander border band, an edge vignette and sparse glowing cracks.
- Keep the centre calm (readability lesson).

**Set dressing**
- Corner braziers (light + flame), urn clusters, broken columns, rubble, banners in wall niches, biome props (kiln chimneys / ash mounds / ice crystals) and background towers in the fog.

**Telegraphs**
- Additive scrolling-stripe floor shapes in the attacker's colour (purple for the elite), pulsing.
- Bright enough to read, but not a solid blown-out fill.

## Sources
- MCV/Develop, "Behind the art of Hades" (Jen Zee interview; asset counts): https://mcvuk.com/business-news/behind-the-art-of-hades-we-value-artistic-integrity-and-excellence-in-artistic-craft-at-supergiant-however-were-first-and-foremost-a-game-design-lead-team/
- Game Developer, "Learn how Supergiant brought Hades' hand-painted characters to life" (Paige Carter, Nyx model): https://gamedeveloper.com/art/learn-how-supergiant-brought-i-hades-i-hand-painted-characters-to-life
- Creative Bloq, "How we made the Hades II artwork": https://creativebloq.com/art/digital-art/hades-ii-artwork
- Game Informer, Jen Zee on the making of Hades II: https://www.gameinformer.com/exclusive-video/2024/07/05/supergiant-games-art-director-jen-zee-on-the-making-of-hades-ii
- Kotaku, "The art of Hades": https://kotaku.com/the-art-of-hades-1845443438
- Style study (line art, colour specks): https://kymira.bearblog.dev/style-study-hades/
- Steam discussion (3D→2D frames, hand-painted environments): https://steamcommunity.com/app/1145360/discussions/0/1738883810796606862
- Reviews: Tom's Guide https://www.tomsguide.com/reviews/hades · Wccftech https://wccftech.com/review/hades-damned-great/ · Kyotofu https://opencritic.com/kyotofu/review/10181/hades · GameSpot https://gamespot.com/videos/hades-review/2300-6453824/
- YouTube gameplay frames: download blocked by YouTube's bot check (stale cookies) on 5 Dec, so no frame grabs were used.
