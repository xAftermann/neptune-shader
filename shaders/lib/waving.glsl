// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Wind and currents for plants, leaves and everything that hangs. Only for vertex shaders.
// Needs common, noise and water.

// Push of the wind at a place, about 1 in a strong gust. The timer starts over after an hour,
// so the noise moves whole tiles and every swing has a whole number of turns by then.
vec2 windPush(vec2 spot) {
    const vec2 way = vec2(0.83, 0.5578);
    float hour = frameTimeCounter / 3600.0;
    vec2 drift = 256.0 * floor(vec2(6.0, 4.0) * WIND_SPEED + 0.5) * hour;
    float gust = valueNoise(spot / 14.0 - drift);
    gust = 0.22 + 0.9 * gust * gust;
    vec2 turns = floor(vec2(1620.0, 2340.0) * WIND_SPEED + 0.5) * hour;
    vec2 swing = sin(TAU * fract(turns) - vec2(dot(spot, vec2(0.61, 0.33)), dot(spot, vec2(-0.47, 0.83))));
    vec2 push = way * (0.45 + 0.55 * swing.x) + vec2(-way.y, way.x) * (0.4 * swing.y);
    return push * (gust * WIND_STRENGTH * (1.0 + 0.8 * rainStrength));
}

// Slow water pushes back and forth. A second, slower swell from another side keeps the strokes from repeating,
// and the height in the phase bends long kelp into an S instead of a stiff pole.
vec2 currentPush(vec3 world) {
    float hour = frameTimeCounter / 3600.0;
    vec2 turns = floor(vec2(430.0, 310.0) * WIND_SPEED + 0.5) * hour;
    vec2 swell = floor(vec2(170.0, 230.0) * WIND_SPEED + 0.5) * hour;
    vec2 first = sin(TAU * fract(turns) - vec2(dot(world, vec3(0.35, 0.9, 0.2)), dot(world, vec3(-0.25, 0.7, 0.4))));
    vec2 second = sin(TAU * fract(swell) - vec2(dot(world, vec3(0.12, 0.45, -0.30)), dot(world, vec3(0.20, 0.38, 0.15))));
    return (0.72 * first + 0.42 * second) * WIND_STRENGTH;
}

// Bends a stem of this height, the tip sinks a little so that it keeps its length
vec3 bendStem(vec2 push, float height) {
    return vec3(push.x, -dot(push, push) / (2.0 * max(height, 0.25)), push.y);
}

// Way of a vertex in blocks.
// id      number from block.properties
// world   position of the vertex
// middle  way from the vertex to the center of its block, 0 if the loader does not know it
// upper   the vertex belongs to the top of the texture, replaces middle then
// level   sky light, there is no wind in caves
vec3 windOffset(int id, vec3 world, vec3 middle, bool upper, float level) {
#ifdef OVERWORLD
    float open = 0.1 + 0.9 * smoothstep(0.25, 0.85, level);
#else
    float open = 0.45;
#endif
    // All vertices of a plant use the same place, both halves of a tall one as well
    vec2 root = world.xz + middle.xz;
    float height = middle == vec3(0.0) ? (upper ? 1.0 : 0.0) : saturate(0.5 - middle.y);
    vec3 offset = vec3(0.0);

    switch (id) {
#ifdef WAVING_PLANTS
        case 100: case 101: case 102: case 131: case 132: case 151: case 152: {
            // Grass is softer than flowers and crops
            float soft = id == 100 ? 0.30 : 0.17;
            offset = bendStem(windPush(root) * (soft * open * height * height), height);
            break;
        }
        case 103: case 104: {
            height += id == 104 ? 1.0 : 0.0;
            offset = bendStem(windPush(root) * (0.11 * open * height * height), height);
            break;
        }
#endif
#ifdef WAVING_LEAVES
        case 105: case 150: {
            // Depends on the place only, neighbors share their corners and stay together
            vec2 push = windPush(world.xz + world.y * 0.7) * (0.055 * open);
            offset = vec3(push.x, 0.5 * (push.x - push.y), push.y);
            break;
        }
        case 106: case 107: case 108: case 130: {
            vec2 push = windPush(world.xz + world.y * 0.45) * (0.05 * open);
            offset = vec3(push.x, 0.0, push.y);
            break;
        }
#endif
#ifdef WAVING_WATERPLANTS
        case 109: {
            vec2 push = currentPush(world) * 0.07;
            offset = vec3(push.x, 0.0, push.y);
            break;
        }
        case 110: case 111: {
            height += id == 111 ? 1.0 : 0.0;
            vec2 push = currentPush(vec3(root.x, world.y, root.y)) * (0.09 * height);
            offset = bendStem(push, height);
            break;
        }
        case 112: {
            offset.y = waveOffset(world.xz).y;
            break;
        }
#endif
#ifdef WAVING_LANTERNS
        case 120: {
            vec2 push = windPush(root + world.y * 0.3) * (0.035 * open);
            offset = vec3(push.x, 0.0, push.y);
            break;
        }
        case 121: case 122: case 123: {
            // Starts where the chain above ends and swings around that point
            float top = world.y + middle.y + 0.5;
            vec2 push = windPush(root + top * 0.3) * open;
            offset = bendStem(push * (0.035 + 0.11 * (1.0 - height)), 1.0);
            break;
        }
#endif
        default:
            break;
    }
    return offset;
}
