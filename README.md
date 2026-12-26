<p align="center">
  <img src="assets/ui/app_icon_128.png" alt="Dead Reckoning logo" width="104" height="104" />
</p>

<h1 align="center">Dead Reckoning</h1>

<p align="center">
  <strong>DETOURS</strong><br />
  October 24, 1998. No GPS. No cell service. Just rain, timber, and a USGS paper map, but something on 148.42 MHz is calling out.
</p>

<p align="center">
  <a href="https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/tag/v2.0.0"><img src="https://img.shields.io/badge/Release-v2.0.0-4a7c59?style=flat" alt="Release v2.0.0" /></a>
  <a href="https://godotengine.org"><img src="https://img.shields.io/badge/Engine-Godot%204.8-478cbf?style=flat&amp;logo=godotengine&amp;logoColor=white" alt="Godot 4.8" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-8a6d3b?style=flat" alt="License GPLv3" /></a>
  <a href="https://koundinyag-7313.itch.io/dead-reckoning"><img src="https://img.shields.io/badge/itch.io-Play-fa5c5c?style=flat&amp;logo=itchdotio&amp;logoColor=white" alt="itch.io" /></a>
</p>

<p align="center">
  <a href="https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/tag/v2.0.0">Downloads</a> ·
  <a href="RELEASE_NOTES.md">Release Notes</a> ·
  <a href="Docs/PLAYER_GUIDE.md">Player Guide</a> ·
  <a href="Docs/STORY_BIBLE.md">Story</a> ·
  <a href="TERMS_AND_CONDITIONS.md">Terms</a>
</p>

## The TrailBridge Approach

<p align="center">
  <img src="Docs/media/trailbridge_approach.jpg" alt="The TrailBridge Approach timber bridge glowing beneath utility lines in Cascade midnight fog" width="100%" />
</p>

## Gameplay preview

<p align="center">
  <a href="https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/download/v2.0.0/DeadReckoning-v2.0.0-gameplay-preview.mp4">
    <img src="Docs/media/gameplay_preview.gif" alt="Dead Reckoning gameplay preview" width="100%" />
  </a><br />
  <sub>Click the preview for the full 8m 46s gameplay video (720p, with audio).</sub>
</p>

## What it is

You play as Cpl. D. Vance, only survivor from squad HAMMER 1, who crashed into the highway ridges along the sealed 9th Highway. Preceding the crash, something pale and way too tall stepped into the headlights. Now, the truck is half off the road, your crew is gone, and your pocket radio keeps picking up warnings on 148.42 MHz from an Alder Vane lab buried beneath Station HF 01.

The whole basin spans 64 by 64 km of wet Pacific Northwest forest, along with checkpoints, cabins, and relay stations. Test your survival skills as you drive through miles of forest. You are provided with neither HUD Bars nor any assistance. You figure your own way to call off an extraction, before it gets to you.

## Inside the zone

<p align="center">
  <img src="Docs/media/cold_open_van_cab.jpg" alt="Inside the wrecked cab during the cold open" width="49%" />
  <img src="Docs/media/crash_site_dispatch.jpg" alt="Transport wreck at Km 0 in the rain" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/lantern_trail_approach.jpg" alt="Lantern lit trail curving into blue Cascade mist" width="49%" />
  <img src="Docs/media/backcountry_camp_aframe.jpg" alt="A frame tent, fire pit, and supply crate in midnight fog" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/safehouse_dusk.png" alt="Safe house glowing warmly at dusk" width="49%" />
  <img src="Docs/media/safehouse_flare.jpg" alt="Road flare illuminating a timber cabin in the rain" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/cabin_stove_cot.jpg" alt="Cabin interior with warm barrel stove and cot" width="49%" />
  <img src="Docs/media/relay_tower_compound.jpg" alt="Radio relay tower compound in blue night mist" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/outpost_window_medkit.jpg" alt="Outpost cabin window with a medkit inside" width="49%" />
  <img src="Docs/media/snow_canteen_pack.jpg" alt="Packing snow into a canteen in twilight forest" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/inventory_pack.jpg" alt="Inventory pack, vitals, and gear grid" width="49%" />
  <img src="Docs/media/usgs_map_marked.jpg" alt="Paper USGS map with grease pencil marks" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/field_logbook.jpg" alt="Recovered field logbook page and compass" width="76%" />
</p>

## Quick controls

* `WASD`, `Shift`, `Space`, `C` to move, sprint, jump, and crouch.
* `V` switches first person and third person. `F` toggles your flashlight.
* `E` interacts with doors, pickups, generators, breakers, notes, bodies, and radios.
* `LMB`, `RMB`, and `R` shoot, aim, and reload. `LMB` also swings the knife, and `X` carves trail blazes.
* `Tab` opens your pack, `M` unfolds the map (drop the duffel with `H` first), `J` opens field files, and `R` opens the radio when unarmed.

Full manual in [Docs/PLAYER_GUIDE.md](Docs/PLAYER_GUIDE.md).

## Play it

Grab ready builds for **Linux** (`.deb`, `.rpm`, `.AppImage`, `.tar.xz`), **Windows** (installer or portable zip), and **macOS** (universal `.dmg`) from [GitHub Releases](https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/tag/v2.0.0) or [itch.io](https://koundinyag-7313.itch.io/dead-reckoning). Checksums are in `SHA256SUMS.txt` on the release page.

Windows and macOS builds are unsigned, so your OS may show a standard warning on first launch.

You will need a Vulkan capable GPU for Godot 4.8 Forward Plus (else drop your graphics to Low in Settings).

To run from source, install Godot 4.8 and Git LFS, clone the repo, run `git lfs pull`, open `project.godot`, and hit `F5`.

The Engineering notes and tests at [Docs/ARCHITECTURE.md](Docs/ARCHITECTURE.md).

## License and credits

My code, story, scenes, shaders, decals, and original audio are released under GPLv3 (see [LICENSE](LICENSE), [NOTICE](NOTICE), and [TERMS_AND_CONDITIONS.md](TERMS_AND_CONDITIONS.md)). If you fork, port, or remake this project, please credit **Dead Reckoning** by **Koundinya Git** with a link to this repo right on the main screen and credits page.

Third party models, textures, sky assets, and sound effects come from CC0, MIT, and CC BY 4.0 creators including Quaternius, Poly Haven, Kenney, Grab3D, Mint Free 3D Models, MakeHuman, Innerscene Corp, Nox Sound Design, Sky3D, and ESO. Full list in [Docs/ASSET_LICENSES.md](Docs/ASSET_LICENSES.md) and [assets/audio/CREDITS.txt](assets/audio/CREDITS.txt).

The game runs fully offline with zero accounts or telemetry.

<p align="center">
  <sub>Made by Koundinya Git · Stay off 148.42 MHz.</sub>
</p>
