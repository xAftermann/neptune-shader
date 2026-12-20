// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Air and light of the Nether, different in every biome. Lava and hot air work in all dimensions.
// Needs common, noise, packing, color, pbr, shadows and lighting. The vertex shader has to call prepareSky.

//////////////////// Lava ////////////////////

// Color of molten rock, heat runs from 0 (black crust) to 1 (fresh lava)
vec3 moltenColor(float heat) {
    vec3 color = vec3(2.6, 0.30, 0.012) * heat * heat;
    color += vec3(9.8, 3.2, 0.28) * sqr(smoothstep(0.30, 1.0, heat));
    return color * LAVA_BRIGHTNESS;
}

// Plates of crust that drift apart and close again, hot cracks between them.
// spot is the place on the surface in blocks, wide the size of a pixel there.
float lavaHeat(vec2 spot, float wide) {
    // The timer starts over after an hour, all movements run in circles that close by then
    float hour = frameTimeCounter * TAU / 3600.0;
    vec2 drift = vec2(sin(17.0 * hour), cos(17.0 * hour)) * 2.2;
    vec2 p = spot * 0.46 + drift;
    vec2 bend = vec2(fractalNoise(p * 1.4 + 3.1, 3), fractalNoise(p * 1.4 + 47.6, 3)) - 0.5;
    vec2 plates = cellNoise(p + 1.1 * bend, 240.0 * hour);
    float crack = plates.y - plates.x;

    // Large currents of hotter and colder lava below
    float current = valueNoise(spot * 0.11 - 0.8 * drift + 90.0);
    float rough = fractalNoise(spot * 3.1 + 1.4 * drift, 4);

    // The crust is thin next to a crack and glows from below, its middle is cold and rough
    float heat = exp(-crack * (13.0 - 5.0 * current)) * (0.80 + 0.40 * rough);
    heat += (0.17 + 0.26 * current) * exp(-crack * 2.6) + 0.10;
    heat -= 0.34 * smoothstep(0.35, 0.75, rough) * (1.0 - heat);

    // Short young cracks inside of the plates
    float fine = smoothstep(0.30, 0.08, wide);
    if (fine > 0.0) {
        vec2 small = cellNoise(p * 2.3 + 1.9 * bend + 31.0, 330.0 * hour);
        float young = exp(-(small.y - small.x) * 13.0) * smoothstep(0.40, 0.66, valueNoise(spot * 0.9 + 60.0 + drift));
        heat = max(heat, young * (0.34 + 0.36 * current) * fine);
    }
    // Far away the cracks are thinner than a pixel, they would only flicker
    return mix(heat, 0.57 + 0.10 * current, smoothstep(0.35, 2.2, wide));
}

// Radiance of a lava block, color is the linear color of its texture
vec3 lavaSurface(vec3 world, vec3 normal, vec3 color, float wide) {
#ifdef LAVA_VEINS
    vec3 a = abs(normal);
    vec2 spot = world.xz;
    bool falling = a.y < 0.5;
    if (falling) {
        spot = vec2(a.x > a.z ? world.z : world.x, world.y * 0.55 + frameTimeCounter * 0.4);
    }
    float heat = lavaHeat(spot, wide);
    // Falling lava never comes back to its start. In the last seconds before the timer starts over
    // it fades into the pattern that follows.
    float restart = smoothstep(3594.0, 3600.0, frameTimeCounter);
    if (falling && restart > 0.0) {
        heat = mix(heat, lavaHeat(spot - vec2(0.0, 1440.0), wide), restart);
    }
    // Bright spots of the texture still show in the crust
    heat *= 0.90 + 0.25 * luminance(color);
    return moltenColor(saturate(heat));
#else
    return color * vec3(1.15, 0.92, 0.70) * (6.0 * LAVA_BRIGHTNESS);
#endif
}

// Hot air above lava and fire bends the light. The result is an offset for the screen position uv.
// direction keeps the pattern in place while the camera turns, away is the distance of the pixel.
vec2 heatShimmer(vec2 uv, vec3 direction, float away) {
    if (HEAT_SHIMMER <= 0.0 || isEyeInWater != 0) {
        return vec2(0.0);
    }
    float hot = 0.0;
#ifdef NETHER
    hot = 0.22 * smoothstep(40.0, 160.0, away);
#endif
    // Is there lava or a flame a few blocks below this line of sight?
    float below = 0.012;
    for (int i = 0; i < 5; i++) {
        vec2 spot = uv - vec2(0.0, below);
        if (spot.y <= 0.0) {
            break;
        }
        ivec2 pixel = ivec2(spot * viewSize);
        int code = int(unpackBytes(texelFetch(colortex2, pixel, 0).a).x * 255.0 + 0.5);
        bool flame = code >> 3 == FLAME;
        if (code >> 3 == LAVA || flame) {
            float lava = linearDepth(texelFetch(depthtex1, pixel, 0).r);
            float height = below * 2.0 * lava / gbufferProjection[1].y;
            float power = flame ? 0.55 * exp(-1.1 * height) : exp(-0.8 * height);
            hot = max(hot, power * linearStep(0.5, flame ? 6.0 : 12.0, away - lava));
        }
        below *= 1.9;
    }
    if (hot <= 0.0) {
        return vec2(0.0);
    }
    vec3 p = direction * 48.0 - vec3(0.0, frameTimeCounter * (44.0 * 256.0 / 3600.0), 0.0);
    vec2 wave = vec2(valueNoise(p), valueNoise(p.zxy + 60.0)) - 0.5;
    return wave * vec2(1.0 / aspectRatio, 1.0) * (hot * 0.012 * HEAT_SHIMMER);
}


#ifdef NETHER

#ifdef VERTEX
flat out vec4 netherMist;
flat out vec4 netherGlow;
flat out float netherBand;
#else
flat in vec4 netherMist;   // color of the haze close to the camera, what it takes away per block
flat in vec4 netherGlow;   // color of the haze far away, light of the lava seas
flat in float netherBand;  // how narrow the bright band at the horizon is
#endif

// Surface of the lava seas
const float lavaLevel = 32.0;
const vec3 lavaTint = vec3(1.00, 0.30, 0.05);


//////////////////// Biomes ////////////////////

#ifdef VERTEX

vec3 netherFill;

void addBiome(float share, vec3 mist, float density, vec3 glow, float band, float lava, vec3 fill) {
    netherMist += vec4(mist, density) * share;
    netherGlow += vec4(glow, lava) * share;
    netherBand += band * share;
    netherFill += fill * share;
}

void prepareSky() {
    netherMist = vec4(0.0);
    netherGlow = vec4(0.0);
    netherBand = 0.0;
    netherFill = vec3(0.0);

    float wastes = 1.0;
#ifdef NETHER_BIOME_COLORS
    // Cold ghostly mist
    addBiome(netherSoul, vec3(0.010, 0.066, 0.084), 0.0088, vec3(0.040, 0.285, 0.330), 9.0, 0.22, vec3(0.095, 0.190, 0.232));
    // Burgundy close by, amber far away
    addBiome(netherCrimson, vec3(0.066, 0.0045, 0.022), 0.0078, vec3(0.420, 0.110, 0.034), 26.0, 0.70, vec3(0.228, 0.128, 0.130));
    // Glowing plants in a teal twilight
    addBiome(netherWarped, vec3(0.003, 0.054, 0.050), 0.0078, vec3(0.016, 0.270, 0.215), 9.0, 0.22, vec3(0.074, 0.205, 0.196));
    // Thick ash, the fires behind it only show at the horizon
    addBiome(netherBasalt, vec3(0.046, 0.047, 0.057), 0.0125, vec3(0.520, 0.165, 0.046), 110.0, 0.75, vec3(0.166, 0.164, 0.180));

    // Biomes from mods take the fog color of the game
    wastes = netherWastes;
    float rest = saturate(1.0 - wastes - netherSoul - netherCrimson - netherWarped - netherBasalt);
    vec3 tint = hueOf(toLinear(fogColor) + 0.002);
    vec3 embers = mix(tint, vec3(1.0, 0.30, 0.10), 0.3);
    addBiome(rest, tint * 0.080 + 0.004, 0.0075, embers * 0.42, 11.0, 0.70, mix(vec3(1.0), tint, 0.5) * 0.215);
#endif
    // Smoky crimson with embers in the distance
    addBiome(wastes, vec3(0.084, 0.0085, 0.0070), 0.0062, vec3(0.430, 0.056, 0.020), 12.0, 1.00, vec3(0.206, 0.142, 0.122));

    netherMist.a *= NETHER_FOG_DENSITY;
    netherGlow.a *= NETHER_LAVA_GLOW;
}

// There is no sun in here
KeyLight keyLight() {
    return KeyLight(vec3(0.0, 1.0, 0.0), vec3(0.0));
}

// Light of the haze from all sides. Walls that face different ways differ a little, flat light would hide their shape.
SkyLight ambientLight() {
    vec3 fill = netherFill * NETHER_AMBIENT;
    return SkyLight(fill, fill * vec3(0.10, 0.08, 0.05), fill * vec3(0.16, 0.19, 0.22), fill * vec3(-0.07, -0.09, -0.10));
}

#endif


//////////////////// Light of the lava seas ////////////////////

// How much of it is left at a height
float lavaReach(float y) {
    return smoothstep(lavaLevel - 6.0, lavaLevel - 1.0, y) * exp(-max(y - lavaLevel, 0.0) / 20.0);
}

// Orange light from below on cliffs, bridges and fortress floors. Add it to the light of the sky.
vec3 lavaGlow(vec3 world, vec3 normal) {
    float facing = 0.5 - 0.5 * normal.y;
    return lavaTint * (0.55 * netherGlow.a * lavaReach(world.y) * facing * (0.35 + 0.65 * facing));
}


//////////////////// Haze ////////////////////

// Color of the haze in a direction, depth is 0 at the camera and 1 in the distance.
// Dark nearby and bright behind, so the outlines of distant fortresses and cliffs stay clear.
vec3 hazeColor(vec3 direction, float depth) {
    float band = 1.0 / (1.0 + netherBand * direction.y * direction.y);
    return mix(netherMist.rgb, netherGlow.rgb, 0.85 * depth * band);
}

// Smoke drifts in wide layers. 1 on average.
float hazeDensity(vec3 world) {
    float hour = frameTimeCounter * 256.0 / 3600.0;
    vec3 p = world * vec3(0.031, 0.070, 0.031);
    float smoke = valueNoise(p + vec3(3.0 * hour, 0.0, hour)) * 0.65;
    smoke += valueNoise(p * 2.7 + vec3(7.0 * hour, 2.0 * hour, 0.0)) * 0.35;
    // Ash sinks down to the lava and gathers below the ceiling
    float layer = 0.85 + 0.75 * exp(-max(world.y - lavaLevel, 0.0) / 14.0) + 0.45 * smoothstep(88.0, 122.0, world.y);
    return layer * (0.35 + 1.3 * smoke);
}

// What lies behind the loaded world, for reflections and fog
vec3 softSky(vec3 direction) {
    vec3 color = hazeColor(direction, 1.0);
    return color + lavaTint * (0.30 * netherGlow.a * smoothstep(0.08, -0.45, direction.y));
}

// The same with drifting smoke. There are no clouds in here, the second argument is for the Overworld.
vec3 renderSky(vec3 direction, vec4 clouds, vec2 noise) {
    float hour = frameTimeCounter * TAU / 3600.0;
    vec3 p = direction * vec3(3.0, 8.0, 3.0) + 20.0;
    float smoke = fractalNoise(p + 2.0 * vec3(sin(20.0 * hour), 0.0, cos(20.0 * hour)), 5);
    vec3 color = softSky(direction) * (0.55 + 0.90 * smoothstep(0.25, 0.75, smoke));
    return hideSteps(color, noise.x);
}

#endif
