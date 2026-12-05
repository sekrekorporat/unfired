# UNFIRED — music (v1)

Three original looping instrumental cues for UNFIRED, produced **free** by reusing the PALE ATLAS
music pipeline. No sats spent, no paid tools. Generated 2026-12-05 by the music background job.

## Files (drop-in — the game's `Audio` autoload already loads these by cue name)
| in-game cue | file (loaded) | loop | feel |
|---|---|---|---|
| `hub`  | `hub.ogg`  | 58 s | calm, melancholic, warm clay/kiln — the Potter's Wheel between runs |
| `run`  | `run.ogg`  | 58 s | driving, percussive — a run room in the Kiln-Under |
| `boss` | `boss.ogg` | 58 s | intense — the Kilnwarden fight |

> The listening copies (`hub.mp3`, `combat.mp3`, `boss.mp3`) were removed from the repo on 5 Dec 2026
> (round 3, side builder a): nothing loaded them and they added 4.2 MB. The game loads cue **`run`** for run
> rooms (`run.gd` → `Audio.music("run")`), so the combat track ships as **`run.ogg`**.

## How it's wired (already done by the build, nothing to change)
`scripts/audio.gd` (autoload `Audio`) loads `res://audio/music/<cue>.ogg` and sets `loop = true` on
OggVorbis. The three cues are already called:
- `hub.gd` → `Audio.music("hub")`
- `run.gd` → `Audio.music("run")` (run rooms) and `Audio.music("boss")` (Kilnwarden)

So these files play with **zero code changes**. The old 16 s placeholder `run.ogg` has been replaced.
**One build step:** re-run the Godot import/export so the new `.ogg` bytes are re-imported (the export
step already does this; `run.ogg.import` / `hub.ogg.import` / `boss.ogg.import` stay as-is).

## Encoding
- OGG Vorbis `-q:a 4`, 44.1 kHz stereo, loudnorm **I=-16 LUFS** TP −1.5, limiter 0.84 (matches the
  PALE ATLAS convention). Levels within ~0.7 LU across cues.
- Each cue is a **seamless loop**: the best takes are crossfade-stitched, then a 1.0 s tail→head
  equal-power crossfade makes the file loop with no click.

## Source / generation (for reproducibility)
- Model: **Stable Audio Open Small** (ONNX, CPU, no GPU), run via
  `/work/pale-atlas/music/gen/sao_gen.py`. Weights `atauser001/stable-audio-open-small-onnx`.
  (ACE-Step 1.5 — the atlas's first-choice HF Space — was ZeroGPU-quota-blocked and no `HF_TOKEN`
  is set, so the Stable Audio fallback was used, as instructed.)
- 12 takes total (4 per cue, ~11 s each), trimmed to their active region, QA'd and scored by
  cue-fit heuristics; the top 3 per cue were stitched into each 58 s loop.
- Winners (cue ← take seeds):
  - **hub** ← seeds 212, 347, 348 — prompt: *"calm melancholic instrumental, warm solo felt piano
    and nylon acoustic guitar, soft cello, slow 6/8, intimate and tender, ambient reverb, a quiet clay
    workshop going cold, 84 BPM"* (+ a warmer 80 BPM variant)
  - **run (combat)** ← seeds 511, 533, 534 — prompt: *"driving percussive instrumental, dark
    cinematic action, taiko drums and low string ostinato, tense and energetic, underground dungeon
    combat, relentless, 140 BPM"* (+ a 150 BPM brass-stab variant)
  - **boss** ← seeds 711, 734, 733 — prompt: *"intense epic boss battle instrumental, pounding war
    drums, aggressive brass and choir stabs, fast tremolo strings, dramatic and fierce, fiery kiln,
    150 BPM"* (+ a 160 BPM taiko/timpani variant)
- Full generation record: `/work/.tmp/unfired_music/` (jobs.json, takes/, selection.json, build_loops.py).

## Licence / credits (in CREDITS.md since round 3)
- Audio generated with **Stable Audio Open Small** (Stability AI). Stability AI Community License
  (free under US$1M revenue). Credit line: **"Music generated with Stable Audio Open Small — Powered
  by Stability AI."** Licence + NOTICE, verbatim: `audio/music/LICENSE-stable-audio-open.txt`.
- If the game is ever sold, the licence asks for a free registration at stability.ai/community-license first.

## Regenerate / swap a cue
Re-run `/work/.tmp/unfired_music/` : edit `jobs.json`, run `sao_gen.py --jobs`, then
`build_loops.py` (pick-best + loop) and `encode.sh` (ogg into this dir). To swap one cue, change
its prompt/seeds and keep the others.

## Review rule (sean, 5 Dec 2026, msg 37444)
Every UNFIRED music track or change goes to **Parvez (@haenemn) for review** — tag him on the drop in
"Sekre – UNFIRED" (thread 37380) and treat cues as provisional until he OKs them.
v1 (hub/run/boss) sent to him for review 5 Dec 12:44.
