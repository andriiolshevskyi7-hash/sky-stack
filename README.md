# Valdmark: Pilot (sky-stack)

A pixel-art voxel propeller-plane game: the story campaign «Вальдмарк.
Пілот» over snowy mountains, built with **Godot 4.7.2 (GDScript, Mobile
renderer on Vulkan with automatic OpenGL fallback)** for **Android**
(landscape, fullscreen immersive). No ads, no analytics, no splash — just the
game. The campaign is the whole game (other modes may come after it).

## Campaign

* **Main menu**: ВАЛЬДМАРК / «Пілот» over Valdmark's snowy front airfield,
  the number 7 fighter idling on it. CAMPAIGN (CONTINUE once you have
  progress), HANGAR (Ліда's workshop; her upgrades come in a later stage),
  SETTINGS.
* **5 acts, 19 missions** (`campaign/campaign.json`, `campaign/missions/*.json`):
  Дід's briefing board, phases with objectives, bonus objectives, Дід's rating
  1–10 with his comment, retry from a phase. Story: `docs/campaign/`.
* **Maps**: Winter Front and Frozen Coast (offline-eroded mountains,
  `scripts/mountain_world.gd`).
* **Paint**: Valdmark white-blue winter camouflage, Korven sand and brown;
  the player's plane carries the number 7.
* A mission starts with the plane flying level, nose on the first objective,
  the camera right behind it; a short 3-2-1 above the mission title, the
  stick wakes up at "0".

## Controls

One way to fly: the stick is a direction on the screen (acrobatics only with the LOOP button).

| Touch | Keyboard / mouse (desktop testing) |
| --- | --- |
| **Joystick, bottom left** (Settings → *Joystick* left / right; a quarter of the screen height across, always drawn, **fixed**: the ring never moves, full deflection is a short move inside it, a finger past the ring keeps full deflection). Two steering modes (free flight → *Physics*): **like War Thunder** (default) — the stick's direction is where the cockpit's top turns to and pulls, like a clock hand: up = wings level, pull up (held = a full loop); up-right ≈ 45° bank; right ≈ 88° bank, a level turn; down-right ≈ 135°, half on the back, a descending turn; straight down = nose down, no roll; how far = how hard it pulls. **Classic** — side = bank in proportion (full ≈ 85°), the bank turns the plane, up / down = nose against the horizon. Let go: wings level in 2.5–3 s from any attitude. Settings → *Invert up / down* swaps up and down. Chase camera: behind and above, the horizon stays level, the view follows the nose, the plane at ~73% of the screen height and ~1/4 of its width, the gun reticle fixed in the centre | A/D or arrows turn, W/Up climb, S/Down descend |
| **Right side free area**: drag to look around; it returns when you let go | hold Q / E, middle mouse drag |
| **Right edge**: THROTTLE lever (stays where you leave it; the top zone is the afterburner) | T / G, Shift, mouse wheel |
| **Double tap** anywhere free: **flares** | R |
| FIRE (hold), MISSILE, LOOP (flown for you) | Space / J / mouse, M, L |
| Eye icon: chase ↔ cockpit; **II** pause; INTEL lists the controls | C or V, Esc / P, I |

Every flight and camera number (roll rate, inertia, curve, levelling, camera
distance and height, the plane's brightness) is in `config/flight_tuning.cfg`
with comments in Ukrainian.

**Free flight** (main menu, a temporary tuning mode): the winter mountains,
no mission; the *Physics* button opens live sliders for all of those numbers
(changes act at once), the steering mode switch, a pause switch and target
bots; a data box shows speed, height, bank, G and turn rate. *Save as my
preset* stores the numbers and copies them as `flight_tuning.cfg` text to the
clipboard; *Apply for the whole game* keeps them (user://flight_tuning.cfg,
read over the shipped file at every start); leaving without it restores them.

**Alpine Airfield** (debug builds). Hold the title and select *Alpine
Airfield* for a flight over the runway or *Free Camera* for the painted
valley panorama. *Swallow Hangar* opens a close-up with the controls
hidden (tap to restore them). Alpine flights start with a compact display.
Use Pause → Physics to open the full instruments and tuning panel.
The flight and panorama commands are `godot -- --free=alpine` and
`godot -- --freecam=62,84 --fchide`. This daylight study is active only in
free flight and free camera, fading out 2.7–4.6 km from the airfield.

**Summer Harbour study** (debug builds). Hold the title and select
*Summer Harbour* to fly over the port, or run `godot --path . -- --free=harbour`.
For a still view, use Free Camera → Points → Cold Harbour in daylight.
The painted sky, summer colours and higher resolution fade or switch back
to the winter settings as you leave the bay. Night and overcast keep the
winter look. The higher resolution respects the graphics quality cap.

## Download & install the APK (from GitHub Actions)

Every push to any branch builds a debug APK.

1. Open the repository on GitHub → **Actions** tab → workflow **Android APK**.
2. Click the latest successful run (green check).
3. Scroll to **Artifacts** and download **sky-stack-debug-apk** (a zip; you must
   be signed in to GitHub). Artifacts are kept for **3 days**.
4. Unzip it → `sky-stack-debug.apk`.
5. Install on the phone:
   * **Directly on the phone:** copy/download the APK to the phone, open it,
     and allow "Install unknown apps" for your browser/file manager when asked.
   * **With adb (USB debugging on):** `adb install -r sky-stack-debug.apk`

The debug build shows an FPS / draw-call overlay (toggle it in the pause menu).
Because every CI run uses a fresh debug keystore, uninstall the previous build
first if Android refuses to update it (`adb uninstall com.skystack.game`).

## Sound

Everything is synthesised in code (`scripts/sfx.gd`, `scripts/sound_scape.gd`):

* **Engine**: core rumble + turbine whine; the RPM spools up and down behind
  the throttle and sets pitch and level; the afterburner roar fades in with
  the flame
* **Wind** grows with speed squared, with buffeting under high G and in a
  stall; a two-tone **stall horn** sounds while stalling
* **Pilot**: breathing that quickens and deepens with G, a straining grunt
  above ~6.5 G (cockpit view)
* **Weapons**: cannon burst loop with a tail, missile launch whoosh, seeker
  growl while locking (rising as it locks) and a steady lock tone; incoming
  missile warning
* **Explosions and other planes** are attenuated and delayed by distance;
  far blasts switch to a muffled rumble; planes flashing past make a
  Doppler whoosh
* **Cockpit vs outside**: in the cockpit the outside sounds are low-passed
  and quieter, the whine, instruments and the pilot louder; outside, the
  burner and wind are louder. A hard limiter keeps the mix from clipping.

## Settings (pause menu → SETTINGS)

The player's page: language, graphics quality (low / medium / high), sound
volume, music volume, **invert up / down**, vibration, RESET TO DEFAULTS.
Detailed tuning lives on the DEBUG SETTINGS page (debug builds only). Values
persist in `user://save.cfg`; campaign progress in `user://profile.json`.

## Tech overview

| Feature | Where |
| --- | --- |
| Pixel view (HD voxel: ~720 px tall on high, 540 medium, 400 low; integer scale, nearest) + bloom | `scripts/pixel_view.gd`, `shaders/post.gdshader` |
| Sprite-stack node, GPU rotation, 64-step angle snapping | `scripts/sprite_stack.gd`, `scripts/stack_batch.gd`, `shaders/stack.gdshader` |
| Procedural slice sheets + PNG overrides | `scripts/sheet_gen.gd`, `scripts/stack_lib.gd`, [`assets/stacks/README.md`](assets/stacks/README.md) |
| Collapsed stacks for tall buildings | `shaders/building.gdshader`, `CityGen._box` |
| Islands heightmap shared by CPU and GPU, infinite terrain shader (ocean, surf, beaches, forest) | `scripts/stack_lib.gd`, `shaders/terrain.gdshader` |
| City on the islands (districts, parks, port, stadiums, forests) | `scripts/city_gen.gd` |
| Threaded chunk streaming, ~4 draw calls per chunk | `scripts/chunk_manager.gd` |
| Perspective camera blending chase / cockpit, shake, dither fade | `scripts/game_camera.gd` |
| Physical sky: single-scattering atmosphere (Rayleigh, Mie, ozone) on a small game planet — blue day, orange / pink / violet dawn and dusk, horizon dips and curves at altitude, far sea below it; moon, twinkling stars, Milky Way; CPU twin for the haze colours and sunlight tint | `shaders/sky.gdshader`, `scripts/atmo.gd`, `scripts/daynight.gd` |
| Volumetric clouds you can fly through: one full-screen ray-marched cumulus layer (flat bases, rounded tops, 3D billow erosion), lit by the physical sun (pink at dusk), silver lining, dark bases; writes the cloud front's depth so planes in front stay visible and planes inside are hidden; white-out inside; shadows on the ground from the same coverage field; god rays; a plane deep in a cloud breaks lock-on and loses missiles; bots hide in clouds. Classic sprite puffs on low quality | `shaders/cloud_vol.gdshader`, `scripts/clouds.gd`, `shaders/post.gdshader` |
| Speed and manoeuvre effects: vapour cone around the fuselage near top speed, vapour sheets over the wings in hard pulls (rolling 3D noise, sun-lit), soft wingtip vortices that brighten with G, engine contrails above ~2 km that spread and break up over 18 s, heat haze behind the nozzles (post distortion) | `scripts/vapor.gd`, `shaders/vapor.gdshader`, `scripts/trails.gd`, `scripts/contrails.gd`, `shaders/ribbon.gdshader` |
| Water: wave normals (two swells + three octaves of drifting ripples, calmer in the distance and the shallows), Fresnel reflection of the physical sky (a small sky table refreshed by DayNight) and of the clouds above, the sun's glittering path (dimmed in cloud and plane shadows), the moon's path at night; mirrored reflections of planes, ships and boats (depth-correct, rippling); surf rolling in and breaking into lacy foam on the beaches; Kelvin wakes behind ships and boats; spray mist and a wake line under planes skimming the sea | `shaders/common.gdshaderinc`, `shaders/terrain.gdshader`, `shaders/stack_mirror.gdshader`, `scripts/wakes.gd`, `shaders/wake.gdshader`, `scripts/daynight.gd` |
| Winter Front map (painted pixel-art look): heightmap mountains around a river valley (deep snow, dark conifers poking through, rock strata and snowy ledges close up, snowed-over fields, a dark river), painted cumulus from lit sphere puffs, ~300 px render with an ordered-dither tone pass; every plane is the voxel propeller fighter (7 cm voxels, smooth normals, voxel AO, splinter camo, insignia, see-through canopy with the pilot, outline, spinning propeller, ailerons / elevators / rudder moving with the plane's rotation), voxelised once on a worker thread and cached | `scripts/mountain_world.gd`, `scripts/voxel_plane.gd`, `scripts/voxel_model.gd`, `shaders/mountain_terrain.gdshader`, `shaders/cloud_puff.gdshader`, `shaders/voxel_*.gdshader` |
| Aerial perspective: exponential height haze coloured like the sky in that direction (horizon / far surface / towards the sun); thin air up high | `shaders/common.gdshaderinc` (`fogged`) |
| 3D cockpit: low-poly tub (angled consoles, sloped panel under an overhanging glareshield, canopy bows, HUD posts + combiner, keypad, stick between the knees, throttle lever, seat) in its own low-res viewport composited by the post shader; pixel-art textures drawn live into a canvas atlas (radar, colour attitude, moving map, engine page, panoramic page, lit keys, warning lights); sun + ambient + night instrument glow; head look and head motion with G / turbulence | `scripts/cockpit3d.gd`, `scripts/cockpit_art.gd`, `shaders/cockpit.gdshader` |
| HUD symbology clipped to the projected combiner, helmet target markers | `scripts/cockpit.gd` |

The pixel view: the world renders into a `SubViewport` whose height follows
the graphics quality (HD voxel on high: up to 720 px, medium 540, low 400 —
the classic look) and whose width follows the screen aspect, chosen so it
scales to the screen by a whole number (Pixel 9 Pro XL 2992×1344 → 1496×672
at 2× on high, 748×336 at 4× on low). The project stretch mode stays
*disabled*: only the world is pixelated, the HUD and menus are drawn at full
resolution on top; the cockpit HUD is drawn at a matching UI scale so it keeps
its size and gets sharper.

**HD voxel.** Every model is twice as fine as the classic art:
- planes are 128×128 px × 32 slices (the art parameters stay on the 64 grid
  and are scaled at build time, so panel lines, rivets and edges come out
  one voxel thin, with round missiles, tanks and bombs);
- props, vehicles, ships and trees are painted by `Painter` at 2 texels per art
  pixel (smooth polygons, ellipses and lines) plus a detail pass (bevels at
  material boundaries, edge rims, grain);
- facades and roofs (window frames, mullions, sills, bonded brick, sheet
  ribs) and ground tiles (asphalt grain and cracks, slab joints, grass,
  ripples, rails) are painted at 2–4× too.

The atlases are cached in `user://cache` (first start ~3 s, later ~0.3 s).

Sprite stacking: each slice is a flat textured quad at its height, rendered by
a perspective camera with a depth buffer — the camera shifts each slice "up the
screen" according to its height and scales stacks by distance, and the depth
test removes all manual sorting. Dynamic stacks draw each slice 2–4 times
between slice heights so no gaps appear when the camera is close. Dynamic stacks are GPU-instanced (`MultiMesh`, one draw call per sheet)
and rotated in the vertex shader; static stacks are baked per chunk.

Planes (`scripts/plane_art.gd`) are voxel models, 128×128 px × 32
slices (HD), built from parametric parts: shaped fuselage stations, bubble canopy
with frame bows and the pilot's helmet, wings with dihedral, panel lines,
rivets, flaps, roundels and nav lights, canards, fins with rudders and a
strobe, intakes with lips and dark ducts, nacelles, booms, nozzles with petals
and a glowing core, pylons with missiles / tanks / bombs / rocket pods, gun
ports, stencils, exhaust soot and weathering. The slices store *material
indices*; the stack shader colours them from a palette (row = skin × class),
so every skin costs one palette row instead of a texture. The atlas is
cached in `user://cache` after the first start.

## Running locally

Open the folder in Godot 4.7.2 and press Play, or:

```sh
godot --path .                                   # play
godot --headless res://tests/test_runner.tscn    # run the tests
```

## CI

`.github/workflows/android.yml` runs on every push: Godot 4.7.2 CI image
(`barichello/godot-ci:4.7.2`) → install export templates → headless tests →
generate a throw-away debug keystore → headless debug export → upload the APK
artifact (retention 3 days). No keystores or secrets are committed.

## Development steps

1. **Step 1** – SpriteStack node, pixel view, chase camera, jet, streamed city
   chunks, CI producing the APK.
2. **Step 2** – infinite city traffic (cars, buses, trains, boats, ships),
   enemies (drones, jets, bombers, rooftop AA guns) and waves, combat, building
   damage/destruction.
3. **Step 3** – day/night cycle (lit windows, street-light pools, neon,
   sweeping searchlights), layered clouds with matching drifting shadows and
   fly-through fog, speed lines, hit flash, chimney smoke, synthesized sound.

### Debug command-line flags (desktop)

`godot --path . -- --play --auto --cam=1 --time=0.0 --wave=4 --shot=out.png --frames=200`
starts a game on autopilot in chase view (0 overhead, 1 chase, 2 cockpit) at
midnight on wave 4 and saves a screenshot after 200 frames.
`--map=N` (0 tropical, 1 desert, 2 snow, 3 night, 4 ocean) switches map,
`--mode=N` (1 dogfight, 2 base strike, 3 duel) starts a team match, and
`--at=x,z[,y]` moves the jet, `--plane=i[,skin]` flies plane i without
touching the profile, `--gallery[=skin]` shows all 12 planes up close
(`--gallery=-1` one skin each, `--gview=x,y,z` camera offset).
