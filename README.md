<p align="center">
  <img src="assets/ui/app_icon_128.png" alt="Dead Reckoning logo" width="104" height="104" />
</p>

<h1 align="center">Dead Reckoning</h1>

<p align="center">
  <strong>Project Blackwood · v2.0.0</strong><br />
  October 24, 1998. No GPS. No cell service. Just rain, timber, a paper map, and something talking on 148.42 MHz.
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

<p align="center">
  <img src="Docs/media/trailbridge_approach.jpg" alt="Timber bridge beneath power lines in foggy Cascade night" width="100%" />
</p>

## What it is

You play as Cpl. D. Vance, the only survivor from squad HAMMER 1 after a midnight crash along sealed Highway 9. Something pale and way too tall stepped into the headlights. Now the truck is on its side, your crew is gone, and your pocket radio keeps picking up warnings on 148.42 MHz from an Alder Vane lab buried beneath Station HF 01.

The whole basin spans 64 by 64 km of wet Pacific Northwest forest, checkpoints, cabins, and relay stations. Keep yourself warm, read the paper map, power all three relays, and pick how it ends: burn the shaft, transmit the data, become Subject 08, or slip past the north gate and run.

## Inside the zone

<p align="center">
  <img src="Docs/media/clip_hammer1_bay_v2.gif" alt="Walking into the hollow rear cargo bay of the wrecked truck" width="49%" />
  <img src="Docs/media/clip_relay_surge_v2.gif" alt="Relay tower lights surging on with a radio call" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/hammer1_bay_v2.jpg" alt="Interior of the wrecked cargo bay with fallen crew and rifle" width="49%" />
  <img src="Docs/media/hwy9_milepost_v2.jpg" alt="Sector 04 milepost sign in Highway 9 fog" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/hf01_finale_v2.jpg" alt="Station HF 01 concrete bowl at dusk" width="49%" />
  <img src="Docs/media/inventory_pack.jpg" alt="Inventory pack, vitals, and gear grid" width="49%" />
</p>

<p align="center">
  <img src="Docs/media/usgs_map_marked.jpg" alt="Paper USGS map with grease pencil marks" width="49%" />
  <img src="Docs/media/safehouse_flare.jpg" alt="Road flare glowing beside a timber cabin" width="49%" />
</p>

## Quick controls

* `WASD`, `Shift`, `Space`, `C` to move, sprint, jump, and crouch.
* `V` switches first person and third person. `F` toggles your flashlight.
* `E` interacts with doors, pickups, generators, breakers, notes, bodies, and radios.
* `LMB`, `RMB`, and `R` shoot, aim, and reload. `LMB` also swings the knife, and `X` carves trail blazes.
* `Tab` opens your pack, `M` unfolds the map (drop the duffel with `H` first), `J` opens field files, and `R` opens the radio when unarmed.

Full manual in [Docs/PLAYER_GUIDE.md](Docs/PLAYER_GUIDE.md).

## Play it

Grab ready builds for **Linux** (`.deb`, `.rpm`, `.AppImage`, `.tar.xz`), **Windows** (installer or portable zip), and **macOS** (universal `.dmg`) from [GitHub Releases](https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/tag/v2.0.0) or [itch.io](https://koundinyag-7313.itch.io/dead-reckoning). Checksums live in `SHA256SUMS.txt` on the release page.

Windows and macOS builds are unsigned, so your OS may show a standard warning on first launch. You will need a Vulkan capable GPU for Godot 4.8 Forward Plus (or drop Graphics to Medium or Low in Settings).

To run from source, install Godot 4.8 and Git LFS, clone the repo, run `git lfs pull`, open `project.godot`, and hit `F5`. Engineering notes and tests live in [Docs/ARCHITECTURE.md](Docs/ARCHITECTURE.md).

## License and credits

My code, story, scenes, shaders, decals, and original audio are released under GPLv3 (see [LICENSE](LICENSE), [NOTICE](NOTICE), and [TERMS_AND_CONDITIONS.md](TERMS_AND_CONDITIONS.md)). If you fork, port, or remake this project, please credit **Dead Reckoning** by **Koundinya Git** with a link to this repo right on the main screen and credits page.

Third party models, textures, sky assets, and sound effects come from CC0, MIT, and CC BY 4.0 creators including Quaternius, Poly Haven, Kenney, Grab3D, Mint Free 3D Models, MakeHuman, Innerscene Corp, Nox Sound Design, Sky3D, and ESO. Full list in [Docs/ASSET_LICENSES.md](Docs/ASSET_LICENSES.md) and [assets/audio/CREDITS.txt](assets/audio/CREDITS.txt).

The game runs fully offline with zero accounts or telemetry.

<p align="center">
  <sub>Made by Koundinya Git · Stay off 148.42 MHz.</sub>
</p>
