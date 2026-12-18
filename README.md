# ATV4 Reborn

**A Godot 4 remake of *ATV Offroad Fury 4* (PS2, 2006), built from the original game's own data and reverse-engineered code.**

🇧🇷 [Leia em português](LEIA-ME.md)

The goal is to be **100% faithful to the PS2 game**. Physics, cameras, parts,
liveries and animations come from the game's own files, and behavior is
ported from the disassembled executable (PAL, `SCES_546.88`) using Ghidra.
Every number has a source: an XML file, a function in the exe, a PCSX2 save
state or a frame of gameplay video. Anything that is our own invention is
marked as such in the code and docs, and can be switched off: `MODO_FIEL=1`
runs only what the game does.

> **Status:** playable. Free practice and races on two tracks: RX01
> (Rallycross) with the full race flow, and CL01 (Supercross) with the
> starting gate. 48 vehicles: the game's 12 buggies, 12 trucks, 10 ATVs and
> 10 bikes, plus 3 rescued from content the game ships but never uses (the
> Lazarus truck and two early bike models) and a maxed-out Sphinx used to
> compare with a speedrun. Next up: finishing ATVs and bikes on a Holeshot
> track, then the game's menus.

## Highlights

**Ported from the game**

- Vehicle physics: tires and drifting, engine, clutch, gearbox, wheel spin,
  suspension, anti-pitch, air control, drag and per-surface friction. Runs
  at 50 Hz like the PAL version (60 Hz to compare with NTSC videos)
- ATVs and bikes: rider weight, wheelies and endos, Bicycling, PreLoad, the
  bike's balance, the rider's animation graph (checked against RAM), the 24
  air tricks of each class with the game's input reader and scoring, and
  crashes with the game's ragdoll and get-up animation
- Cameras: the race camera (orbit, speed-based distance and zoom, height
  damping, shake), hood, bumper and the ATV/bike handlebar camera
- Races: intro flyover, countdown, AI rivals (racing line, overtaking,
  catch-up and tricks on ATVs), Holeshot, the CL01 starting gate, laps
  through checkpoints and the game's respawn rules
- The game's HUD, Score, results screen, pause menu and Race Again screen,
  laid out from the game's own files and checked against RAM
- Track objects that break (fences, hay bales), crowd, sky and fog
- Factory and bought parts, tires, rims, bumpers, light bars and Tune & Setup
  per vehicle (`vehicles.xml` + `upgrades.xml`)
- Visual suspension, collision hulls, tire/suspension/landing/crash sounds
  (989snd), dust, stones, debris and dirt buildup
- Liveries and rider outfits from the game's layer system (colors, logos,
  number), including unused ones rescued from the files (the Fury team)

**Our own improvements** (marked in the code, listed in `melhorias.gd`)

- Cockpit camera with G-force head movement, speed FOV and blur and free
  look; on the handlebar camera, a slight look-down on wheelies, the rider's
  gloves and a small LCD dash
- Engine sounds recorded per vehicle in Engine Simulator, modeled on the real
  engine each vehicle copies
- Working dashboards, steering wheels that turn with the driver's hands, bike
  throttle, levers and pedals that move, brake/reverse/head lights, exhaust
  smoke, engine vibration, spinning fans and pulleys, wheel motion blur
- A workshop (paint, logos, rider, upgrades, tuning) and a vehicle menu until
  the game's garage and menus are ported

**Checked against the real game**

PCSX2 save states (mass, center of mass, gear ratios, rpm, suspension,
per-wheel forces, camera, HUD, AI, rider pose, menus) and frame-by-frame
reads of gameplay videos. `tests/` has about 100 headless tests that compare
the remake with those references.

## Requirements

- **Your own copy of ATV Offroad Fury 4 (PS2).** Nothing from the game is
  downloaded with the project: the tools in `tools/` extract the models,
  textures and sounds from your copy.
- [Godot 4.7](https://godotengine.org/) (Forward+)
- Python 3 with Pillow and zstandard (`pip install pillow zstandard`)
- The C++ physics library comes prebuilt in `bin/` (Windows and Linux).
  Without it the game falls back to the same physics in GDScript. Building
  it is described in `docs/comandos.md`.

## Getting started

1. Unpack the game's archive (`archive.imp`) into a folder named `unpacked`
   (`other/`, `raw/`, `gob/`, `xml/` and `manifest.json`), with the track
   streams in `stream/`. The unpacker isn't in this repository yet: the
   launcher on the roadmap will do this step from the ISO.
2. Build every asset in one go (textures, vehicles, sounds, effects, rider,
   HUD, menus, tracks; the import runs at the end if `GODOT` points to the
   console build of Godot):
   ```
   python tools/montar_assets.py <folder with unpacked and stream>
   ```
   `--so carros pista` builds only those steps; every step and option is
   in `docs/comandos.md` and the asset layout in `docs/assets.md`. The
   engine sounds are recordings of ours (`<folder>/loops`); without them
   the vehicles run silent, and `tools/gravar_loops.py` records them with
   Engine Simulator.
3. Open `project.godot` in Godot and press **F5**: the game's menus open
   (Single Player > Single Events picks track, class and laps; Training is
   free ride). Opening `main.tscn` directly (F6) goes straight to free ride,
   where **Enter** starts a race.

Without the extracted assets the vehicle shows up as a box and a basic HUD
is used.

## Controls

| Keyboard | Action |
|---|---|
| W / S or arrows | throttle / brake (hold S when stopped to reverse) |
| A / D or arrows | steer |
| Space | clutch (tap while turning and accelerating for a Clutch Turn) |
| Shift / Ctrl | lean back / forward (ATV and bike: wheelie and endo) |
| Alt | Bicycling (ATV) |
| J / K / L (with WASD) or Z / X / C (with arrows) | tricks, with a direction (ATV and bike) |
| E / Q · M | gear up / down · automatic or manual |
| V | camera (near, far, hood or handlebar, bumper, cockpit) · G cockpit effects |
| Right mouse button | orbit the camera / free look |
| Enter | start a race (skips the intro) · Continue on the results |
| Backspace | leave the race (free practice) |
| Esc | pause during a race · quit outside a race |
| R | respawn (in a race only below 40 mph, like the game) · T back to the start |
| Tab | vehicle menu |
| O | workshop (paint, logos, rider, upgrades, tuning) |
| H | headlights · B steering wheel style · N mute |
| F1 / F2 / F3 / F4 | HUD modes / FPS and timings / C++ physics on and off / switch track |

Gamepad: right trigger throttle, left trigger brake, left stick steers and
leans, A clutch (and skips the intro), LB Bicycling, Y and B with a direction
for tricks, Start pause, Select camera, right stick orbits the camera.

## Tests

```
python tests/rodar_tudo.py          # every headless test (ok / FAIL / NO ASSETS), in parallel
python tests/rodar_testes.py        # physics: acceleration of 3 cars x the real game
```
Set `GODOT` to the console build of Godot first. `MODO_FIEL=1` runs the game
with every improvement of ours off; `MELHORIAS_OFF=a,b` turns off only those.

## Project layout

```
main.gd / main.tscn   the scene: track, vehicle, cameras, HUD, menus
melhorias.gd          every improvement of ours in one list (MODO_FIEL=1 turns them all off)
carro/                the vehicle: physics ported from the exe (camadas/), data and parts (dados/),
                      tricks, crashes and ragdoll (fisica/), rider (piloto/), visuals (visual/)
camera/               race camera from the exe, and our cockpit, orbit and free-look cameras
pista/                terrain, track objects, race logic, AI rivals, respawn, starting gate, Score
menu/                 game HUD, results and pause screens, workshop, vehicle menu
efeitos/, som/        dust, stones, debris, smoke; game sounds, engine sounds (Engine Simulator)
fisica_cpp/, bin/     the same physics in C++ (GDExtension) and the prebuilt libraries
data/                 game files used at runtime (physics, cameras, parts, tracks, HUD, tricks)
tools/                Python extractors (models, textures, liveries, sounds, tracks, HUD, save states)
tests/                headless tests; ref/ data from the real game, print/ screenshots,
                      medir/ measurements, gravar/ video and sound capture
re/                   reverse engineering: Ghidra scripts, exe and RAM readers
docs/                 decision history, exe map, all commands, asset formats, engine sounds
```

The technical notes are in Portuguese: `docs/historico.md` (why each
decision was made, with numbers and sources), `docs/engenharia_reversa.md`
(memory offsets, function addresses, file formats), `docs/comandos.md`
(every command and diagnostic variable) and `CLAUDE.md` (the short rules).

## Roadmap

1. ATVs and bikes on a Holeshot track, until every vehicle is complete
2. The game's menus, with video, audio and control options, profile and saves
3. Every track
4. Every game mode, then the career
5. Graphics options (a "faithful" and an "enhanced" mode), then polish
6. A launcher that extracts everything from the ISO once
7. Online races. Two players on one screen are planned from the start

## License

The code is under the MIT license (see `LICENSE`). ATV Offroad Fury 4 and
its contents belong to their owners; this is a fan project and is not
affiliated with them.
