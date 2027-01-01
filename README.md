# Pacman3D (Godot 4)

A lightweight, polished Godot 4 port of the first-person 3D Pac-Man game originally built in Unity (preserved on the `unity` branch).

## Features
- **First-person 3D architectural maze** generated directly from `textures/DefaultMap.png` with 3D beveled wall crowns, infinite-resolution procedural matte stone/concrete walls (`shaders/maze_wall.gdshader`), faceted polyhedral collectibles, frosted amber ghost-house gate, and a procedural starry space sky (`shaders/cosmos_sky.gdshader`).
- **Seamless 3D warp tunnels:** Periodic 3D geometry extension past the open wrap edges with invisible teleportation and mirrored ghost proxies across the seam — zero portal-camera overhead or resolution artifacts.
- **Classic 4-ghost AI** (Blinky, Pinky, Inky, Clyde) with chase/scatter/frightened/eaten states, ghost-house recovery, and per-stage difficulty progression (faster ghosts and shorter Power Mode on higher stages).
- **Fast-paced arcade gameplay:** Tactile first-person movement with **Arcade Dash** (`Space`/`Shift`), **Quick-180° Turn** (`Q`/Right-Click), **Pellet Streak Multipliers** (`×1`–`×4`), mid-stage **Bonus Arcade Gems**, and `+1.2s` Power Mode time bonuses for eating ghosts.
- **2D vector radar & directional threat arcs:** Crisp `Control._draw()` radar (`[M]` to expand) with live pellets, ghosts, and bonus gems, plus color-coded peripheral ghost proximity arcs around the reticle and proximity heartbeat cues.
- **Full post-processing stack** (`shaders/post_fx.gdshader`): proximity digital/analog glitch, respawn vertical-jump glitch, ghost-eat shockwave + slow-motion, Power Mode white-balance shift, chromatic aberration, vignette, speed lines, camera shake, ACES tonemapping, and SSAO.
- **Procedural retro-arcade audio** (`scripts/sound_manager.gd`): zero-asset synthesized sound effects (pitch-climbing waka-waka, power-up chord, escalating ghost-eat combos, dash/180° whooshes, bonus chimes, proximity heartbeat, warp, death, stage clear, and UI cues) with Master Volume control.
- **Ultra-lightweight & fast loading:** ~1.1 MB total (binary `.res` meshes, single-draw-call `MultiMesh` pellets, cached maze geometry, background scene preloading).

## Requirements
- Godot 4.7+ (Forward+ renderer)

## Controls
- **WASD / Arrow keys:** Move
- **Mouse:** Look around (sensitivity & FOV configurable in Options or Pause menu)
- **Space / Shift:** Arcade Dash (cooldown gauge on HUD)
- **Q / Right-Click:** Quick 180° Turn
- **M:** Toggle Radar Minimap size
- **Escape:** Pause / Resume
- **R / Enter:** Quick Retry / Next Stage

## Notes
- The original Unity project remains untouched on the `unity` branch.

## License
MIT License — see [LICENSE](./LICENSE).
