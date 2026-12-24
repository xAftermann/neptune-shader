// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Joins the last frames to one sharp picture without stairs on the edges, and adapts to the brightness like an eye.
// With RENDER_SCALE the frames are smaller than the screen. The jitter moves their pixels to other places every time, so
// each frame knows some pixels of the screen well and others hardly, and only counts where it knows them.

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/water.glsl"
#include "/lib/gbuffer.glsl"

#ifdef VERTEX

void main() {
    gl_Position = vec4(gl_MultiTexCoord0.xy * 2.0 - 1.0, 0.0, 1.0);
}

#else

layout(location = 0) out vec4 result;

// Very bright pixels get squeezed, otherwise one of them outvotes all of its neighbors
vec3 squeeze(vec3 color, float exposure) {
    color *= exposure;
    return toYCoCg(color / (1.0 + highest(color)));
}

vec3 release(vec3 color, float exposure) {
    color = max(fromYCoCg(color), 0.0);
    return color / (max(1.0 - highest(color), 0.0005) * exposure);
}

// Sharp filter for the old picture. Five soft lookups stand for the sixteen pixels of a Catmull-Rom curve,
// the four corners have almost no weight and are left out.
vec3 oldPicture(vec2 uv) {
    vec2 place = uv * screenSize;
    vec2 middle = floor(place - 0.5) + 0.5;
    vec2 f = place - middle;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
    vec2 w1 = 1.0 + f * f * (1.5 * f - 2.5);
    vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
    vec2 w3 = f * f * (0.5 * f - 0.5);
    vec2 w12 = w1 + w2;
    vec2 p0 = (middle - 1.0) * screenPixel;
    vec2 p3 = (middle + 2.0) * screenPixel;
    vec2 p12 = (middle + w2 / w12) * screenPixel;
    vec4 sum = vec4(textureLod(colortex5, p12, 0.0).rgb, 1.0) * (w12.x * w12.y);
    sum += vec4(textureLod(colortex5, vec2(p0.x, p12.y), 0.0).rgb, 1.0) * (w0.x * w12.y);
    sum += vec4(textureLod(colortex5, vec2(p3.x, p12.y), 0.0).rgb, 1.0) * (w3.x * w12.y);
    sum += vec4(textureLod(colortex5, vec2(p12.x, p0.y), 0.0).rgb, 1.0) * (w12.x * w0.y);
    sum += vec4(textureLod(colortex5, vec2(p12.x, p3.y), 0.0).rgb, 1.0) * (w12.x * w3.y);
    return max(sum.rgb / sum.a, 0.0);
}

// How much the picture should be brightened, worked out in a single pixel
float adapt(float before) {
#ifdef AUTO_EXPOSURE
    float sum = 0.0;
    float total = 0.0;
    vec2 move = r2(frameCounter & 1023);
    for (int y = 0; y < 12; y++) {
        for (int x = 0; x < 12; x++) {
            vec2 spot = (vec2(x, y) + move) / 12.0;
            vec2 side = spot - 0.5;
            float weight = exp(-5.0 * dot(side, side));
            float light = luminance(texelFetch(colortex0, ivec2(spot * viewSize), 0).rgb);
            // The sun or a lamp in the picture must not turn everything else black
            sum += clamp(log2(light + 1e-5), -10.0, 4.0) * weight;
            total += weight;
        }
    }
    float average = sum / total;
    // Nights and caves stay darker than the day, eyes never adapt completely
    float day = smoothstep(-6.6, -1.0, average);
#ifdef END
    // The ground is bright and the sky is black, the violet only stays deep with less light
    day *= 0.8;
#endif
    float target = log2(0.058 + 0.097 * day) - average;
    target = clamp(target, EXPOSURE_MIN, EXPOSURE_MAX);
#ifndef NETHER
    // Goes from one to the other with the height of the surface, a jump would make the picture pump at every stroke
    vec2 dive = texelFetch(colortex7, lightTexel(12), 0).xy;
    if (dive.x > 0.0) {
        // Bright shallows must not burn out, deep water and night dives stay readable. Night vision and the
        // conduit already lift the light, without a lower roof the blue would turn neon.
        float deep = 1.0 - day;
        float under = log2(0.050 + 0.080 * max(day, 0.35)) - average;
        under = clamp(under, max(EXPOSURE_MIN, -2.5), min(EXPOSURE_MAX, mix(2.0, 3.2, deep) - 1.4 * nightVision));
        target = mix(target, under, dive.x);
    }
#endif
    if (!(before > 0.0)) {
        return exp2(target);
    }
    float old = log2(clamp(before, 0.001, 1000.0));
    // Getting used to light takes less time than getting used to the dark
    float speed = (target < old ? 2.2 : 1.1) * EXPOSURE_SPEED;
#ifndef NETHER
    // The splash itself says nothing about the light on the other side
    speed *= 1.0 - 0.75 * dive.y;
#endif
    // Blindness and darkness take the light away, an eye that adapts would bring it back
    if (target > old) {
        speed *= 1.0 - saturate(4.0 * max(blindness, darknessFactor));
    }
    return exp2(mix(target, old, exp(-speed * min(frameTime, 0.25))));
#else
    return 0.18;
#endif
}

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec2 uv = gl_FragCoord.xy * screenPixel;
    bool first = pixel == ivec2(0);
    ivec2 border = ivec2(viewSize) - 1;
#ifdef UPSCALE
    // The same place in the small picture, without its jitter
    vec2 place = (uv + 0.5 * taaOffset()) * viewSize;
    pixel = clamp(ivec2(place), ivec2(0), border);
#endif
    // At another place the eyes start over as well, without that the first frames would be white or black
    float memory = historyCut() ? 0.0 : texelFetch(colortex5, ivec2(0), 0).a;
#ifdef UPSCALE
    vec3 now = textureLod(colortex0, clamp(place, vec2(0.5), viewSize - 0.5) * screenPixel, 0.0).rgb;
#else
    vec3 now = texelFetch(colortex0, pixel, 0).rgb;
#endif
    Spot solid = readSpot(pixel, false);
    // Pixel zero keeps the exposure instead of a distance
    float last = first ? adapt(memory) : solid.away;
    result = vec4(now, last);

#ifdef TAA
    if (memory > 0.0) {
        float exposure = clamp(memory, 0.001, 1000.0);
        // Range of the colors around the pixel, and the closest of the five depths: edges move with the thing in front
        vec3 sum = vec3(0.0);
        vec3 squares = vec3(0.0);
        vec3 low = vec3(1e6);
        vec3 high = vec3(-1e6);
        vec3 middle = vec3(0.0);
        ivec2 closest = pixel;
        float least = 1.0;
#ifdef UPSCALE
        float known = 0.0;
#endif
        for (int y = -1; y <= 1; y++) {
            for (int x = -1; x <= 1; x++) {
                ivec2 other = clamp(pixel + ivec2(x, y), ivec2(0), border);
                vec3 color = squeeze(texelFetch(colortex0, other, 0).rgb, exposure);
                sum += color;
                squares += color * color;
                low = min(low, color);
                high = max(high, color);
#ifdef UPSCALE
                // Counted in pixels of the screen
                vec2 gap = (vec2(pixel + ivec2(x, y)) + 0.5 - place) / renderShare;
                float weight = exp(-2.3 * dot(gap, gap));
                middle += color * weight;
                known += weight;
#else
                middle = x == 0 && y == 0 ? color : middle;
#endif
                float depth = texelFetch(depthtex0, other, 0).r;
                if (depth < least) {
                    least = depth;
                    closest = other;
                }
            }
        }
#ifdef UPSCALE
        middle /= known;
#endif
        Spot spot = readSpot(closest, true);
        vec2 before = spot.sky ? historyUvSky(normalize(spot.scene)) : historyUv(spot.scene);
        // The hand moves with the camera
        before = isHand(least) ? uv : before + uv - (vec2(closest) + 0.5) * pixelSize;

        if (before == saturate(before)) {
            vec3 average = sum / 9.0;
            vec3 spread = sqrt(max(squares / 9.0 - average * average, 0.0));
            float motion = length((before - uv) * screenSize);
            // Moving pictures allow less of the past
            spread *= mix(1.35, 0.95, saturate(motion * 0.5));
            vec3 boxLow = max(low, average - spread);
            vec3 boxHigh = min(high, average + spread);
            vec3 old = squeeze(oldPicture(before), exposure);

            // Pull the old color towards the average until it fits into the box
            vec3 center = 0.5 * (boxLow + boxHigh);
            vec3 room = 0.5 * (boxHigh - boxLow) + 1e-4;
            vec3 away = old - center;
            float outside = highest(abs(away) / room);
            old = outside > 1.0 ? center + away / outside : old;

#ifdef UPSCALE
            float share = mix(0.10, 0.20, saturate(motion * 0.2)) * min(known, 1.0);
#else
            float share = mix(0.065, 0.12, saturate(motion * 0.2));
#endif
            // Right after the eye went through the surface the old pictures show another world
            share = max(share, 0.55 * texelFetch(colortex7, lightTexel(12), 0).y);
#ifndef UPSCALE
            // Text does not tremble with the camera and needs no help, so it may not smear
            share = unpackSurface(texelFetch(colortex2, pixel, 0)).material == TEXT ? 0.5 : share;
#endif
            result.rgb = release(mix(old, middle, share), exposure);
        }
    }
#endif
    if (any(isnan(result)) || any(isinf(result))) {
        result = vec4(0.0, 0.0, 0.0, last);
    }
    result.rgb = min(result.rgb, vec3(60000.0));
}

#endif
