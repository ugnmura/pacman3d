# Pacman3D (Godot 4)

A lightweight, polished Godot 4 port of the first-person 3D Pac-Man game originally built in Unity (preserved on the `unity` branch).

## Features
- **First-person 3D architectural maze** generated directly from `textures/DefaultMap.png` with 3D beveled wall crowns, infinite-resolution procedural matte stone/concrete walls (`shaders/maze_wall.gdshader`), faceted polyhedral collectibles, frosted amber ghost-house gate, and a procedural starry space sky (`shaders/cosmos_sky.gdshader`).
- **Seamless 3D warp tunnels:** Periodic 3D geometry extension past the open wrap edges with invisible teleportation and mirrored ghost proxies across the seam — zero portal-camera overhead or resolution artifacts.
- **Classic 4-ghost AI** (Blinky, Pinky, Inky, Clyde) with chase/scatter/frightened/eaten states, ghost-house recovery, and per-stage difficulty progression (faster ghosts and shorter Power Mode on higher stages).
- **2D vector radar & directional threat arcs:** Crisp `Control._draw()` radar (`[M]` to expand), live pellet progress, Power Mode countdown, and color-coded peripheral ghost proximity arcs around the reticle.
- **Full post-processing stack** (`shaders/post_fx.gdshader`): proximity digital/analog glitch, respawn vertical-jump glitch, ghost-eat shockwave + slow-motion, Power Mode white-balance shift, chromatic aberration, vignette, speed lines, camera shake, ACES tonemapping, and SSAO.
- **Procedural retro-arcade audio** (`scripts/sound_manager.gd`): zero-asset synthesized sound effects (waka-waka, power-up chord, escalating ghost-eat combos, warp whoosh, death, stage clear, and UI cues) with Master Volume control.
- **Ultra-lightweight footprint:** ~1.6 MB total vs 340+ MB in the original Unity project.

## Requirements
- Godot 4.7+ (Forward+ renderer)

## Controls
- **WASD / Arrow keys:** Move
- **Mouse:** Look around (sensitivity & FOV configurable in Options or Pause menu)
- **M:** Toggle Radar Minimap size
- **Escape:** Pause / Resume
- **R / Enter:** Quick Retry / Next Stage

## Notes
- The original Unity project remains untouched on the `unity` branch.

## License
MIT License — see [LICENSE](./LICENSE).
