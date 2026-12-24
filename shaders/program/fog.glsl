// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Four small pictures in one buffer: fog, the sky panorama, the colors of the lamps and the light of the frame

#define FRESH_LIGHT
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/overworldsky.glsl"
#include "/lib/endsky.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#define WAKE_STEP
#include "/lib/wake.glsl"
#include "/lib/waterline.glsl"
#include "/lib/lens.glsl"
#include "/lib/volumetrics.glsl"
#include "/lib/forward.glsl"
#include "/lib/gbuffer.glsl"

#ifdef VERTEX

flat out float portal;
flat out float whole;
flat out vec3 mood;   // wet ground, focus, eyes used to the water
flat out vec3 dive;   // how far under water, just went through the surface, below it
flat out vec4 sea;    // water color
flat out float fallen; // snow on everything

// Moves a stored number towards its goal. All steps are multiples of grain, which half floats keep exactly,
// and an even pattern over the frames makes the small ones of a fast computer add up to the right speed.
float settle(float value, float goal, float amount, float grain, int seed) {
    float way = goal - value;
    float steps = floor(min(amount, abs(way)) / grain + fract(GOLDEN * float((frameCounter + seed) & 4095)));
    return value + sign(way) * steps * grain;
}

// Ground gets wet within 8 seconds and dries in 28. A jump inside of the same world changes nothing about that.
// Under water the eyes need about twelve seconds to see far. A breath of air takes three seconds to undo that, so the
// water does not change its thickness every time the head comes out for a moment.
vec3 nextMood(bool cut) {
    vec4 old = texelFetch(colortex7, lightTexel(11), 0);
    float time = min(frameTime, 0.1);
    bool known = old.w > 0.5 && !historyOld();
    float wet = known ? old.x : floor(rainStrength * 512.0) / 512.0;
    wet = saturate(settle(wet, rainStrength, time / (rainStrength > wet ? 8.0 : 28.0), 1.0 / 512.0, 53));
    float focus = 0.0;
#if DOF_MODE == 1
    // The closest of five points around the crosshair, as a power of two
    float away = 1000.0;
    for (int i = 0; i < 5; i++) {
        vec2 side = i == 0 ? vec2(0.0) : vec2(i < 3 ? 0.008 : 0.0, i < 3 ? 0.0 : 0.012) * ((i & 1) == 0 ? 1.0 : -1.0);
        ivec2 pixel = ivec2((0.5 + side) * viewSize);
        float depth = texelFetch(depthtex1, pixel, 0).r;
#ifdef DISTANT_HORIZONS
        float distant = texelFetch(dhDepthTex1, pixel, 0).r;
        away = depth >= 1.0 && distant < 1.0 ? min(away, linearDepthFar(distant)) : away;
#endif
        away = depth < 1.0 && !isHand(depth) ? min(away, linearDepth(depth)) : away;
    }
    float goal = log2(clamp(away, 0.3, 1000.0));
    float before = known && !cut ? old.y : goal;
    focus = settle(before, goal, abs(goal - before) * (1.0 - exp(-6.0 * time)), 1.0 / 128.0, 54);
#endif
    float used = 0.0;
#ifdef UNDERWATER_EYE_ADAPTATION
    if (known && !cut) {
        bool under = isEyeInWater == 1;
        used = saturate(settle(old.z, under ? 1.0 : 0.0, time / (under ? 12.0 : 3.0), 1.0 / 1024.0, 55));
    }
#endif
    return vec3(wet, focus, used);
}

// Snow needs a hundred seconds to cover the land and more than twice as long to melt
float nextSnow() {
    vec4 old = texelFetch(colortex7, lightTexel(14), 0);
    float goal = rainStrength * step(0.5, biomeSnow);
    if (old.w < 0.5 || historyOld()) {
        return floor(goal * 1024.0) / 1024.0;
    }
    float time = min(frameTime, 0.1);
    return saturate(settle(old.x, goal, time / (goal > old.x ? 100.0 : 240.0), 1.0 / 2048.0, 58));
}

// The game only says above or below. While the surface is close its real height takes over, and the number follows
// within a tenth of a second, so nothing that reads it can jump.
void nextDive(bool cut) {
    vec4 old = texelFetch(colortex7, lightTexel(12), 0);
    vec4 tint = texelFetch(colortex7, lightTexel(13), 0);
    float time = min(frameTime, 0.1);
    bool known = old.w > 0.5 && !cut;
    bool under = isEyeInWater == 1;
    float goal = waterline < 999.0 ? smoothstep(-0.12, 0.12, waterline) : under ? 1.0 : 0.0;
    dive = vec3(goal, 0.0, under ? 1.0 : 0.0);
    if (known) {
        dive.x = saturate(settle(old.x, goal, abs(goal - old.x) * (1.0 - exp(-10.0 * time)), 1.0 / 1024.0, 56));
        dive.y = (old.z > 0.5) != under ? 1.0 : saturate(settle(old.y, 0.0, time / 0.35, 1.0 / 512.0, 57));
    }
    known = known && tint.a > 0.5;
    sea = vec4(known ? tint.rgb : vec3(0.050, 0.181, 0.776), known || under ? 1.0 : 0.0);
    if (under) {
        vec3 now = gameTint();
        sea.rgb = known ? mix(tint.rgb, now, 1.0 - exp(-4.0 * time)) : now;
    }
}

void main() {
    gl_Position = vec4(gl_MultiTexCoord0.xy * 2.0 - 1.0, 0.0, 1.0);
    prepareForward();
    findWaterline();
    portal = insidePortal();
    bool cut = historyCut();
    whole = cut ? 0.0 : 1.0;
    mood = nextMood(cut);
    nextDive(cut);
    fallen = nextSnow();
#if INTERACTIVE_WATER_PHYSICS > 0
    prepareWake(cut);
#endif
}

#else

flat in float portal;
flat in float whole;
flat in vec3 mood;
flat in vec3 dive;
flat in vec4 sea;
flat in float fallen;

layout(location = 0) out vec4 result;

#if defined FOREST_LIGHT && defined OVERWORLD && !defined MODDED
// Shafts of sun between the leaves. The fog walks in long steps that fly past a gap in a crown, this walks the next
// blocks in short ones. Comes back as light in front of the pixel, brightest when the sun stands before the eye.
vec3 leafShafts(vec3 direction, float limit, KeyLight key, float noise) {
    float canopy = underCanopy() * (1.0 - rainStrength) * step(sunAngle, 0.5);
    if (canopy <= 0.01) {
        return vec3(0.0);
    }
    float reach = min(limit, 22.0);
    vec3 start = sceneToShadow(vec3(0.0));
    vec3 stride = sceneToShadow(direction * reach) - start;
    float lit = 0.0;
    const int count = 14;
    for (int i = 0; i < count; i++) {
        lit += luminance(quickShadow(start + stride * ((float(i) + noise) / float(count))).rgb);
    }
    // A ray through open air shows no shaft, only one that crosses shade and light. Without this the whole view
    // toward the sun would turn milky.
    float share = lit / float(count);
    float toward = sqr(sqr(saturate(0.5 + 0.5 * dot(direction, key.direction))));
    return key.color * (share * reach * smoothstep(0.95, 0.35, share) * (0.0014 + 0.0095 * toward) * canopy);
}
#endif

vec4 fogPicture(ivec2 low) {
    ivec2 pixel = fullPixel(low);
    bool water;
    Spot end = fogEnd(pixel, water);
    float noise = blueNoise(low, ditherFrame);
    sunken = startsSunken((vec2(pixel) + 0.5) * pixelSize);
    fogOpen = end.sky ? 1.0 : linearStep(0.0, 0.15, unpackSurface(texelFetch(colortex2, pixel, 0)).light.y);
    // The sky is not a place, its ray only has a direction
    vec3 scene = end.sky ? normalize(end.scene) * 2.0 * max(far, 256.0) : end.scene;
    vec4 fog = renderFog(scene, end.sky, frameKey(), frameSky(cameraPosition, vec3(0.0)), noise);
#if defined FOREST_LIGHT && defined OVERWORLD && !defined MODDED
    if (!sunken && isEyeInWater == 0) {
        fog.rgb += leafShafts(normalize(end.scene), end.sky ? 400.0 : end.away, frameKey(), noise);
    }
#endif
#ifndef NETHER
    if (sunken && !end.sky) {
        // Sea lanterns, conduits, magma and glow lichen light up the water around them, only the next blocks
        // before the lamp count
        Water water = waterAround();
        float level = unpackSurface(texelFetch(colortex2, pixel, 0)).light.x;
        vec3 lamp = lampColor((vec2(pixel) + 0.5) * pixelSize, end.scene, vec3(0.0)) * (lampFalloff(level) * lampPower);
        fog.rgb += lamp * water.glow * pathSum(water.loss, sunkenPath(min(end.away, 12.0))) * 2.5;
    }
#endif

    vec2 before = end.sky ? historyUvSky(normalize(end.scene)) : historyUv(end.scene);
    Spot solid = end;
    if (water) {
        solid = readSpot(pixel, false);
    }
    // At the water line both kinds of fog change places too fast for a memory, and right after a dive the old picture
    // still shows the fog of the air
    if (waterline > 999.0 && dive.y < 0.99 && remembered(solid, before)) {
        // A soft lookup would mix the fog of the sky into the edge of a block
        vec4 old = texelFetch(colortex7, ivec2(fogUv(before) * vec2(textureSize(colortex7, 0))), 0);
        fog = mix(old, fog, 0.14);
    }
    return fog;
}

// Soft sky for reflections. Nothing in it moves fast, so every frame only renews one pixel out of four.
vec4 skyPicture(ivec2 pixel) {
    if (whole > 0.5 && ((pixel.x + 2 * pixel.y + frameCounter) & 3) != 0 && texelFetch(colortex7, pixel, 0).a > 0.0) {
        return texelFetch(colortex7, pixel, 0);
    }
    vec2 size = vec2(textureSize(colortex7, 0));
    vec2 spot = (vec2(pixel) + 0.5) / size;
    vec3 direction = skyUvDirection(vec2(spot.x, (spot.y - 0.5) * 4.0));
    vec3 color = softSky(direction);
    float through = 1.0;
#if defined OVERWORLD && !defined MODDED
#ifdef VOLUMETRIC_CLOUDS
    vec3 clouds = softClouds(direction, cloudLight(sunVector));
    color = addClouds(color, vec3(0.0), direction, clouds);
    through = clouds.b;
#endif
#endif
    return vec4(min(color, vec3(200.0)), max(through, 0.001));
}

// Which lamps shine near a pixel? Color times weight, and the weight.
vec4 lampPicture(ivec2 pixel) {
    vec2 size = vec2(textureSize(colortex7, 0));
    vec2 uv = (vec2(pixel) + 0.5) / size;
    uv = vec2(uv.x * 2.0, (uv.y - 0.75) * 4.0);
    ivec2 full = min(ivec2(uv * viewSize), ivec2(viewSize) - 1);
    Spot spot = readSpot(full, false);
    if (spot.sky) {
        return vec4(0.0);
    }
    // Lamps change slowly, every frame renews half of the pixels
    vec2 before = historyUv(spot.scene);
    bool known = remembered(spot, before);
    if (known && ((pixel.x + pixel.y + frameCounter) & 1) != 0) {
        return textureLod(colortex7, glowUv(before), 0.0);
    }
    // A spiral that covers nine blocks around the point
    const int count = 24;
    vec2 noise = blueNoise2(pixel, frameCounter);
    vec2 reach = min(9.0 * 0.5 * vec2(gbufferProjection[0].x, gbufferProjection[1].y) / spot.away, vec2(0.6));
    vec4 sum = vec4(0.0);
    for (int i = 0; i < count; i++) {
        float part = (float(i) + noise.x) / float(count);
        float angle = TAU * (float(i) * GOLDEN + noise.y);
        vec2 place = uv + vec2(cos(angle), sin(angle)) * reach * part;
        if (place != saturate(place)) {
            continue;
        }
        ivec2 other = ivec2(place * viewSize);
        float emission = texelFetch(colortex3, other, 0).a;
        if (unpackSurface(texelFetch(colortex2, other, 0)).material == NETHER_PORTAL) {
            // It is not part of the solid world, but its light falls on it
            vec3 gap = readSpot(other, true).scene - spot.scene;
            float flicker = 0.7 + 0.6 * valueNoise(vec2(256.0 * 20.0 / 3600.0 * frameTimeCounter, 4.5));
            sum += vec4(lampHue(206), 1.0) * (1.2 * flicker * part / (1.0 + 0.12 * dot(gap, gap)));
        } else if (emission > 0.02 && emission < 0.998) {
            vec3 color = toLinear(texelFetch(colortex1, other, 0).rgb);
            vec3 gap = readSpot(other, false).scene - spot.scene;
            // The samples are denser in the middle, part takes that back
            float weight = emission * highest(color) * part / (1.0 + 0.12 * dot(gap, gap));
            sum += vec4(hueOf(color), 1.0) * weight;
        }
    }
    sum *= 40.0 / float(count);

    if (known) {
        sum = mix(textureLod(colortex7, glowUv(before), 0.0), sum, 0.10);
    }
    return sum;
}

// The pixels behind the light: lens, waves and the proof that this frame follows the last one
vec4 rememberBody(int index) {
    if (index == 11) {
        return vec4(mood, 1.0);
    }
    if (index == 14) {
        return vec4(fallen, 0.0, 0.0, 1.0);
    }
    if (index > 11) {
        return index == 12 ? vec4(dive, 1.0) : sea;
    }
    if (index < 8) {
        vec4 lens = rememberLens(index - 6, portal, waterline < 999.0, whole > 0.5);
#if INTERACTIVE_WATER_PHYSICS > 0
        lens.yz = index == 7 ? wakeWater.xy : lens.yz;
#endif
        return lens;
    }
#if INTERACTIVE_WATER_PHYSICS > 0
    return rememberWake(index);
#else
    return index == 8 ? vec4(0.0, 0.0, 0.0, float(frameCounter % 1001)) : vec4(0.0, whole, 0.0, 0.0);
#endif
}

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec2 size = vec2(textureSize(colortex7, 0));
    vec2 part = gl_FragCoord.xy / size;
    if (part.y < 0.5) {
#ifdef UPSCALE
        result = vec4(0.0, 0.0, 0.0, 1.0);
        if (all(lessThan(gl_FragCoord.xy, 0.5 * viewSize))) {
            result = fogPicture(pixel);
        }
#else
        result = fogPicture(pixel);
#endif
    } else if (part.y < 0.75) {
        result = skyPicture(pixel);
    } else if (part.x < 0.5) {
        result = lampPicture(pixel);
    } else {
        ivec2 index = pixel - lightTexel(0);
        bool inside = index.y == 0 && index.x >= 0 && index.x < 32;
        SkyLight sky = SkyLight(frameAverage, frameSlopeX, frameSlopeY, frameSlopeZ);
        result = vec4(0.0);
        if (inside && index.x < 6) {
            result = vec4(storeLight(frameKey(), sky, index.x), 1.0);
        } else if (inside && index.x < 15) {
            result = rememberBody(index.x);
#if defined OVERWORLD && !defined MODDED
        } else if (inside) {
            result = storeSky(index.x - 15);
#endif
        }
#if INTERACTIVE_WATER_PHYSICS == 2
        ivec2 cell = pixel - wakeCorner();
        if (all(greaterThanEqual(cell, ivec2(0))) && all(lessThan(cell, ivec2(wakeSide())))) {
            result = stepWake(cell);
        }
#endif
    }
    // One broken value would stay in the history forever
    if (any(isnan(result)) || any(isinf(result))) {
        result = vec4(0.0, 0.0, 0.0, 1.0);
    }
}

#endif
