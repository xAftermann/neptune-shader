// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Sandstorms over deserts and badlands, blizzards over snowy land. Needs common and noise.

const vec2 stormWay = vec2(0.83, 0.5578);

// How hard it blows, x with sand and y with snow. Bad weather in a desert is always a storm. Snow often just falls,
// about half of the time the wind joins it, and a thunderstorm is always a blizzard.
vec2 stormForce() {
#if defined OVERWORLD && !defined MODDED
    if (STORM_STRENGTH <= 0.0 || rainStrength <= 0.0) {
        return vec2(0.0);
    }
    float hour = (float(worldDay & 63) * 24000.0 + float(worldTime)) / 3000.0;
    float wild = smoothstep(0.42, 0.62, valueNoise(vec2(hour, 3.5)));
#ifdef IS_IRIS
    wild = max(wild, thunderStrength);
#endif
    return rainStrength * vec2(sandLand, (0.12 + 0.88 * wild) * step(0.5, biomeSnow) * (1.0 - sandLand));
#else
    return vec2(0.0);
#endif
}

// Walls of dust that roll by with the wind, around 1. The clock starts anew after an hour, whole steps hide that.
float stormGust(vec3 world, float time) {
    vec2 way = vec2(-9.0, -6.0) * time;
    float wide = valueNoise(world * vec3(0.022, 0.034, 0.022) + vec3(way.x, 0.0, way.y));
    float fine = valueNoise(world * vec3(0.075, 0.110, 0.075) + vec3(3.0 * way.x, 0.0, 3.0 * way.y));
    return 0.25 + 1.05 * wide + 0.45 * fine;
}

#ifdef FRAGMENT

// Grains that shoot past the eye, drawn out along the wind. Six shells, each shows the grains that lie close to it.
// limit is the way to the next wall. The result is the covered share of the view.
float stormGrains(vec3 direction, float limit, float force) {
    float time = frameTimeCounter;
    vec3 along = vec3(stormWay.x, -0.10, stormWay.y);
    vec3 side = vec3(-stormWay.y, 0.0, stormWay.x);
    float sum = 0.0;
    for (int i = 0; i < 6; i++) {
        float at = 0.9 + 0.9 * float(i) + 0.15 * float(i * i);
        if (at > limit) {
            break;
        }
        vec3 world = mod(cameraPosition, 512.0) + direction * at;
        float fine = 10.0 - 0.95 * float(i);
        vec3 p = vec3(dot(world, along) * 1.1 - (9.0 + float(i)) * time, (world.y + 0.12 * sin(1.7 * time + world.x)) * fine,
                      dot(world, side) * fine);
        vec3 cell = floor(p);
        vec3 dice = random3(ivec3(cell) + ivec3(i * 71));
        if (dice.x > 0.60 * force) {
            continue;
        }
        vec3 gap = p - cell - 0.25 - 0.5 * dice.zxy;
        float grain = smoothstep(0.20, 0.03, length(gap.yz)) * smoothstep(0.50, 0.10, abs(gap.x));
        sum += grain * (0.55 - 0.055 * float(i));
    }
    return min(sum, 0.8);
}

#endif
