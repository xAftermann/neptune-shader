// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// One step down the bloom: LEVEL is the new picture, half as large as the one before

#include "/lib/common.glsl"
#include "/lib/color.glsl"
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

vec3 source(vec2 spot) {
#if LEVEL == 1
    return textureLod(colortex5, spot, 0.0).rgb;
#elif LEVEL == 2 || LEVEL == 4 || LEVEL == 6
    return textureLod(colortex4, tileUv(spot, LEVEL - 1), 0.0).rgb;
#else
    return textureLod(colortex0, tileUv(spot, LEVEL - 1), 0.0).rgb;
#endif
}

void main() {
    // Every lookup lies between four pixels of the larger picture
    vec2 reach = 0.5 / tileSize(LEVEL);
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 5; i++) {
        vec2 offset = i == 4 ? vec2(0.0) : reach * (vec2(i & 1, i >> 1) * 2.0 - 1.0);
        vec3 color = source(uv + offset);
        float weight = i == 4 ? 4.0 : 1.0;
#if LEVEL == 1
        // A single bright pixel would flicker while the camera moves
        weight /= 1.0 + 0.25 * luminance(color);
#endif
        sum += vec4(color, 1.0) * weight;
    }
    result = vec4(sum.rgb / sum.a, 1.0);
}

#endif
