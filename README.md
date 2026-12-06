# Edge & Trim: Precision Yard Care

A first-person 3D precision yard-edging simulator built in **Godot 4 (GDScript)**—inspired by the tactile, mechanical feel of *One More Lawn*, focused on crisp driveway/sidewalk/flowerbed edging, millimeter-level HOA grading, and a tiered landscaping career expanding into **Hedges (Ladders)** and **Trees (Pole Saws & Manlifts)**.

## Milestone 1 (Playable Vertical Slice) Features
- **First-Person 3D Controller** with **Precision Sightline Focus (`RMB`)**, crouch (`Ctrl`), sprint (`Shift`), and camera recoil kickback.
- **Millimeter-Sampled `EdgeSpline` System:** Dynamic shader-driven trench carving, `MultiMesh` overhanging grass tufts, flying grass clippings, orange concrete sparks, turf scalping, and hidden rocks/roots.
- **3 Mechanical Edging Tools:**
  1. **Half-Moon Step Edger (`1`)** — starter manual plunge-cut tool, zero fuel, zero sparks, surgical curb lines.
  2. **2-Stroke String Trimmer (`2`)** — pull-cord start (`R`), choke (`C`), 2-stroke fuel, head tilt (`Scroll`), nylon line wear on concrete, and bump-feed (`F`).
  3. **4-Stroke Steel-Blade Edger (`3`, Shop Upgrade)** — pull-cord start, depth wheel (`Scroll`), sparks & blade dulling on concrete, and rock/root kickback.
- **412 Maple Crescent (Mrs. Henderson's Yard):** Driveway seams, curved front walkway, street sidewalk curb, mulched flowerbed, fragile pop-up sprinklers & ceramic gnome, and a parked **Service Truck** (refuel/respool/sharpen, HOA clipboard submission, and cab radio).
- **HOA Inspection Report & Career Shop:** Millimeter seam-offset grading (`S`–`D`), context-aware dry-humor HOA neighbor critiques, cash & reputation persistence, and shop upgrades.

## Quickstart
1. Open [project.godot](project.godot) in **Godot 4.3 or 4.4**.
2. Press **F5** to launch **412 Maple Crescent**.

## Controls
| Input | Action |
|---|---|
| `W A S D` | Walk (`Shift` Sprint, `Ctrl` Crouch) |
| `Mouse` | Look & Aim Edger Along Curb Seam |
| `LMB` | Throttle / Plunge Cut |
| `RMB` (Hold) | Precision Sightline Focus (steady pace + zoomed FOV + ground guide) |
| `1 / 2 / 3` | Equip Step Edger / String Trimmer / Steel-Blade Edger |
| `R` | Pull-Cord Engine Start |
| `C` | Toggle Engine Choke |
| `F` | Bump-Feed Nylon Line (String Trimmer) |
| `Scroll Wheel` | Adjust Blade Cut Depth / Trimmer Tilt Angle |
| `E` | Interact at Service Truck (Refuel, Radio, Submit HOA Inspection) |
| `Tab` | Open Truck Equipment Shop & Contracts |

## Automated Headless Tests
```bash
godot --headless --path . -s res://tests/run_tests.gd
```
