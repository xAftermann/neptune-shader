// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// One step up the bloom: adds the wider glow of the smaller picture to LEVEL

#include "/lib/common.glsl"
#include "/lib/bloom.glsl"

#ifdef VERTEX

out vec2 uv;

void main() {
    uv = gl_MultiTexCoord0.xy;
    gl_Position = tileCover(uv, LEVEL);
}

#else

in vec2 uv;

layout(location = 0) out vec4 result;

// Odd levels read the smaller picture from colortex4 and end up in colortex0, only level 5 starts in colortex0
vec3 smaller(vec2 spot) {
#if LEVEL == 1 || LEVEL == 3
    return textureLod(colortex4, tileUv(spot, LEVEL + 1), 0.0).rgb;
#else
    return textureLod(colortex0, tileUv(spot, LEVEL + 1), 0.0).rgb;
#endif
}

vec3 same() {
#if LEVEL == 1 || LEVEL == 3 || LEVEL == 5
    return textureLod(colortex4, tileUv(uv, LEVEL), 0.0).rgb;
#else
    return textureLod(colortex0, tileUv(uv, LEVEL), 0.0).rgb;
#endif
}

void main() {
    // Ring of eight lookups, the diagonal ones count twice
    vec2 reach = 0.5 * min(BLOOM_RADIUS, 1.25) / tileSize(LEVEL + 1);
    vec3 sum = smaller(uv + vec2(2.0 * reach.x, 0.0)) + smaller(uv - vec2(2.0 * reach.x, 0.0));
    sum += smaller(uv + vec2(0.0, 2.0 * reach.y)) + smaller(uv - vec2(0.0, 2.0 * reach.y));
    sum += 2.0 * (smaller(uv + reach) + smaller(uv - reach));
    sum += 2.0 * (smaller(uv + vec2(reach.x, -reach.y)) + smaller(uv + vec2(-reach.x, reach.y)));
    const float wide = min(0.62 * BLOOM_RADIUS, 0.92);
    result = vec4(mix(same(), sum / 12.0, wide), 1.0);
}

#endif
