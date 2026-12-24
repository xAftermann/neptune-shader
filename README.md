# Neptune Shader

Neptune Shader, woldan wno91x xafterman xaeonn. Copyright 2026. All rights reserved.

A water focused shader pack for Minecraft with Iris and OptiFine.

**[Download](https://github.com/xAftermann/neptune-shader/releases/latest)** | **[Discord](https://discord.gg/6dAdB9UCun)** | **[NeptuneAudio, the sound mod](https://github.com/xAftermann/neptune-audio)**

## Install

Put the zip (`Neptune_Shader-v1.3.0.zip` or newer) from the [Releases page](https://github.com/xAftermann/neptune-shader/releases/latest) into `.minecraft/shaderpacks` and choose it in the shader menu.

## Features

- Boat wakes, ripples, caustics and underwater light
- Volumetric clouds and fog, own skies for the Nether and the End
- Soft shadows, LabPBR materials, bloom, TAA
- Plants bend away from the player
- Living flames with heat shimmer
- Underwater: eyes that adapt, clear water close by, colors by biome and depth, light shafts and marine snow
- Branching lightning, a rare solar eclipse and a cosmic armor glint
- Animals with real coats and skin, lush leaves that glow against the sun, shafts of light under the trees
- Real fur, blinking eyes, seasons, snow that settles, sandstorms and blizzards, white waterfalls
- Colored light that flows around corners, reflections of things that are not on the screen (Iris)
- Render scale from 50 to 100 for slower computers
- Profiles from low to extreme, menu in English and Turkish

Tested on Minecraft 1.21.1 with Iris and an AMD RX 9070. NVIDIA and Intel are not tested yet.

## NeptuneAudio

The optional sound mod for this pack (Fabric, Forge and NeoForge, Minecraft 1.14 to 26.4.1) has its own repository: **[xAftermann/neptune-audio](https://github.com/xAftermann/neptune-audio)**

It adds water, sea, fire, portal and damage sounds and footprints. Shader and mod work without each other.

## Discord

Questions, bugs, ideas and news about new versions: **https://discord.gg/6dAdB9UCun**

## Release

1. Raise `version` in `version.properties` and write a section in `CHANGELOG.md`, commit and push
2. `python tools/publish.py` shows what would go where
3. Push the tag, for example `git tag v1.2.1` and `git push origin v1.2.1`. GitHub Actions checks, packs and publishes on Modrinth, CurseForge and GitHub

Without Actions: copy `.env.example` to `.env`, fill in the tokens and run `python tools/publish.py --build --publish`.

## License

All rights reserved, see `LICENSE`.
