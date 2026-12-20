// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Fire and campfires: tongues that sway and stretch, and colors that follow the heat.
// The shadow pass moves the vertices with the same code. Needs common.

// The logs of a campfire lie along the axes, only its flames stand across the block
bool isFlame(int id, vec3 face) {
#ifdef LIVING_FIRE
    if (id == 302 || id == 312) {
        return true;
    }
    return (id == 307 || id == 313) && abs(face.x) > 0.3 && abs(face.z) > 0.3;
#else
    return false;
#endif
}

// Angle of a wave. The timer starts over after an hour, a whole number of turns fits into it.
float flameTurn(float turns) {
    return TAU * fract(turns * (frameTimeCounter / 3600.0));
}

#ifdef VERTEX

// Way of a vertex in blocks. It depends on the place alone, so planes that share a corner stay together.
// middle is the way to the center of the block, upper tells the top of the texture.
vec3 flameOffset(vec3 world, vec3 middle, bool upper) {
    if (!upper) {
        return vec3(0.0);
    }
    float height = middle == vec3(0.0) ? 1.0 : clamp(0.5 - middle.y, 0.0, 1.4);
    float place = dot(world, vec3(2.1, 0.9, 1.7));
    vec3 a = sin(vec3(flameTurn(3960.0), flameTurn(4680.0), flameTurn(6120.0)) + vec3(1.0, 1.7, 0.6) * place);
    vec3 b = sin(vec3(flameTurn(9000.0), flameTurn(7920.0), flameTurn(11160.0)) - vec3(1.9, 1.1, 2.3) * place);
    vec3 way = 0.65 * a + 0.35 * b;
    return vec3(0.075, 0.070, 0.075) * way * height;
}

#else

// Bends the rows of the texture, more towards the tips. The waves climb up the flame.
// tile is the middle and half of the size of the texture in the atlas.
vec2 flameSpot(vec2 spot, vec4 tile, vec3 world) {
    vec2 size = max(tile.zw, vec2(1e-6));
    vec2 p = (spot - tile.xy) / size;
    float height = 0.5 - 0.5 * p.y;
    float place = dot(world.xz, vec2(1.9, 2.3));
    float sway = 0.60 * sin(7.0 * world.y - flameTurn(5400.0) + place);
    sway += 0.40 * sin(13.0 * world.y - flameTurn(10080.0) - 1.6 * place);
    float lift = sin(5.0 * world.y - flameTurn(6840.0) + 2.0 * place + 2.5 * p.x);
    p += vec2(0.15 * sway, 0.07 * lift) * height;
    return tile.xy + clamp(p, -0.985, 0.985) * size;
}

// White and gold where it burns hottest, orange and red at the edge, soul fire runs from white to deep blue.
// Changes the color and returns the strength of the glow.
float flameColor(inout vec3 color, vec2 spot, vec4 tile, vec3 hue) {
    float height = saturate(0.5 - 0.5 * (spot.y - tile.y) / max(tile.w, 1e-6));
    bool soul = hue.b > hue.r;
    float bright = soul ? luminance(color) : 0.5 * color.g + 0.5 * color.b + 0.18;
    // Flames cool down on their way up
    float heat = saturate(smoothstep(0.20, 0.95, bright) + 0.18 - 0.30 * height);
    vec3 rim = soul ? vec3(0.05, 0.26, 0.86) : vec3(0.90, 0.22, 0.05);
    vec3 body = soul ? vec3(0.14, 0.72, 0.96) : vec3(1.00, 0.57, 0.14);
    vec3 core = soul ? vec3(0.86, 1.00, 1.00) : vec3(1.00, 0.93, 0.70);
    vec3 burn = mix(mix(rim, body, saturate(2.0 * heat)), core, saturate(2.0 * heat - 1.0));
    color = mix(color, burn, 0.85);
    return 0.36 + 0.42 * heat;
}

#endif
