// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Lights the solid world and draws the sky behind it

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
#include "/lib/forward.glsl"
#include "/lib/gbuffer.glsl"
#include "/lib/bouncedlight.glsl"

#ifdef VERTEX

void main() {
    gl_Position = vec4(gl_MultiTexCoord0.xy * 2.0 - 1.0, 0.0, 1.0);
    prepareForward();
}

#else

layout(location = 0) out vec4 result;

// Clouds from the half resolution picture. sky tells which of the two kinds of pixels is needed.
vec3 sharpClouds(bool sky) {
    vec3 empty = vec3(0.0, 0.0, 1.0);
#if defined OVERWORLD && !defined MODDED
#ifdef VOLUMETRIC_CLOUDS
    vec2 place = gl_FragCoord.xy * 0.5 - 0.5;
    ivec2 corner = ivec2(floor(place));
    vec2 part = place - vec2(corner);
    ivec2 last = ivec2(viewSize * 0.5) - 1;
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        ivec2 side = ivec2(i & 1, i >> 1);
        vec3 cloud = texelFetch(colortex6, clamp(corner + side, ivec2(0), last), 0).rgb;
        bool open = cloud.b < 1.5;
        vec2 share = mix(1.0 - part, part, vec2(side));
        sum += open == sky ? vec4(cloud - vec3(0.0, 0.0, open ? 0.0 : 2.0), 1.0) * (share.x * share.y) : vec4(0.0);
    }
    return sum.a > 0.01 ? sum.rgb / sum.a : empty;
#endif
#endif
    return empty;
}

// Occlusion from the half resolution picture, only from pixels on the same surface
float sharpOcclusion(Spot spot, Surface s) {
#ifdef GTAO
    vec2 place = gl_FragCoord.xy * 0.5 - 0.5;
    ivec2 corner = ivec2(floor(place));
    vec2 part = place - vec2(corner);
    ivec2 last = ivec2(viewSize * 0.5) - 1;
    vec4 four;
    for (int i = 0; i < 4; i++) {
        four[i] = texelFetch(colortex6, clamp(corner + ivec2(i & 1, i >> 1), ivec2(0), last), 0).a;
    }
    // Four times the same value, then it does not matter which surface they are from
    if (max(max(four.x, four.y), max(four.z, four.w)) - min(min(four.x, four.y), min(four.z, four.w)) < 0.02) {
        float open = mix(mix(four.x, four.y, part.x), mix(four.z, four.w, part.x), part.y);
        return pow(saturate(open), GTAO_STRENGTH) * mix(1.0, s.occlusion, 0.35);
    }
    vec2 sum = vec2(0.0);
    for (int i = 0; i < 4; i++) {
        ivec2 side = ivec2(i & 1, i >> 1);
        ivec2 low = clamp(corner + side, ivec2(0), last);
        ivec2 pixel = fullPixel(low);
        Spot other = readSpot(pixel, false);
        vec3 normal = unpackSurface(texelFetch(colortex2, pixel, 0)).flatNormal;
        float gap = abs(dot(other.scene - spot.scene, s.flatNormal)) / (0.02 + 0.004 * spot.away);
        float alike = exp(-gap * gap) * sqr(sqr(saturate(dot(normal, s.flatNormal)))) + 1e-5;
        vec2 share = mix(1.0 - part, part, vec2(side)) + 0.02;
        sum += vec2(four[i], 1.0) * (alike * share.x * share.y);
    }
    // The game darkens corners as well, a part of it is left for creases that are too small for this one
    float open = pow(saturate(sum.x / sum.y), GTAO_STRENGTH);
    return open * mix(1.0, s.occlusion, 0.35);
#else
    return s.occlusion;
#endif
}

Shadow sunShadow(Spot spot, Surface s, Material m, KeyLight key, vec3 world, float wide, float openness, vec2 noise) {
#ifdef NETHER
    return Shadow(vec3(0.0), 0.4, 0.0);
#else
    // The hand floats inside of the player, whose own shadow would cover it
    if (s.material == HAND) {
        return Shadow(quickShadow(sceneToShadow(spot.scene + key.direction * 1.2)).rgb * cloudShadow(world, key.direction), 0.4, 0.0);
    }
    float nl = dot(s.flatNormal, key.direction);
    Shadow shadow = softShadow(spot.scene, s.flatNormal, nl, m.subsurface > 0.0, sunAccess(s.light.y), noise);
    // Nothing below changes a surface that gets no light at all
    if (highest(shadow.light) <= 0.0 && m.subsurface <= 0.0) {
        return shadow;
    }
    float clouds = cloudShadow(world, key.direction) * caveGuard(s.light.y);
    shadow.light *= clouds;
    // A cloud stops the light from behind as well
    shadow.thickness += 4.0 * (1.0 - clouds);
    shadow.light *= s.material < ENTITY ? openness : 1.0;
#ifdef CONTACT_SHADOWS
    if (nl > 0.0 && highest(shadow.light) > 0.0) {
        shadow.light *= contactShadow(spot.view, normalize(shadowLightPosition), noise.x, spot.lod);
    }
#endif
    if (shadow.water > 0.05 && highest(shadow.light) > 0.0) {
        vec3 light = sunkenLight(key.direction);
        shadow.light *= waterClear(plainWater(), shadow.water);
        shadow.light *= caustics(world.xz + light.xz * shadow.water, shadow.water, wide);
    }
    return shadow;
#endif
}

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec2 uv = gl_FragCoord.xy * pixelSize;
    vec2 noise = blueNoise2(pixel, ditherFrame);
    Spot spot = readSpot(pixel, false);
    vec3 direction = normalize(spot.scene);
    vec3 glow = texelFetch(colortex0, pixel, 0).rgb;

    if (spot.sky) {
#ifdef MODDED
        // The sky of the other mod is already in there, black means that it draws none
        result = vec4(highest(glow) > 0.0 ? glow : renderSky(direction, vec4(0.0, 0.0, 1.0, 0.0), noise), 1.0);
#else
        result = vec4(renderSky(direction, vec4(sharpClouds(true), 0.0), noise) + glow, 1.0);
#endif
        return;
    }

    Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
    vec3 color = glow;
    if (s.material != LAVA && s.material != UNLIT) {
        vec4 base = texelFetch(colortex1, pixel, 0);
        vec3 world = spot.scene + cameraPosition;
        vec3 v = -direction;
        float wide = pixelWidth(length(spot.scene), abs(dot(s.flatNormal, v)));
        Material m = readMaterial(texelFetch(colortex3, pixel, 0), toLinear(base.rgb));
        soak(s, m, world, wide);

        KeyLight key = frameKey();
        Shadow shadow = sunShadow(spot, s, m, key, world, wide, base.a, noise);
        vec3 lamps = lampColor(uv);
        lamps *= lampFalloff(s.light.x) * flameFlicker(world, lamps);
        // Portals and crying obsidian flicker, no other lamp has this violet
        float violet = saturate(1.6 * (min(lamps.r * 2.0, lamps.b) - 2.0 * lamps.g) / max(highest(lamps), 1e-5));
        lamps *= 1.0 + 0.35 * violet * (valueNoise(vec2(256.0 * 22.0 / 3600.0 * frameTimeCounter, 7.5)) - 0.5);
        color += shadeSurface(s, m, v, key, shadow, frameSky(world, s.normal), lamps, sharpOcclusion(spot, s));
        if (m.emission > 0.0) {
            color += glowLight(m.albedo, m.emission) * flameFlicker(world, m.albedo);
        }
#ifdef SSGI
        if (s.material != HAND) {
            color += m.albedo * sharpBounce(spot, s, noise.x);
        }
#endif
#ifndef NETHER
        // Snow and solid ice, told apart by the light that they let through
        bool snow = s.material == SOFT && m.subsurface > 0.55;
        bool ice = s.material == SOLID && m.subsurface > 0.40 && m.subsurface < 0.50;
        if (SNOW_SPARKLE > 0.0 && (snow || ice) && dot(s.flatNormal, key.direction) > 0.0 && !spot.lod) {
            float spark = crystals(world, s.flatNormal, normalize(v + key.direction), wide);
            color += key.color * shadow.light * (spark * 5.0 * SNOW_SPARKLE);
        }
#endif
#ifdef HANDHELD_LIGHT
        color += heldLight(s, m, spot.scene, v);
#endif
#ifdef END
        if (!spot.lod && s.material != HAND) {
            color += key.color * (m.albedo + 0.04) * (2.0 * rimLight(uv, spot.view, normalize(shadowLightPosition)));
        }
#endif
    }

#if defined OVERWORLD && !defined MODDED
    // Clouds in front of a mountain, or below the camera
    vec3 clouds = sharpClouds(false);
    if (clouds.b < 0.999) {
        color = color * clouds.b + clouds.r * cloudSun + clouds.g * cloudSky;
    }
#endif
    float edge = borderFog(spot.scene);
    if (edge > 0.0) {
        color = mix(color, renderSky(direction, vec4(sharpClouds(true), 0.0), noise), edge);
    }
    result = vec4(hideSteps(clamp(color, 0.0, 60000.0), noise.y), 1.0);
}

#endif
