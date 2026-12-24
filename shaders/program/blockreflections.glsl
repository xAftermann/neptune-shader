// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Sharp reflections on polished and wet blocks

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/forward.glsl"
#include "/lib/gbuffer.glsl"
#include "/lib/reflections.glsl"

#ifdef VERTEX

void main() {
    gl_Position = cornerQuad(gl_MultiTexCoord0.xy);
    prepareForward();
}

#else

layout(location = 0) out vec4 result;

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec2 uv = gl_FragCoord.xy * pixelSize;
    vec3 color = texelFetch(colortex0, pixel, 0).rgb;
    result = vec4(color, 1.0);

    Spot spot = readSpot(pixel, false);
    if (spot.sky) {
        return;
    }
    Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
    if (s.material == LAVA || s.material == UNLIT) {
        return;
    }
    vec3 world = spot.scene + cameraPosition;
    vec3 v = -normalize(spot.scene);
    Material m = readMaterial(texelFetch(colortex3, pixel, 0), toLinear(texelFetch(colortex1, pixel, 0).rgb));
    soak(s, m, world, pixelWidth(length(spot.scene), abs(dot(s.flatNormal, v))));
    float part = tracedShare(m.roughness);
    float nv = max(dot(s.normal, v), 0.02);
    vec3 mirror = mirrorShare(m.f0, reflectedShare(nv, m.roughness)) * part;
    if (highest(mirror) < 0.004) {
        return;
    }

    // Wide lobes lose their rarest directions, they would only make noise
    vec2 noise = blueNoise2(pixel, ditherFrame);
    vec3 facet = visibleFacet(s.normal, v, m.alpha, vec2(noise.x * 0.85, noise.y));
    vec3 ray = reflect(-v, facet);
    float under = dot(ray, s.flatNormal);
    ray = under < 0.01 ? normalize(ray + s.flatNormal * (0.02 - under)) : ray;

    // Away from the screen: sky where the sky light gets in, otherwise the average light of the place
    float access = skyAccess(s.light.y);
    SkyLight sky = frameSky(world, s.normal);
    vec3 rest = lampColor(uv, spot.scene, s.flatNormal) * (lampFalloff(s.light.x) * lampPower * 0.6) + minimumLight();
    vec3 around = mix(mirrorSky(ray), skyLight(sky, ray), smoothstep(0.15, 0.5, m.roughness)) * access + rest;
    if (s.material != HAND) {
        vec4 hit = traceScreen(spot.view, mat3(gbufferModelView) * ray, fract(noise.x + 0.37));
#ifdef WALL_BOX
        if (hit.w < 1.0) {
            vec4 wall = traceWalls(spot.scene + 0.02 * s.flatNormal, ray, uv);
            around = mix(around, wall.rgb, wall.a);
        }
#endif
        if (hit.w > 0.0) {
            vec3 found = min(texelFetch(colortex0, ivec2(hit.xy * viewSize), 0).rgb, vec3(60.0));
            around = mix(around, found, hit.w);
        }
    }
    // The occlusion of the light pass is not stored, the one of the game is close enough for a mirror
    mirror *= mirrorOcclusion(nv, s.occlusion, m.alpha) * (1.0 - borderFog(spot.scene));
    color += mirror * around;
    result = vec4(hideSteps(min(color, vec3(60000.0)), noise.y), 1.0);
}

#endif
