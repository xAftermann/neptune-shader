// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Brings the light of the scene into the range of a screen. Needs common and color.
// All curves take linear light where middle gray is 0.18 and return linear light from 0 to 1.

// S-curve on a logarithmic scale around middle gray. slope is the contrast in the middle,
// bend.x and bend.y tell how sharply the curve turns into black and into white.
vec3 filmCurve(vec3 color, float slope, vec2 bend) {
    const float low = 10.0;    // stops below middle gray that still count
    const float high = 6.5;    // and above it
    const float gray = 0.4587; // middle gray in gamma 2.2
    vec3 x = (clamp(log2(max(color, 1e-10) / 0.18), -low, high)) / (low + high) * slope;
    vec3 dark = x * pow(1.0 + pow(max(-x, 0.0) / gray, vec3(bend.x)), vec3(-1.0 / bend.x));
    vec3 bright = x * pow(1.0 + pow(max(x, 0.0) / (1.0 - gray), vec3(bend.y)), vec3(-1.0 / bend.y));
    vec3 y = gray + mix(dark, bright, greaterThan(x, vec3(0.0)));
    return pow(max(y, 0.0), vec3(2.2));
}

// Strong colors move towards white before the curve, so very bright light burns out instead of turning neon
vec3 agx(vec3 color) {
    const mat3 inset = mat3(0.86062, 0.06552, 0.04700,
                            0.09344, 0.85872, 0.07239,
                            0.04594, 0.07576, 0.88061);
    const mat3 outset = mat3(1.14476, -0.05635, -0.05635,
                             -0.08032, 1.12079, -0.08032,
                             -0.06444, -0.06444, 1.13667);
    color = filmCurve(inset * color, 2.75, vec2(2.6, 3.0));
    return max(outset * color, 0.0);
}

vec3 agxPunchy(vec3 color) {
    color = agx(color);
    color = pow(max(color, 0.0), vec3(1.16));
    return saturation(color, 1.25);
}

// Film look in the wide color space of the ACES working group
vec3 acesFilm(vec3 color) {
    const mat3 toWide = mat3(0.61310, 0.07019, 0.02062,
                             0.33952, 0.91635, 0.10957,
                             0.04738, 0.01345, 0.86981);
    const mat3 fromWide = mat3(1.70505, -0.13026, -0.02400,
                               -0.62179, 1.14080, -0.12897,
                               -0.08326, -0.01055, 1.15297);
    color = saturation(toWide * color, 0.96);
    color = filmCurve(color, 3.35, vec2(1.9, 2.3));
    return max(fromWide * color, 0.0);
}

// Leaves everything up to 0.76 alone and only rolls off what is brighter
vec3 neutral(vec3 color) {
    const float start = 0.76;
    const float pale = 0.15;
    // Takes back the 4 percent that every surface reflects
    float least = lowest(color);
    color -= least < 0.08 ? least - 6.25 * least * least : 0.04;
    float peak = highest(color);
    if (peak < start) {
        return max(color, 0.0);
    }
    float room = 1.0 - start;
    float rolled = 1.0 - room * room / (peak + room - start);
    color *= rolled / peak;
    return mix(vec3(rolled), color, 1.0 / (pale * (peak - rolled) + 1.0));
}

vec3 tonemap(vec3 color) {
#if TONEMAP == 1
    return agxPunchy(color);
#elif TONEMAP == 2
    return acesFilm(color);
#elif TONEMAP == 3
    return neutral(color);
#else
    return agx(color);
#endif
}

// Mood of the whole picture after the curve. The signature look is what the rest of the pack was made for,
// so it changes nothing. power is the contrast, dark and bright tint the two ends, strong is the saturation.
vec3 colorProfile(vec3 color) {
#if COLOR_PROFILE == 0
    return color;
#else
#if COLOR_PROFILE == 1
    const float power = 1.04;
    const vec3 dark = vec3(1.02, 1.00, 0.97);
    const vec3 bright = vec3(1.01, 1.00, 0.98);
    const float strong = 0.88;
#elif COLOR_PROFILE == 2
    const float power = 0.98;
    const vec3 dark = vec3(0.98, 1.00, 1.05);
    const vec3 bright = vec3(1.07, 1.01, 0.92);
    const float strong = 1.30;
#elif COLOR_PROFILE == 3
    const float power = 1.08;
    const vec3 dark = vec3(0.84, 0.97, 1.16);
    const vec3 bright = vec3(0.96, 1.00, 1.05);
    const float strong = 0.66;
#else
    const float power = 1.28;
    const vec3 dark = vec3(0.90, 0.98, 1.06);
    const vec3 bright = vec3(1.05, 0.99, 0.91);
    const float strong = 0.80;
#endif
    color = pow(max(color, 0.0), vec3(power));
    color *= mix(dark, bright, smoothstep(0.0, 0.55, luminance(color)));
    return saturate(saturation(color, strong));
#endif
}
