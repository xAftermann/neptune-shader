// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// The surfaces of living things: strands of fur, curls of wool, feathers, pores, rot, bone, chitin, moss and scales,
// and edges of the boxes that catch the light like rounded ones. Needs common and noise.
//
// In: the kind of the mob from entity.properties, the place on its own picture in texels, and the number of the single
// animal. The mod NeptuneAudio hides it in bits of the light that the game leaves empty, without the mod it is 0 and
// all animals of a kind look alike.
// Out: factors for the color, slopes for the normal, added smoothness.
// INVARIANT: every pattern lives in the texels of the texture, so it stays fixed on the body while the mob moves.
// INVARIANT: a pattern finer than a pixel fades out, nothing may flicker in the distance.

#if CREATURE_DETAIL > 0

const int KIND_NONE = 0;
const int KIND_FUR = 1;
const int KIND_WOOL = 2;
const int KIND_FEATHER = 3;
const int KIND_SKIN = 4;
const int KIND_ROT = 5;
const int KIND_BONE = 6;
const int KIND_CHITIN = 7;
const int KIND_MOSS = 8;
const int KIND_VOID = 9;
const int KIND_SCALE = 10;
const int KIND_PLAIN = 11;    // only the rounded edges

int creatureKind(int id) {
    switch (id) {
        case 870: case 871: case 872: case 873: case 874: case 875: case 876: case 877: case 878: case 879: case 880:
        case 860: return KIND_FUR;
        case 861: return KIND_WOOL;
        case 862: case 883: return KIND_FEATHER;
        case 803: case 863: case 881: case 882: return KIND_SKIN;
        case 836: case 864: return KIND_ROT;
        case 865: return KIND_BONE;
        case 866: return KIND_CHITIN;
        case 867: return KIND_MOSS;
        case 868: return KIND_VOID;
        case 840: return KIND_SCALE;
        case 833: case 842: case 843: case 844: return KIND_PLAIN;
        default: return KIND_NONE;
    }
    return KIND_NONE;
}

int kindMaterial(int kind, int material) {
    if (kind == KIND_FUR || kind == KIND_WOOL || kind == KIND_FEATHER || kind == KIND_CHITIN) {
        return FUR;
    }
    return kind == KIND_SKIN || kind == KIND_ROT ? SKIN : material;
}

#ifdef FRAGMENT

const float creatureStrength = CREATURE_DETAIL == 2 ? 1.0 : 0.55;

// 1 while a pattern with this many steps per texel still shows, span is the number of texels per pixel
float sharpEnough(float span, float steps) {
    return linearStep(1.1, 0.35, span * steps);
}

// Slope of the round cells of cellNoise, pointing away from their centers
vec2 domeSlope(vec2 p, float middle) {
    return (vec2(cellNoise(p + vec2(0.1, 0.0), 0.0).x, cellNoise(p + vec2(0.0, 0.1), 0.0).x) - middle) * 5.0;
}

// Scales or vanes that overlap like tiles, the place inside of one in xy
vec2 tilePlace(vec2 q) {
    q.x += 0.5 * mod(floor(q.y), 2.0);
    return fract(q) - 0.5;
}

// What sets one animal apart from the next of its kind, all of them 1 or 0 for an unknown one
struct Born {
    float thick;    // width of hairs, curls and feathers
    float reach;    // their length
    vec3 shade;     // tone of the whole coat
    float patches;  // darker or lighter blotches, the sign says which
    float bare;     // 1 when a spot never grew hair
};

Born bornAs(int one) {
    if (one <= 0) {
        return Born(1.0, 1.0, vec3(1.0), 0.0, 0.0);
    }
    vec3 a = random3(ivec2(one, 71));
    vec3 b = random3(ivec2(one, 977));
    vec3 warmth = mix(vec3(0.95, 0.99, 1.04), vec3(1.10, 0.98, 0.86), b.x);
    float blotch = b.y > 0.45 ? (b.z - 0.5) * 1.2 : 0.0;
    return Born(mix(0.62, 1.75, a.x), mix(0.50, 2.30, a.y), warmth * mix(0.70, 1.28, a.z), blotch,
                step(0.75, random(ivec2(one, 4421))));
}

// No two animals have their hairs in the same places
vec2 ownPlace(int one, vec2 t) {
    return t + (one > 0 ? floor(random3(ivec2(one, 13)).xy * 64.0) : vec2(0.0));
}

// Coat of its own: tone, blotches, and on some a spot that stayed bare from birth. t is ownPlace. Returns how bare it is.
float ownCoat(int kind, Born born, vec2 t, float body, inout vec3 color) {
    float blotch = born.patches != 0.0 ? smoothstep(0.52, 0.74, valueNoise(t * 0.27 + 5.0)) : 0.0;
    // Blotches in white wool look like dirt, they stay faint there
    float strength = kind == KIND_WOOL ? 0.40 : 1.0;
    color *= mix(vec3(1.0), born.shade * (1.0 + born.patches * strength * blotch), body);
    if (born.bare <= 0.0) {
        return 0.0;
    }
    float spot = valueNoise(t * 0.62 + 19.0);
    return body * (0.08 * smoothstep(0.66, 0.78, spot) + 0.66 * smoothstep(0.80, 0.90, spot));
}

// The same for a single hair of fur.glsl, which needs no painted ones
float hairColor(int kind, int one, Born born, vec2 t, inout vec3 color) {
    vec3 before = color;
    float light = luminance(color);
    kind = kind == KIND_WOOL && color.r - color.b > 0.12 && light < 0.72 ? KIND_FUR : kind;
    float bare = ownCoat(kind, born, ownPlace(one, t), smoothstep(0.07, 0.16, light), color);
    color = saturate(mix(before, color, creatureStrength));
    return bare;
}

// color is sRGB, t in texels, span texels per pixel
// painted is less than 1 where real hair of fur.glsl stands on top. Returns how bare the spot is.
float creatureSurface(int kind, int one, Born born, vec2 t, float span, float painted, inout vec3 color, inout vec2 slope,
        inout float gloss) {
    const float power = creatureStrength;
    vec3 before = color;
    float naked = 0.0;
    vec2 bend = vec2(0.0);
    t = ownPlace(one, t);
    // Eyes and noses stay as they are born
    float body = smoothstep(0.07, 0.16, luminance(color));
    if (kind == KIND_WOOL && color.r - color.b > 0.12 && luminance(color) < 0.72) {
        // The bare face of a sheep
        kind = KIND_FUR;
    }
    bool hairy = kind == KIND_FUR || kind == KIND_WOOL || kind == KIND_FEATHER;
    if (kind == KIND_FUR) {
        // Thin strands that lean and curl a little differently from place to place, no rows that could look knitted
        float fade = sharpEnough(span, 4.0 / born.thick) * painted;
        vec2 p = t * vec2(6.0 / born.thick, 1.9 / born.reach);
        p.x += 1.1 * valueNoise(t * 1.3) + 0.22 * p.y;
        float hair = valueNoise(p);
        float under = valueNoise(p * vec2(0.63, 1.7) + vec2(13.0, 37.0));
        color *= 1.0 + fade * (0.30 * (smoothstep(0.25, 0.80, hair) - 0.5) + 0.20 * (under - 0.5));
        // Tufts, seen even when the single hair is gone
        color *= 1.0 + 0.14 * (valueNoise(t * vec2(1.3, 0.8) + 9.0) - 0.5);
        bend = vec2(hair - valueNoise(p + vec2(0.45, 0.0)), 0.5 * (hair - under)) * (0.9 * fade);
    } else if (kind == KIND_WOOL) {
        // Soft tufts of two sizes, no hard borders between them
        float fade = sharpEnough(span, 2.2 / born.thick) * painted;
        vec2 p = t * (1.6 / born.thick) + 0.7 * valueNoise2(t * 1.1);
        float puff = 0.65 * valueNoise(p) + 0.35 * valueNoise(p * 2.3 + 7.0);
        float right = 0.65 * valueNoise(p + vec2(0.35, 0.0)) + 0.35 * valueNoise(p * 2.3 + vec2(7.8, 7.0));
        float below = 0.65 * valueNoise(p + vec2(0.0, 0.35)) + 0.35 * valueNoise(p * 2.3 + vec2(7.0, 7.8));
        color *= mix(1.0, 0.82 + 0.34 * puff, fade);
        bend = vec2(puff - right, puff - below) * (1.5 * fade);
    } else if (kind == KIND_FEATHER) {
        float fade = sharpEnough(span, 2.4 / born.thick);
        vec2 f = tilePlace(t * vec2(1.6 / born.thick, 2.4 / born.reach));
        color *= mix(1.0, 1.03 - 0.15 * smoothstep(0.28, 0.55, length(f * vec2(1.0, 0.8))), fade);
        bend = f * (0.6 * fade);
    } else if (kind == KIND_SKIN) {
        float fade = sharpEnough(span, 4.0);
        float pore = valueNoise(t * 4.0);
        float flush = smoothstep(0.45, 0.85, valueNoise(t * 0.6 + 17.0));
        color *= mix(vec3(1.0), vec3(1.025, 0.965, 0.955), flush);
        color *= 1.0 + 0.07 * fade * (pore - 0.5) + 0.04 * (valueNoise(t * 1.3 + 5.0) - 0.5);
        bend = fade * 0.4 * (vec2(valueNoise(t * 4.0 + vec2(0.3, 0.0)), valueNoise(t * 4.0 + vec2(0.0, 0.3))) - pore);
        gloss += 0.08 * valueNoise(t * 1.1) * power;
    } else if (kind == KIND_ROT) {
        float blotch = 0.65 * valueNoise(t * 0.6) + 0.35 * valueNoise(t * 1.7 + 5.0);
        color *= mix(vec3(1.0), vec3(0.66, 0.76, 0.50), smoothstep(0.50, 0.72, blotch));
        float sore = smoothstep(0.66, 0.80, valueNoise(t * 1.1 + 43.0));
        color = mix(color, vec3(0.34, 0.07, 0.06) * (0.55 + highest(color)), 0.55 * sore);
        bend = sharpEnough(span, 2.5) * 0.9 * (valueNoise2(t * 2.5) - 0.5);
        gloss += 0.40 * sore * power;
    } else if (kind == KIND_BONE) {
        color *= 1.0 + 0.13 * (valueNoise(t * vec2(4.0, 0.7)) - 0.5) * sharpEnough(span, 4.0);
        color *= mix(vec3(1.0), vec3(1.02, 0.99, 0.90), smoothstep(0.4, 0.8, valueNoise(t * 0.5)));
        vec2 cell = cellNoise(t * 0.9, 0.0);
        float crack = smoothstep(0.09, 0.01, cell.y - cell.x) * smoothstep(0.50, 0.70, valueNoise(t * 0.6 + 3.0));
        color *= 1.0 - 0.45 * crack * sharpEnough(span, 2.0);
        bend = sharpEnough(span, 2.0) * 0.5 * (valueNoise2(t * 2.0) - 0.5);
    } else if (kind == KIND_CHITIN) {
        float fade = sharpEnough(span, 2.4);
        vec2 p = t * 2.0;
        vec2 cell = cellNoise(p, 0.0);
        color *= mix(1.0, 1.09 - 0.20 * cell.x, fade);
        color *= 1.0 + 0.28 * fade * (valueNoise(t * vec2(7.0, 1.8)) - 0.5);
        bend = fade > 0.0 ? domeSlope(p, cell.x) * (0.28 * fade) : bend;
        gloss += 0.10 * power;
    } else if (kind == KIND_MOSS) {
        float fade = sharpEnough(span, 2.0);
        vec2 p = t * 1.3 + 0.6 * valueNoise2(t * 1.1);
        vec2 cell = cellNoise(p, 0.0);
        color *= mix(vec3(0.82, 0.92, 0.72), vec3(1.12, 1.08, 0.82), smoothstep(0.25, 0.75, valueNoise(p * 0.9 + 11.0)));
        color *= mix(1.0, 0.72 + 0.40 * smoothstep(0.0, 0.40, cell.y - cell.x), fade);
        bend = fade > 0.0 ? domeSlope(p, cell.x) * (0.5 * fade) : bend;
    } else if (kind == KIND_VOID) {
        // Faint violet clouds that move under the skin, they only show where light falls
        float time = frameTimeCounter * 256.0 / 3600.0;
        float swirl = valueNoise(vec3(t * 0.40, 5.0 * time)) * valueNoise(vec3(t * 0.95 + 8.0, 9.0 * time));
        color += vec3(0.16, 0.03, 0.28) * smoothstep(0.22, 0.55, swirl);
        gloss += 0.12 * power;
    } else if (kind == KIND_SCALE) {
        float fade = sharpEnough(span, 2.2);
        vec2 f = tilePlace(t * 2.2);
        float rim = smoothstep(0.26, 0.55, length(f - vec2(0.0, 0.1)));
        color *= mix(1.0, 1.10 - 0.28 * rim, fade);
        bend = (f - vec2(0.0, 0.1)) * (1.4 * fade);
    }
    if (hairy) {
        float bare = ownCoat(kind, born, t, body, color);
        naked = bare;
        if (bare > 0.0) {
            float pale = smoothstep(0.15, 0.60, luminance(before));
            vec3 skin = mix(vec3(0.38, 0.25, 0.23), vec3(0.78, 0.58, 0.52), pale) * (0.90 + 0.20 * valueNoise(t * 3.0));
            color = mix(color, skin, 0.85 * bare);
            bend *= 1.0 - bare;
            gloss += 0.20 * bare * power;
        }
    } else if (one > 0 && (kind == KIND_SKIN || kind == KIND_ROT)) {
        // Freckles and a skin tone of their own
        color *= mix(vec3(1.0), mix(vec3(1.0), born.shade, 0.55), body);
        float freckle = born.patches != 0.0 ? smoothstep(0.70, 0.80, valueNoise(t * 1.3 + 57.0)) : 0.0;
        color *= 1.0 - 0.16 * freckle * body;
    } else if (one > 0) {
        color *= mix(vec3(1.0), mix(vec3(1.0), born.shade, 0.45), body);
    }
    color = saturate(mix(before, color, power));
    slope += bend * power;
    return naked;
}

// Toward each edge of a face the normal leans outward, the box looks rounded and its rim catches the light.
// tile is the middle and half of the size of the face on the texture, size that of the whole texture.
vec2 roundEdges(vec2 uv, vec4 tile, vec2 size) {
    vec2 reach = tile.zw * size;
    if (min(reach.x, reach.y) < 0.75) {
        return vec2(0.0);
    }
    vec2 from = (uv - tile.xy) * size;
    vec2 width = min(vec2(1.5), reach * 0.7);
    vec2 near = saturate(1.0 - (reach - abs(from)) / width);
    return sign(from) * near * near * (1.15 * creatureStrength);
}

#endif
#endif
