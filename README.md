# BREACH ZERO 3D

A 3D reimagining of **BREACH ZERO**, combining 6-DoF orbital starfighter combat with third-person over-the-shoulder warship boarding action. Built with **Godot 4.8** (GDScript, **Forward+**, **Jolt Physics**) and custom **Blender** models & shaders.

- **2D edition:** [BREACH-ZERO-2D](https://github.com/NusretOzates/BREACH-ZERO-2D) · [Play 2D online on itch.io](https://nusretozates.itch.io/breach-zero)

> **Note:** Built as a desktop 3D project using Godot's Forward+ renderer (Vulkan). Run it locally from Godot 4.8 rather than in a web browser.

---

## Highlights

- **Orbital Space Combat & 3D Boarding:** Dogfight across 5 orbital sectors against escalating waves, 4 mini-bosses, and 5 dreadnought bosses (**The Sentinel**, **Crimson Charger**, **Hive Carrier**, **Prism Core**, **Apex Overlord**) with Phase 2 attacks and `.ogv` intro cutscenes—then transition into third-person 3D interior decks for melee boarding combat.
- **6 Blender-Modeled Ship Tiers:** Evolve after every boarding victory from **Tier 1 Delta Interceptor** through **Twin-Cannon Striker**, **Vanguard Canard**, **Heavy Assault + Drone**, **Magnetic Railgun + EMP**, up to **Tier 6 Apex Sovereign**.
- **Third-Person Katana Boarding:** 5 bespoke 3D boss decks with a 3-hit energy katana combo, coyote time and jump buffering, dodge-roll i-frames, and backstab / post-dodge CRIT windows.
- **6 Boss Upgrade Cards & Pickups:** **Piercing Shots**, **Ricochet**, **Dash Nova**, **Rocket Core**, **Overclock**, and **Nano Repair**, plus Health, Rapid Fire, and Homing Rocket pickups and endless Loop 2+ scaling.
- **Forward+ Rendering & Quality Presets:** **Ultra**, **High**, and **Mobile** presets featuring AgX tonemapping, MSAA + TAA, SSAO, SSIL, SSR, indoor SDFGI, volumetric fog, and 24 custom `.gdshader` effects.
- **Blender Sources Included:** All `.blend` source models and procedural generation scripts are included under `blender_src/`.
- **Input & Localization:** Keyboard + Mouse, Gamepad, and **English / Turkish** localization.

---

## Controls

| Action | Space Flight | 3D Ship Boarding |
|---|---|---|
| **Move** | `WASD` / Arrow Keys / Left Stick | `WASD` / Arrow Keys / Left Stick |
| **Ascend / Descend** | `E` or `Space` / `Q` or `Ctrl` (`RB` / `LB`) | — |
| **Aim / Camera** | Mouse / Right Stick | Mouse / Right Stick |
| **Shoot / Attack** | `LMB` / `RT` / `X` | `LMB` / `J` / `X` (3-Hit Katana Combo) |
| **Dash / Dodge-Roll** | `Shift` / `LT` / `B` | `Shift` / `Ctrl` / `B` / `LB` |
| **Jump** | — | `Space` / `A` |
| **Pause / Fullscreen** | `Esc` / `F11` (`Alt+Enter`) | `Esc` / `F11` (`Alt+Enter`) |

---

## Running from Source

1. Install **Godot 4.8** (Standard GDScript build) on a machine with Vulkan support.
2. Clone this repository and open `project.godot` in Godot.
3. Allow Godot to complete initial 3D asset and texture import (first import takes a minute due to PBR textures and `.glb` meshes).
4. Press **F5** to launch `scenes/main_3d.tscn`.
   - If performance is heavy on integrated/older GPUs, switch the graphics preset from **Ultra** to **High** or **Mobile** in the menu.

### Automated Regression Suite

Run the headless 3D regression suite from the project root:

```powershell
$savedAppData = $env:APPDATA
$env:APPDATA = Join-Path ([System.IO.Path]::GetTempPath()) ("breach-zero-3d-test-" + [guid]::NewGuid())
try {
    godot --headless --path . --script res://tests/regressions_3d.gd
} finally {
    $env:APPDATA = $savedAppData
}
```

---

## Project Layout

- `scenes/` — Main 3D scene and player starfighter scene
- `scripts/` — Space combat, 3D bosses, third-person boarding combat, graphics presets, HUD/UI, localization, and audio routing
- `shaders/` — 24 custom `.gdshader` files (orbital atmosphere, nebula sky, volumetric fire/smoke, plasma/thermal lasers, hit flash, slash ribbons, etc.)
- `assets/` — Exported `.glb` models, PBR textures, `.ogv` boss intro videos, CC0 music and sound effects
- `blender_src/` — Original `.blend` project files and Python kitbash/modeling scripts
- `tests/` — Headless regression suite (`regressions_3d.gd`)

---

## Credits & License

- **Code, Shaders & Original 3D Models:** Licensed under the [MIT License](LICENSE).
- **Music & SFX:** CC0 tracks and sound effects from OpenGameArt, plus custom synthesized SFX.
- **PBR & Space Textures:** CC0 PBR materials from Poly Haven and public-domain NASA/Hubble orbital imagery.
