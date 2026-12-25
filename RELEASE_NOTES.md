<p align="center">
  <img src="assets/ui/app_icon_128.png" alt="Dead Reckoning logo" width="84" height="84" />
</p>

<h1 align="center">Dead Reckoning v2.0.0</h1>

<p align="center">
  <strong>Project Blackwood</strong> · December 26, 2026<br />
  <a href="https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/tag/v2.0.0">Download Builds</a> ·
  <a href="README.md">README</a> ·
  <a href="Docs/STORY_BIBLE.md">Story</a> ·
  <a href="Docs/PLAYER_GUIDE.md">Player Guide</a>
</p>

This is the biggest update I have shipped for Dead Reckoning so far. I wanted Highway 9 to feel less empty, more tense, and way more physical without shrinking the 64 by 64 km valley.

## The TrailBridge Approach

<p align="center">
  <img src="Docs/media/trailbridge_approach.jpg" alt="The TrailBridge Approach timber bridge glowing beneath utility lines in Cascade midnight fog" width="100%" />
</p>

<p align="center">
  <img src="Docs/media/lantern_trail_approach.jpg" alt="Lantern lit trail curving into blue Cascade mist" width="49%" />
  <img src="Docs/media/relay_tower_compound.jpg" alt="Radio relay tower compound in blue night mist" width="49%" />
</p>

## What changed

* **New story and four endings.** I rebooted the whole narrative as Project Blackwood with rewritten field files, logbook entries, placards, and body vignettes. At Station HF 01 you can now pull the east thermal purge breaker, send telemetry clean, send it infected as Subject 08, or slip past the north gate.
* **Voiced radio and reactive sound.** Added 14 filtered VHF voice transmissions, 4 degraded tape loops, a heartbeat tied to dread and health, creaking timber, tower guy wire pings, cabin drips, and a rising low drone near HF 01. Ambient wildlife now goes quiet when a Woodland Being closes in. Fixed relay calls 1 and 2 so they play real audio, synced captions to actual clip lengths, and hooked radio voice volume up to the receiver dial and mute toggle.
* **Better ballistics and impacts.** Both guns now use physical bullets with drop, drag, glass piercing, wood penetration, ricochets, and spinning brass casings. Replaced boxy dirt and road throwoff with irregular soil clods, dark asphalt chips, glowing glancing sparks, sawdust, thin glass shards, and expanding dust plumes. Added normal mapped impact decals, breakable crates, and detonating propane tanks. Fixed weapon and impact audio so they route through WorldSFX instead of bypassing volume sliders.
* **Smarter threats and wildlife.** Woodland Beings now check line of sight, investigate gunshots and blasts, flank around light, lean around cover, and keep clear of flares. Wolves pack flank and flee when hurt, bears bluff before charging, and deer panic across nearby herds.
* **Denser world and set pieces.** Expanded the valley blueprint to 1,677 sites while keeping the full 64 by 64 km scale. Opened up the rear cargo bay of the crashed truck with a walkable ramp, interior lighting, crew, and supplies. Added staggered relay tower floodlight surges, Gate 01 breach audio, corridor stingers, and knocking beneath the HF 01 hatch.
* **Character polish and fixes.** Fixed the backward sprint lean, stopped the right arm from snapping out while holding the duffel, curled the fingers naturally, balanced the run cadence, seated the shoulder flashlight flush against the strap, and moved non solid ground pickups and bodies onto their own collision layer so you stop snagging on them.

<p align="center">
  <img src="Docs/media/safehouse_dusk.png" alt="Safe house glowing warmly at dusk" width="72%" />
</p>

## Downloads and notes

Pick your build on the [v2.0.0 release page](https://github.com/KoundinyaG-7313/Dead_Reckoning/releases/tag/v2.0.0). Linux ships as `.deb`, `.rpm`, `.AppImage`, and portable `.tar.xz`. Windows ships as an installer and portable zip. macOS ships as a universal `.dmg`. Standalone assets, source archives, and `SHA256SUMS.txt` are attached there too.

Windows and macOS builds are unsigned, so your system may prompt you before the first launch. Tested with 14 out of 14 automated suites passing plus live Vulkan checks across the crash site, cargo bay, third person sprint, ballistics, radio voice playback, and relay surge.

Thanks for playing and sending feedback. Stay off 148.42 MHz.
