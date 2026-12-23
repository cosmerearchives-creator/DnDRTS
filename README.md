# DnDRTS

A mobile RTS in the style of Red Alert 2 where you train individual people in D&D classes instead of building finished units. Made with Godot 4.8.

Run it: open the folder in Godot and press F5, or run `godot --path .`

## How to play

1. Build a Mana Well, then a Gold Refinery (comes with a wagon that mines gold for you).
2. Build a Barracks (fighters), then a Pact Shrine (warlocks).
3. Recruit commoners, select them and click a school to train them.
4. Upgrade schools to raise the level cap: 3, then 6, then 10. Units can go back for more training.
5. Destroy the warchief's camp in the dead lands and the goblin outpost in the snow. Raids start after about 3.5 minutes.

The map is 128 by 128 cells of forest, dead lands and snow. Lakes, gold and camps stay put; trees and rocks change every game.

## Touch controls

| Touch | Action |
| --- | --- |
| Tap | Select, move, attack, train |
| Double tap a unit | Select all of that type on screen |
| One finger drag | Draw a selection box (or move the building being placed) |
| Two finger drag | Move the map |
| Pinch | Zoom |
| Hold a build or recruit button | Cancel and refund |
| Attack move, then tap | Advance and fight anything on the way |
| Android back | Cancel, deselect, then pause |

## Mouse and keyboard (for testing on a PC)

Left click or drag to select and give orders, right click to deselect or cancel, wheel to zoom,
arrows or middle drag to scroll, A attack-move, S stop, T select type, H home, P pause, Ctrl+1-9 groups.

## Code

- `scripts/data.gd`: all costs, stats and balance numbers
- `scripts/sim.gd`: game rules, no drawing
- `scripts/view.gd`, `ground.gd`, `hud.gd`, `minimap.gd`: drawing and sidebar
- `art/`: every picture, rendered from 3D models. `tools/models.py` builds the models, `tools/render.py` lights and renders them, `tools/pack.py` makes the atlas and `scripts/art.gd`. Redo everything with `bash tools/render_all.sh` then `blender -b -P tools/pack.py` (needs Blender 5.3)
- `scripts/glow.gd`: torchlight and magic light
- `scripts/main.gd`: input and camera
- `tests/run.gd`: rule tests (`godot --headless --path . -s tests/run.gd`)
- `tests/shots.gd`: plays the game with simulated touches on a phone-shaped window and saves screenshots
- `tests/bench.gd`: times a 120 unit battle

Android build: `godot --headless --path . --export-debug Android build/DnDRTS.apk`
(needs the Godot 4.8 Android export templates and Android SDK build-tools 36.1.0)
