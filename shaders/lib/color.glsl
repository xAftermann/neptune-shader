// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Color conversions and color grading. Needs common.glsl.

float luminance(vec3 color) {
    return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

// Textures and colortex1 are sRGB, light is always linear
vec3 toLinear(vec3 color) {
    return mix(color / 12.92, pow((max(color, 0.0) + 0.055) / 1.055, vec3(2.4)), greaterThan(color, vec3(0.04045)));
}

vec3 toGamma(vec3 color) {
    color = max(color, 0.0);
    return mix(color * 12.92, 1.055 * pow(max(color, 0.0), vec3(1.0 / 2.4)) - 0.055, greaterThan(color, vec3(0.0031308)));
}

// Brightness in x, the two color axes in y and z
vec3 toYCoCg(vec3 color) {
    return vec3(dot(color, vec3(0.25, 0.5, 0.25)), dot(color, vec3(0.5, 0.0, -0.5)), dot(color, vec3(-0.25, 0.5, -0.25)));
}

vec3 fromYCoCg(vec3 color) {
    float base = color.x - color.z;
    return vec3(base + color.y, color.x + color.z, base - color.y);
}

// The same color with the strongest channel at 1
vec3 hueOf(vec3 color) {
    return color / max(highest(color), 1e-6);
}

// Color of a glowing body from 1000 to 30000 Kelvin, strongest channel at 1.
// The ratio of two wavelengths follows exp(1 / temperature), the rest was fitted to the CIE 1931 curves.
vec3 blackbody(float kelvin) {
    float t = 1000.0 / kelvin;
    float green = exp(0.4638 - t * (3.372 + 0.4558 * t));
    float blue = exp(1.2941 - t * (7.4643 + 6.2409 * t)) - 0.005;
    return hueOf(vec3(1.0, green, max(blue, 0.0)));
}

// Lower is warmer, 6500 changes nothing
vec3 whiteBalance(vec3 color, float kelvin) {
    vec3 scale = blackbody(kelvin) / blackbody(6500.0);
    return color * scale / luminance(scale);
}

vec3 saturation(vec3 color, float amount) {
    return max(mix(vec3(luminance(color)), color, amount), 0.0);
}

// Like saturation, but strong colors change less than pale ones
vec3 vibrance(vec3 color, float amount) {
    float strong = (highest(color) - lowest(color)) / max(highest(color), 1e-6);
    return saturation(color, 1.0 + (amount - 1.0) * (1.0 - strong));
}

// Turns around middle gray, 0.18 in linear light
vec3 contrast(vec3 color, float amount) {
    return 0.18 * pow(max(color, 0.0) / 0.18, vec3(amount));
}

// R11F_G11F_B10F has 64 steps per power of two and only 32 in blue. Noise from 0 to 1 hides the edges.
vec3 hideSteps(vec3 color, float noise) {
    return color * (1.0 + (noise - 0.5) * vec3(0.015625, 0.015625, 0.03125));
}
