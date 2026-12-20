# Neptune Shader

Neptune Shader, woldan wno91x xafterman xaeonn. Copyright 2026. All rights reserved.

A water focused shader pack for Minecraft with Iris and OptiFine, and NeptuneAudio, an optional Fabric mod for sounds and footprints. Each works without the other.

## Download

Both files are on the Releases page.

- `Neptune_Shader.zip` goes into `.minecraft/shaderpacks`
- `NeptuneAudio-*.jar` goes into `.minecraft/mods`, it needs Fabric API and Minecraft 1.21 or 1.21.1

## Shader

- Boat wakes, ripples, caustics and underwater light
- Volumetric clouds and fog, own skies for the Nether and the End
- Soft shadows, LabPBR materials, bloom, TAA
- Plants bend away from the player
- Living flames with heat shimmer
- Profiles from low to extreme, menu in English and Turkish

Tested on Minecraft 1.21.1 with Iris and an AMD RX 9070. NVIDIA and Intel are not tested yet.

## NeptuneAudio

- Items, blocks and projectiles make a sound when they fall into water, by speed and weight
- Diving, sea ambience, fire, flint, portal and damage sounds
- Footprints in sand, snow and mud
- Every part has its own switch in Music & Sounds
- Water muffles sounds between the two sides of the surface
- Works together with Sound Physics Remastered
- Client only, sends no packets

Build it with `python tools/buildmod.py` and a JDK 21 or newer.

## License

All rights reserved, see `LICENSE`.
