# Valdmark: Pilot (sky-stack)

A propeller-plane game painted in an anime landscape style (see
[`docs/style/STYLE_BIBLE.md`](docs/style/STYLE_BIBLE.md)): the story
campaign «Вальдмарк. Пілот» over green valleys and snow-capped ridges, built with **Godot 4.7.2 (GDScript, Mobile
renderer on Vulkan with automatic OpenGL fallback)** for **Android**
(landscape, fullscreen immersive). No ads, no analytics, no splash — just the
game. The campaign is the whole game (other modes may come after it).

## Campaign

* **Main menu**: ВАЛЬДМАРК / «Пілот» over Valdmark's airfield in the
  valley, the red touring plane idling on it. CAMPAIGN (CONTINUE once you have
  progress), HANGAR (Ліда's workshop; her upgrades come in a later stage),
  SETTINGS.
* **5 acts, 19 missions** (`campaign/campaign.json`, `campaign/missions/*.json`):
  Дід's briefing board, phases with objectives, bonus objectives, Дід's rating
  1–10 with his comment, retry from a phase. Story: `docs/campaign/`.
* **Map**: Valdmark, 64 × 64 km of offline-eroded mountains, valleys, the
  capital, the harbour and the coast (`scripts/mountain_world.gd`).
* **Plane**: for now every plane is the red touring plane
  (`scripts/plane_model.gd`); more types come later.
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

**Valdmark** uses the painted landscape across all 64 × 64 km in the menu,
campaign, free camera and free flight; snow stays only on the high peaks.
The world renders at the screen's full resolution on high quality (80 % on
medium, 60 % on low).

**Free flight** (main menu, a temporary tuning mode): the red touring plane,
no mission; the *Physics* button opens live sliders for all of those numbers
(changes act at once), the steering mode switch, a pause switch and target
bots; a data box shows speed, height, bank, G and turn rate. *Save as my
preset* stores the numbers and copies them as `flight_tuning.cfg` text to the
clipboard; *Apply for the whole game* keeps them (user://flight_tuning.cfg,
read over the shipped file at every start); leaving without it restores them.

**Alpine Airfield** (debug builds). Hold the title and select *Alpine
Airfield* for a flight over the runway or *Free Camera* for the painted
valley panorama. *Swallow Hangar* opens a close-up with the controls
hidden (tap to restore them). Alpine and harbour flights start with a compact display.
Use Pause → Physics to open the full instruments and tuning panel.
The flight and panorama commands are `godot -- --free=alpine` and
`godot -- --freecam=62,84 --fchide`.

**Summer Harbour** (debug builds). Hold the title and select
*Summer Harbour* to fly over the port, or run `godot --path . -- --free=harbour`.
For a still view, use Free Camera → Points → Cold Harbour in daylight.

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
| Full-resolution world view (render scale per quality, MSAA on high) + post (bloom, god rays, haze, cockpit composite, G effects) | `scripts/render_view.gd`, `shaders/post.gdshader` |
| Shared textures: cloud coverage and noise, water normals, the plane's shadow | `scripts/gfx.gd` (autoload `Gfx`) |
| The plane: the red touring plane's rounded mesh at game scale, parked with its gear on the airfield | `scripts/plane_model.gd`, `scripts/summer_glider.gd`, `shaders/summer_glider.gdshader` |
| Mountains, valleys, rivers, the sea: baked eroded heightmaps, painted terrain shader (grass, rock plates, snow caps with a light ridge line), painted cumulus puffs | `scripts/mountain_world.gd`, `shaders/mountain_terrain.gdshader`, `shaders/mountain_water.gdshader`, `shaders/cloud_puff.gdshader` |
| Places: the airfield, the capital, the harbour, groves, meadows, rocks, bridges | `scripts/airfield.gd`, `scripts/valdmark_capital.gd`, `scripts/cold_harbour.gd`, `shaders/*` |
| Perspective camera blending chase / cockpit, shake | `scripts/game_camera.gd` |
| Physical sky: single-scattering atmosphere (Rayleigh, Mie, ozone) — blue day, orange / pink dawn and dusk; moon, stars; CPU twin for the haze colours and sunlight tint | `shaders/sky.gdshader`, `scripts/atmo.gd`, `scripts/daynight.gd` |
| Volumetric clouds you can fly through: a full-screen ray-marched cumulus layer lit by the sun, silver lining, white-out inside, ground shadows from the same coverage field; a plane deep in a cloud breaks lock-on; bots hide in clouds | `shaders/cloud_vol.gdshader`, `scripts/clouds.gd` |
| Speed and manoeuvre effects: vapour cone and wing sheets, wingtip vortices, contrails above ~2 km | `scripts/vapor.gd`, `shaders/vapor.gdshader`, `scripts/trails.gd`, `scripts/contrails.gd`, `shaders/ribbon.gdshader` |
| Ground units (tanks, trucks, AA, pillboxes, howitzers) as voxel models | `scripts/voxel_unit.gd`, `scripts/ground_forces.gd`, `shaders/voxel_unit.gdshader` |
| Aerial perspective: height haze coloured like the sky in that direction | `shaders/common.gdshaderinc` (`fogged`) |
| 3D cockpit with live-drawn instrument pages (radar, attitude, moving map, engine) | `scripts/cockpit3d.gd`, `scripts/cockpit_art.gd`, `shaders/cockpit.gdshader` |
| HUD symbology clipped to the projected combiner, helmet target markers | `scripts/cockpit.gd` |

## Credits and data licences

* **swissALTI3D** heights (mountain test, `assets/mountain_test/`) — the
  game's credits must show **«© swisstopo»**.
* **Copernicus GLO-30** heights — © DLR e.V. 2010–2014 and © Airbus Defence
  and Space GmbH 2014–2018, provided under COPERNICUS by the European Union
  and ESA; all rights reserved.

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

### Debug command-line flags (desktop)

`godot --path . -- --play --auto --cam=1 --time=0.0 --shot=out.png --frames=200`
starts the first mission on autopilot in chase view (0 overhead, 1 chase,
2 cockpit) at midnight and saves a screenshot after 200 frames.
`--at=x,z[,y]` moves the jet, `--freecam=x,y` opens the free camera at a
map point (km), `--free=alpine|harbour` starts a free flight there.
