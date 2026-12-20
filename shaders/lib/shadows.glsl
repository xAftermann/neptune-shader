// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Shadow map with soft edges and colored light, contact shadows from the depth buffer. Needs common.glsl and packing.glsl.

struct Shadow {
    vec3 light;       // what is left of the direct light
    float thickness;  // blocks between the surface and whatever covers it, for leaves and snow
    float water;      // blocks of water on the way
};

#ifndef NETHER

// Part of the resolution that the edge of the map keeps. The rest goes to the surroundings of the player.
const float shadowFocus = 0.2 * sqrt(128.0 / shadowDistance);

// Squeezes the depth range, so mountains far above or below still cast shadows
const float shadowDepth = 0.25;

// Width of the soft edge per block of distance, and its largest radius in blocks
#ifdef END
const float softEdge = 0.06 * SHADOW_SOFTNESS;
const float softLimit = 1.2 * SHADOW_SOFTNESS;
#else
const float softEdge = 0.02 * SHADOW_SOFTNESS;
const float softLimit = 0.5 * SHADOW_SOFTNESS;
#endif

const int searchSamples = SHADOW_SAMPLES / 2 + 2;

// One step of the golden angle. Points on this spiral keep their distance from each other like a Poisson disk.
const mat2 goldenTurn = mat2(-0.73736888, 0.67549029, -0.67549029, -0.73736888);


//////////////////// Shadow space ////////////////////

float shadowStretch(vec2 clip) {
    return shadowFocus + (1.0 - shadowFocus) * squareLength(clip);
}

// For the shadow pass and for every lookup
vec3 distortShadow(vec3 clip) {
    return vec3(clip.xy / shadowStretch(clip.xy), clip.z * shadowDepth);
}

vec3 shadowScale() {
    return vec3(shadowProjection[0].x, shadowProjection[1].y, shadowProjection[2].z);
}

// Clip space before the distortion, straight lines stay straight in here
vec3 sceneToShadow(vec3 scene) {
    return shadowScale() * transform(shadowModelView, scene) + shadowProjection[3].xyz;
}


//////////////////// Lookups ////////////////////

// One sample for fog, particles and water. Light in rgb, blocks of water above the point in alpha.
vec4 quickShadow(vec3 clip) {
    vec3 spot = distortShadow(clip);
    if (highest(abs(spot)) > 1.0) {
        return vec4(1.0, 1.0, 1.0, 0.0);
    }
    spot = spot * 0.5 + 0.5;
    vec4 result = vec4(vec3(textureLod(shadowtex1, spot, 0.0)), 0.0);
#ifdef COLORED_SHADOWS
    ivec2 texel = ivec2(spot.xy * vec2(textureSize(shadowtex0, 0)));
    float above = spot.z - texelFetch(shadowtex0, texel, 0).r;
    vec4 caster = texelFetch(shadowcolor0, texel, 0);
    if (above > 0.0 && caster.a < 0.85) {
        result.rgb *= unpackTint(caster);
        result.a = caster.a < 0.55 ? above / (abs(shadowProjection[2].z) * shadowDepth * 0.5) : 0.0;
    }
#endif
    return result;
}

// Soft shadow of a solid surface.
// normal   of the block face, the normal map would bend the shadow
// nl       cosine between that normal and the light
// thin     light can come through from behind, fills in the thickness
// beyond   what to use where the shadow map ends, from the sky light of the game
// noise    two random values per pixel
Shadow softShadow(vec3 scene, vec3 normal, float nl, bool thin, float beyond, vec2 noise) {
    Shadow shadow = Shadow(vec3(nl > 0.0 ? beyond : 0.0), 0.4, 0.0);
    float fade = linearStep(0.8, 0.95, length(scene) / shadowDistance);
    if (fade >= 1.0 || (nl <= 0.0 && !thin)) {
        return shadow;
    }

    float resolution = float(textureSize(shadowtex0, 0).x);
    vec3 scale = shadowScale();
    vec3 axis = mat3(shadowModelView) * normal;
    vec3 center = sceneToShadow(scene);
    float stretch = shadowStretch(center.xy);

    // Size of a shadow texel at this distance in blocks. The point moves out of the surface by about that much,
    // more the flatter the light hits. That is enough against stripes and too little for a visible gap.
    float texel = 2.0 * shadowDistance / resolution * stretch * stretch / shadowFocus;
    center += scale * axis * texel * (0.3 + 1.3 * sqrt(max(1.0 - nl * nl, 0.0)));

    // The samples follow the plane of the surface, a wide soft edge would shade itself otherwise. They only follow it
    // towards the light, with the small step in depth this keeps dark lines out of the corners between two lit faces.
    float unit = abs(scale.z) * shadowDepth * 0.5;
    float depth = center.z * shadowDepth * 0.5 + 0.5 - 1.5 * texel * unit;
    vec2 slope = nl > 0.0 ? axis.xy / max(axis.z, 0.12) * unit : vec2(0.0);

    float angle = noise.x * TAU;
    vec2 turn = vec2(cos(angle), sin(angle));
    float radius = max(0.06 * SHADOW_SOFTNESS, texel);
    bool deep = false;

#ifdef PCSS
    const bool search = true;
#else
    bool search = thin;
#endif
    if (search) {
        // How far away is the thing that casts the shadow?
        float reach = max(softLimit, texel);
        float thickness = 0.0;
        float distances = 0.0;
        float close = 0.0;
        float hits = 0.0;
        for (int i = 0; i < searchSamples; i++) {
            // Most samples stay near the middle, small things would slip through otherwise
            float side = (float(i) + noise.y) / float(searchSamples);
            side *= side * reach;
            vec2 offset = turn * side;
            vec2 clip = center.xy + offset * scale.xy;
            ivec2 spot = ivec2((clip / shadowStretch(clip) * 0.5 + 0.5) * resolution);
            float above = (depth + min(dot(offset, slope), 0.0) - texelFetch(shadowtex0, spot, 0).r) / unit;
            if (above > 0.0) {
                thickness += above;
                hits += 1.0;
                // The light is a cone that gets wider with the distance, what lies outside of it covers nothing
                if (side < max(above * softEdge, texel)) {
                    distances += above;
                    close += 1.0;
                }
            }
            turn = goldenTurn * turn;
        }
        shadow.thickness = mix(thickness / float(searchSamples), shadow.thickness, fade);
#ifdef PCSS
        if (close < 0.5) {
            shadow.light = vec3(nl > 0.0 ? mix(1.0, beyond, fade) : 0.0);
            return shadow;
        }
        // The further away, the softer the edge
        radius = clamp(distances / close * softEdge, texel, reach);
#endif
        deep = hits > float(searchSamples) - 0.5;
    }
    if (nl <= 0.0) {
        return shadow;
    }

    // Far away the soft edge is only a few pixels wide and needs fewer samples
    float pixels = radius * gbufferProjection[1].y * 0.5 * viewHeight / max(length(scene), 0.1);
    int count = clamp(int(ceil(pixels)), min(4, SHADOW_SAMPLES), SHADOW_SAMPLES);

    vec3 light = vec3(0.0);
    // Only light that gets through counts for the depth of the water, blocked samples know nothing about it
    float water = 0.0;
    float passed = 0.0;
    for (int i = 0; i < count; i++) {
        vec2 offset = turn * sqrt((float(i) + noise.y) / float(count)) * radius;
        vec2 clip = center.xy + offset * scale.xy;
        vec3 spot = vec3(clip / shadowStretch(clip) * 0.5 + 0.5, depth + min(dot(offset, slope), 0.0));
        float open = textureLod(shadowtex1, spot, 0.0);
        vec3 tint = vec3(1.0);
#ifdef COLORED_SHADOWS
        if (open > 0.0) {
            ivec2 pixel = ivec2(spot.xy * resolution);
            float above = spot.z - texelFetch(shadowtex0, pixel, 0).r;
            if (above > 0.0) {
                vec4 caster = texelFetch(shadowcolor0, pixel, 0);
                // Solid casters are already in shadowtex1
                tint = caster.a < 0.85 ? unpackTint(caster) : tint;
                water += caster.a < 0.55 ? above * open : 0.0;
            }
        }
#endif
        light += open * tint;
        passed += open;
        turn = goldenTurn * turn;
        // Deep inside a shadow the first samples settle it
        if (i == 3 && deep && highest(light) <= 0.0) {
            break;
        }
    }
    shadow.light = mix(light / float(count), vec3(beyond), fade);
    shadow.water = water / (unit * max(passed, 0.001));
    return shadow;
}

#endif


//////////////////// Contact shadows ////////////////////

// Walks a short way towards the light through the depth buffer. Finds blades of grass, fences and stairs that are too
// small for the shadow map, and everything beyond its end. lod is true for terrain of Distant Horizons.
float contactShadow(vec3 view, vec3 light, float noise, bool lod) {
    const int steps = 10;
    float away = -view.z;
    // Behind the shadow map these are the only shadows, so they get longer
    float reach = 0.25 + away * mix(0.015, 0.05, linearStep(0.8, 1.0, away / shadowDistance));
    // Never walk behind the camera
    reach = light.z > 0.0 ? min(reach, 0.8 * away / light.z) : reach;

#ifdef DISTANT_HORIZONS
    vec3 start = lod ? viewToScreenFar(view) : viewToScreen(view);
    vec3 stride = ((lod ? viewToScreenFar(view + light * reach) : viewToScreen(view + light * reach)) - start) / float(steps);
#else
    vec3 start = viewToScreen(view);
    vec3 stride = (viewToScreen(view + light * reach) - start) / float(steps);
#endif

    for (int i = 0; i < steps; i++) {
        float way = float(i) + 0.3 + noise * 0.7;
        vec3 spot = start + stride * way;
        if (spot.xy != saturate(spot.xy)) {
            break;
        }
        ivec2 pixel = ivec2(spot.xy * viewSize);
#ifdef DISTANT_HORIZONS
        float depth = lod ? texelFetch(dhDepthTex1, pixel, 0).r : texelFetch(depthtex1, pixel, 0).r;
#else
        float depth = texelFetch(depthtex1, pixel, 0).r;
#endif
        if (depth < spot.z && (lod || !isHand(depth))) {
#ifdef DISTANT_HORIZONS
            float behind = lod ? linearDepthFar(spot.z) - linearDepthFar(depth) : linearDepth(spot.z) - linearDepth(depth);
#else
            float behind = linearDepth(spot.z) - linearDepth(depth);
#endif
            // Too close is the surface itself, too far is something in front that the light passes behind
            if (behind > away * 0.0015 && behind < reach * 0.7 + away * 0.002) {
                return linearStep(0.6, 1.0, way / float(steps));
            }
        }
    }
    return 1.0;
}
