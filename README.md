# Pacman3D (Godot 4)

A lightweight, faithful Godot 4 port of the first-person 3D Pac-Man game originally built in Unity (preserved on the `unity` branch).

## Features
- **First-person 3D maze** generated directly from `textures/DefaultMap.png`, with normal walls, translucent ghost-house barriers, and a live top-down orthographic minimap.
- **Real see-through edge portals** using per-portal `SubViewport` cameras, screen-space UV projection (`shaders/portal.gdshader`), and portal-plane traveller slicing (`shaders/slice.gdshader`).
- **Classic 4-ghost AI** (Blinky, Pinky, Inky, Clyde) with individual targeting behaviors, chase/scatter/frightened/eaten state machine, and ghost-house recovery.
- **Unity-matched shaders & post-processing** (`shaders/post_fx.gdshader`): proximity digital/analog glitch, respawn vertical-jump glitch, ghost-eat shockwave + slow-motion, power-pellet white-balance shift, chromatic aberration, vignette, speed lines, camera shake, ACES tonemapping, and SSAO.
- **Lightweight footprint:** ~5 MB vs 340+ MB in the original Unity project (retains a single panoramic SpaceSkies skybox and core meshes/textures).

## Requirements
- Godot 4.7+ (Forward+ renderer)

## Controls
- **WASD / Arrow keys:** Move
- **Mouse:** Look around (sensitivity configurable in Options)
- **Escape:** Pause / Resume

## Notes
- The original Unity repository contained no audio assets (only an empty mixer), so this port likewise ships without sound effects or music.
- The original Unity project remains untouched on the `unity` branch.

## License
MIT License — see [LICENSE](./LICENSE).
