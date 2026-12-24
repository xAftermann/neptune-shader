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
    gl_Position = cornerQuad(gl_MultiTexCoord0.xy);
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
        // The shadow map already keeps the patterns out of covered places, the sky light also out of caves,
        // wrecks and the rooms of monuments that the map cannot tell apart
        float open = linearStep(0.45, 0.80, s.light.y);
        if (open > 0.0) {
            shadow.light *= mix(vec3(1.0), caustics(world.xz + light.xz * shadow.water, shadow.water, wide), open);
        }
    }
    return shadow;
#endif
}

#ifndef NETHER
// Sand, gravel and clay on the sea floor lie in small ripples that the current leaves behind
vec3 sandRipples(vec3 world, vec3 normal, float wide) {
    float fade = smoothstep(0.35, 0.08, wide);
    if (fade <= 0.0) {
        return normal;
    }
    const vec2 way = vec2(0.86, 0.51);
    float phase = dot(world.xz, way) * 3.4 + 2.6 * valueNoise(world.xz * 0.35);
    // Steeper on the side the current comes from
    float slope = sin(phase) + 0.35 * sin(2.0 * phase + 0.6);
    vec2 tilt = way * (0.10 * slope) + (valueNoise2(world.xz * 2.3) - 0.5) * 0.04;
    return normalize(normal + vec3(tilt.x, 0.0, tilt.y) * fade);
}

// Waves keep the lowest half block of a shore dark and shiny. The level is that of the sea or of the water the player was in
// last. Most blocks at this height stand far from any water, so the shadow map has to show some within a block around.
float tideMark(vec3 scene, vec3 world, Surface s) {
#if defined SHORELINE_FOAM && defined COLORED_SHADOWS && !defined END
    vec2 last = texelFetch(colortex7, lightTexel(7), 0).yz;
    float level = last.y > 0.0 && abs(world.y - last.x) < 1.0 ? last.x : 62.8888889;
    float gap = world.y - level;
    if (gap < -0.02 || gap > 0.60 || s.light.y < 0.2 || s.material > SOFT || dot(scene, scene) > 64.0 * 64.0) {
        return 0.0;
    }
    float band = smoothstep(0.55, 0.28, gap + 0.22 * (valueNoise(world.xz * 1.7) - 0.5));
    if (band <= 0.0) {
        return 0.0;
    }
    float wet = 0.0;
    for (int i = 0; i < 4; i++) {
        vec2 side = (i < 2 ? vec2(0.8, 0.0) : vec2(0.0, 0.8)) * ((i & 1) == 0 ? 1.0 : -1.0);
        vec3 clip = sceneToShadow(scene + vec3(side.x, -gap - 0.30, side.y));
        wet = max(wet, highest(abs(clip)) < 1.0 && quickShadow(clip).a > 0.05 ? 1.0 : 0.0);
    }
    return band * wet;
#else
    return 0.0;
#endif
}

// What only water does to plants and mobs: leaves glow emerald with the light behind them, wet skin and
// scales get a turquoise white rim with a faint shimmer of colors
vec3 sunkenTouch(Surface s, Material m, vec3 v, KeyLight key, Shadow shadow, vec3 world) {
    if (s.material == PLANT) {
        float through = 0.5 + 0.5 * saturate(-dot(s.flatNormal, key.direction));
        return key.color * shadow.light * m.albedo * vec3(0.20, 0.55, 0.38) * (0.6 * through * m.subsurface);
    }
    if (isBeing(s.material)) {
        float nv = saturate(dot(s.normal, v));
        float rim = pow5(1.0 - nv);
        vec3 shimmer = 0.5 + 0.5 * cos(TAU * (vec3(0.0, 0.33, 0.67) + 2.0 * nv));
        vec3 around = frameSky(world, s.normal).average * skyAccess(s.light.y) + 0.2 * key.color * shadow.light;
        return around * (vec3(0.70, 1.00, 0.98) + 0.25 * shimmer) * (0.45 * rim);
    }
    return vec3(0.0);
}
#endif

#if defined OVERWORLD && !defined MODDED
// A bolt lights the land for a moment like a hard, ice blue lamp. Wet ground mirrors it, soak made it smooth already.
// No shadow map knows the bolt, the open sky above a spot stands in for it.
vec3 boltLight(Surface s, Material m, vec3 v) {
    vec3 l = skyFlash.xyz;
    float nl = dot(s.normal, l);
    float open = sqr(skyAccess(s.light.y));
    if (nl <= 0.0 || open <= 0.0) {
        return vec3(0.0);
    }
    vec3 light = vec3(0.55, 0.74, 1.0) * (2.2 * skyFlash.w * flashHard * open);
    vec3 share = reflectedShare(max(dot(s.normal, v), 0.02), m.roughness);
    vec3 color = light * m.albedo * (nl * matte(m, share, nl));
    return color + min(light * highlight(m, share, s.normal, v, l, 0.02), vec3(200.0));
}
#endif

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
        float white = soak(s, m, world, wide);
#ifndef NETHER
        float tide = spot.lod ? 0.0 : tideMark(spot.scene, world, s);
        if (tide > 0.0) {
            addWater(m, 0.85 * tide, 0.0);
        }
#endif

        KeyLight key = frameKey();
        Shadow shadow = sunShadow(spot, s, m, key, world, wide, base.a, noise);
#ifndef NETHER
        bool wet = shadow.water > 0.3 && s.material != HAND;
        if (wet && m.porosity > 0.55 && s.flatNormal.y > 0.9 && !spot.lod) {
            s.normal = sandRipples(world, s.normal, wide);
        }
        if (wet && isBeing(s.material)) {
            // Wet bodies shine
            m.roughness *= 0.6;
            m.alpha = m.roughness * m.roughness;
        }
#endif
        vec3 lamps = lampColor(uv, spot.scene, s.flatNormal);
        lamps *= lampFalloff(s.light.x) * flameFlicker(world, lamps);
        // Portals and crying obsidian flicker, no other lamp has this violet
        float violet = saturate(1.6 * (min(lamps.r * 2.0, lamps.b) - 2.0 * lamps.g) / max(highest(lamps), 1e-5));
        lamps *= 1.0 + 0.35 * violet * (valueNoise(vec2(256.0 * 22.0 / 3600.0 * frameTimeCounter, 7.5)) - 0.5);
        color += shadeSurface(s, m, v, key, shadow, frameSky(world, s.normal), lamps, sharpOcclusion(spot, s));
#ifndef NETHER
        if (wet) {
            color += sunkenTouch(s, m, v, key, shadow, world);
        }
#endif
#if defined OVERWORLD && !defined MODDED
        if (skyFlash.w * flashHard > 0.001 && s.material != HAND) {
            color += boltLight(s, m, v);
        }
#endif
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
        bool snow = white > 0.6 || (s.material == SOFT && m.subsurface > 0.55);
        bool ice = s.material == SOLID && m.subsurface > 0.40 && m.subsurface < 0.50;
        if (SNOW_SPARKLE > 0.0 && (snow || ice) && dot(s.flatNormal, key.direction) > 0.0 && !spot.lod) {
            float spark = crystals(world, s.flatNormal, normalize(v + key.direction), wide);
            color += key.color * shadow.light * (spark * 5.0 * SNOW_SPARKLE * (1.0 - 0.8 * rainStrength));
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
