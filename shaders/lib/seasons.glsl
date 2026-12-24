// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// The year: fresh green in spring, red and golden woods in autumn, pale grass and thin crowns in winter.
// Needs common and noise. Only for the fragment shaders of solid blocks.
//
// In: the color of the biome that the game sends with every vertex, and the place in the world.
// Out: the same texture in the color of the season.
// INVARIANT: the color of the biome also tells what grows there. Savanna, desert and jungle have no seasons, spruce and
// mangrove stay green, cherry, azalea and pale oak bring no color at all and stay as they are.

#if SEASONS > 0 && defined OVERWORLD

// Share of spring, summer, autumn and winter, the four add up to 1. Every season melts into the next one.
vec4 seasonShare() {
#if SEASONS == 1
    float year = 4.0 * fract((float(worldDay) + float(worldTime) / 24000.0) / float(4 * SEASON_DAYS));
#else
    float year = float(SEASONS) - 1.5;
#endif
    vec4 away = abs(mod(year - vec4(0.5, 1.5, 2.5, 3.5) + 2.0, 4.0) - 2.0);
    return saturate((0.70 - away) / 0.40);
}

// How much the place feels the year, the same for neighbors of one biome
float seasonClimate(vec3 tint) {
    float dry = smoothstep(0.90, 0.98, tint.r / max(tint.g, 0.01));
    float jungle = smoothstep(0.36, 0.42, tint.g - tint.r);
    return (1.0 - dry) * (1.0 - jungle);
}

bool tintIs(vec3 tint, vec3 other) {
    return highest(abs(tint - other)) < 0.006;
}

// 0 for leaves without a season, 1 for a crown of many colors, 2 for birches that only turn golden
int crownKind(vec3 tint) {
    bool plain = lowest(tint) > 0.97;
    bool green = tintIs(tint, vec3(97.0, 153.0, 97.0) / 255.0) || tintIs(tint, vec3(146.0, 198.0, 72.0) / 255.0);
    return plain || green ? 0 : tintIs(tint, vec3(128.0, 167.0, 85.0) / 255.0) ? 2 : 1;
}

// A crown loses a part of its leaves in winter
bool leafFallen(vec3 tint, vec3 rest) {
    float winter = seasonShare().w;
    if (winter <= 0.0 || crownKind(tint) == 0) {
        return false;
    }
    return random(ivec3(floor(rest * 8.0 + 0.01))) < 0.46 * winter * seasonClimate(tint);
}

void seasonLeaves(inout vec3 color, vec3 tint, vec3 rest) {
    int kind = crownKind(tint);
    if (kind == 0) {
        return;
    }
    vec4 share = seasonShare();
    if (share.y >= 1.0) {
        // The game itself always shows summer
        return;
    }
    vec3 wanted = mix(tint, tint * vec3(1.04, 1.13, 0.78), share.x);
    if (share.z > 0.0) {
        // Whole trees differ, and inside of a crown the outer twigs turn first
        float tree = saturate(1.6 * valueNoise(rest.xz * 0.11 + 57.0) - 0.3);
        float twig = valueNoise(rest * 0.8);
        float t = saturate(0.75 * tree + 0.45 * twig - 0.1);
        vec3 golden = mix(vec3(0.86, 0.66, 0.16), vec3(0.93, 0.74, 0.22), twig);
        vec3 autumn = t < 0.5 ? mix(vec3(0.80, 0.68, 0.20), vec3(0.88, 0.45, 0.12), 2.0 * t)
                              : mix(vec3(0.88, 0.45, 0.12), vec3(0.70, 0.17, 0.09), 2.0 * t - 1.0);
        wanted = mix(wanted, kind == 2 ? golden : autumn, share.z * (0.80 + 0.20 * twig));
    }
    wanted = mix(wanted, vec3(0.52, 0.42, 0.29), 0.80 * share.w);
    wanted = mix(tint, wanted, seasonClimate(tint));
    color = saturate(color / max(tint, 0.05) * wanted);
}

// Grass, ferns and everything else that wears the color of the biome
void seasonGrass(inout vec3 color, vec3 tint, vec3 rest) {
    if (tint.g < 1.08 * max(tint.r, tint.b) || tint.g < 0.45) {
        return;
    }
    vec4 share = seasonShare();
    if (share.y >= 1.0) {
        return;
    }
    float patchy = share.z + share.w > 0.0 ? valueNoise(rest.xz * 0.16 + 11.0) : 0.0;
    vec3 wanted = mix(tint, tint * vec3(0.92, 1.07, 0.82), share.x);
    wanted = mix(wanted, mix(tint * vec3(1.16, 0.96, 0.76), vec3(0.70, 0.60, 0.30), 0.55 * patchy), share.z);
    wanted = mix(wanted, mix(vec3(0.62, 0.60, 0.43), vec3(0.54, 0.56, 0.42), patchy), 0.78 * share.w);
    wanted = mix(tint, wanted, seasonClimate(tint));
    color = saturate(color / max(tint, 0.05) * wanted);
}

#endif
