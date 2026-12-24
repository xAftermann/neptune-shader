// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Sharpens the picture and sends it to the screen

/*
const int colortex0Format = R11F_G11F_B10F;
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA16;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA16F;

const bool colortex5Clear = false;
const bool colortex6Clear = false;
const bool colortex7Clear = false;

const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex1ClearColor = vec4(0.0, 0.0, 0.0, 1.0);
const vec4 colortex2ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex4ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
*/

#include "/lib/common.glsl"
#include "/lib/noise.glsl"

#ifdef VERTEX

void main() {
    gl_Position = vec4(gl_MultiTexCoord0.xy * 2.0 - 1.0, 0.0, 1.0);
}

#else

layout(location = 0) out vec4 result;

vec3 pictureAt(ivec2 pixel) {
    return texelFetch(colortex2, clamp(pixel, ivec2(0), ivec2(screenSize) - 1), 0).rgb;
}

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec3 color = pictureAt(pixel);
    if (SHARPENING > 0.0 && DEBUG_VIEW == 0) {
        vec3 up = pictureAt(pixel + ivec2(0, 1));
        vec3 down = pictureAt(pixel - ivec2(0, 1));
        vec3 right = pictureAt(pixel + ivec2(1, 0));
        vec3 left = pictureAt(pixel - ivec2(1, 0));
        vec3 low = min(min(up, down), min(right, left));
        vec3 high = max(max(up, down), max(right, left));
        // The strongest weight for the four neighbors that keeps every channel between black and white,
        // so bright edges never get a halo
        vec3 dark = low / (4.0 * max(high, vec3(0.002)));
        vec3 bright = (1.0 - high) / (4.0 * max(1.0 - low, vec3(0.002)));
        float most = lowest(min(dark, bright));
        // Lonely pixels are noise, they get less of it
        float middle = dot(color, vec3(0.25, 0.5, 0.25));
        float around = 0.25 * dot(up + down + right + left, vec3(0.25, 0.5, 0.25));
        float range = highest(max(high, color) - min(low, color)) + 0.004;
        float noisy = 1.0 - 0.5 * saturate(abs(around - middle) / range);
        float weight = -min(most, 0.1875) * SHARPENING * noisy;
        color = (color + (up + down + right + left) * weight) / (1.0 + 4.0 * weight);
    }
    // Blue noise hides the steps between the 256 brightness levels of the screen
    color += (blueNoise(pixel, ditherFrame) - 0.5) / 255.0;
    result = vec4(saturate(color), 1.0);
}

#endif
