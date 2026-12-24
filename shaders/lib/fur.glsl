// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Hair that really stands out of the body. The geometry shader draws thin copies of every face above it, each a little
// further out, and the fragment shader keeps only the spots where a hair passes through that height.
// Needs common, noise and creatures.
//
// In: kind and number of the mob, the place on its picture in pixels of the model.
// Out: the copies, and which strand a pixel belongs to.
// INVARIANT: the body itself keeps its exact depth, armor and glint are drawn on top of it a second time.
// INVARIANT: a hair has the color of the pixel it grows out of, also where it leans over the next one.

#if CREATURE_DETAIL > 0

// Pixels of the model that one picture is wide, packs with finer pictures have the same animal
float pictureWidth(int mob) {
    switch (mob) {
        case 873: return 48.0;
        case 879: case 880: return 128.0;
        default: return 64.0;
    }
    return 64.0;
}

#endif

#if CREATURE_DETAIL > 0 && FUR_LAYERS > 0

// Length of the coat in pixels of the model, 16 of them are one block
float coatLength(int mob, int kind) {
    if (kind == KIND_WOOL) {
        return 0.90;
    }
    switch (mob) {
        case 870: return 0.34;
        case 871: return 0.42;
        case 872: return 0.72;
        case 873: return 0.80;
        case 874: return 0.50;
        case 875: return 0.20;
        case 876: return 0.80;
        case 877: return 0.55;
        case 878: return 0.65;
        case 879: return 0.80;
        case 880: return 0.95;
        default: return 0.0;
    }
    return 0.0;
}

// No fur further away than this many blocks, it is thinner than a pixel there
const float furAway = 22.0;

#ifdef FRAGMENT

// INVARIANT: no return in the middle of this function. With one, Radeon drivers write the depth of pixels that are
// discarded afterwards, and the body gets holes of 8 x 8 pixels.
// Does a hair pass through this height? root is the place where it grows, tone its own brightness.
bool strandHere(int kind, vec2 t, float layer, Born born, float span, float noise, out vec2 root, out float tone) {
    bool wool = kind == KIND_WOOL;
    float dense = (wool ? 4.2 : 7.0) / mix(1.0, born.thick, 0.4);
    // Hairs lie back along the body and curl a little, neighbors in the same way
    vec2 curl = valueNoise2(t * (wool ? 0.9 : 0.45) + 7.0) - 0.5;
    vec2 lean = curl * (wool ? 1.5 : 0.9) + vec2(0.0, wool ? 0.0 : 0.45);
    vec2 foot = t - lean * layer * layer;
    vec2 p = foot * dense + 1.2 * valueNoise2(foot * 1.7 + 31.0);
    vec2 cell = floor(p);
    vec3 dice = random3(ivec2(cell) + 512);
    root = foot + (cell + 0.5 - p) / dense;
    tone = (0.72 + 0.46 * dice.z) * (0.84 + 0.32 * valueNoise(foot * 1.6 + 71.0));
    // Finer than a pixel only the share of the surface counts that hairs cover at this height
    float sharp = linearStep(0.75, 0.30, span * dense);
    float grown = mix(wool ? 0.75 : 0.55, 1.0, dice.z);
    float side = length(p - cell - 0.5 - (dice.xy - 0.5) * 0.45);
    // Tufts of different length break up the flat top
    float tuft = 0.60 + 0.55 * valueNoise(foot * (wool ? 0.75 : 0.9) + 3.0);
    float top = min(grown * tuft, 1.0);
    float slim = saturate(1.0 - layer / max(top, 0.01));
    float wide = (wool ? 0.62 : 0.50) * (wool ? sqrt(slim) : pow(slim, 0.7));
    float hit = step(side, wide);
    float cover = saturate(2.6 * wide * wide);
    return mix(cover, hit, sharp) > max(noise, 0.02);
}

#endif

#ifdef GEOMETRY

// Each run of the shader makes one layer, the outermost comes first and hides what lies below
#if FUR_LAYERS == 6
layout(triangles, invocations = 7) in;
#elif FUR_LAYERS == 9
layout(triangles, invocations = 10) in;
#elif FUR_LAYERS == 12
layout(triangles, invocations = 13) in;
#elif FUR_LAYERS == 16
layout(triangles, invocations = 17) in;
#else
layout(triangles, invocations = 25) in;
#endif
layout(triangle_strip, max_vertices = 3) out;

#endif
#elif defined GEOMETRY

layout(triangles) in;
layout(triangle_strip, max_vertices = 3) out;

#endif
