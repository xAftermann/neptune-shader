// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Water, stained glass, ice, slime, honey and the Nether portal.
// Absorption, refraction and reflections need the finished picture, composite1 adds them.
// This pass brings the waves, the sparkle of the sun and the colored layers.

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
#include "/lib/wake.glsl"
#include "/lib/materials.glsl"
#include "/lib/forward.glsl"
#include "/lib/portal.glsl"
#include "/lib/crystal.glsl"

#ifdef VERTEX

in vec2 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_tangent;

out vec2 uv;
out vec2 light;
out vec4 tint;
out vec3 scene;
flat out vec3 flatNormal;
flat out vec4 flatTangent;
flat out vec4 tile;
flat out vec4 finish;
flat out int material;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    tile = vec4(mc_midTexCoord, abs(uv - mc_midTexCoord));

    mat3 turn = mat3(gbufferModelViewInverse);
    flatNormal = normalize(turn * (gl_NormalMatrix * gl_Normal));
    flatTangent = vec4(turn * (gl_NormalMatrix * at_tangent.xyz), at_tangent.w);

    int block = int(max(mc_Entity.x, 0.0) + 0.5);
    material = materialOf(block);
    material = material < WATER ? TRANSLUCENT : material;
    finish = finishOf(block);

    scene = viewToScene((gl_ModelViewMatrix * gl_Vertex).xyz);
    if (material == WATER) {
        // Only the surface moves. Its vertices never lie on the border of a block, those of the walls and the bottom do.
        vec3 world = scene + cameraPosition;
        float part = fract(world.y + 0.005);
        if (part > 0.02) {
            scene.y += (waveOffset(world.xz).y + wakeLift(scene)) * smoothstep(0.0, 0.3, part);
        }
    }
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scene), 1.0);
    gl_Position.xy += taaOffset() * gl_Position.w;
    prepareForward();
}

#else

uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;

in vec2 uv;
in vec2 light;
in vec4 tint;
in vec3 scene;
flat in vec3 flatNormal;
flat in vec4 flatTangent;
flat in vec4 tile;
flat in vec4 finish;
flat in int material;

layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outSurface;

#if NETHER_PORTAL_STYLE == 0

// Next to the frame? Four rays along the portal, obsidian that covers their end stands right beside the pixel.
// noise makes them short or long, so the average of some frames fades out softly.
float portalEdge(vec3 normal, float noise) {
    vec3 side = abs(normal.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
    float edge = 0.0;
    for (int i = 0; i < 4; i++) {
        vec3 way = (i < 2 ? side : vec3(0.0, 1.0, 0.0)) * ((i & 1) == 0 ? 1.0 : -1.0);
        vec3 view = sceneToView(scene + way * (0.04 + 0.62 * noise));
        vec2 spot = viewToScreen(view).xy;
        if (view.z > -0.05 || spot != saturate(spot)) {
            continue;
        }
        float gap = -view.z - linearDepth(texelFetch(depthtex1, min(ivec2(spot * viewSize), ivec2(viewSize) - 1), 0).r);
        edge = gap > -0.02 && gap < 1.3 ? 1.0 : edge;
    }
    return edge;
}

#endif

void main() {
    float away = length(scene);
    vec3 v = -scene / away;
    vec3 world = scene + cameraPosition;
    bool turned = dot(flatNormal, v) < 0.0;
    vec3 face = turned ? -flatNormal : flatNormal;
    vec2 noise = blueNoise2(ivec2(gl_FragCoord.xy), ditherFrame);
    KeyLight key = frameKey();

    if (material == WATER) {
        float wide = pixelWidth(away, dot(face, v));
        bool below = face.y < -0.5;
        vec4 wave = waterNormal(world, face, below ? 0.5 : 1.0, wide);
        if (face.y > 0.5 && light.y > 0.9) {
            vec2 rings = rainRings(world.xz, wide);
            wave.xyz = normalize(wave.xyz + vec3(rings.x, 0.0, rings.y));
        }
        vec4 wake = abs(face.y) > 0.5 ? wakeAt(scene) : vec4(0.0);
        wave.xyz = normalize(wave.xyz - vec3(wake.y, 0.0, wake.z) * wave.y);
        // Far waves show the side that faces the eye
        float back = dot(wave.xyz, v);
        wave.xyz = back < 0.02 ? normalize(wave.xyz + v * (0.02 - back)) : wave.xyz;

        vec3 sparkle = vec3(0.0);
        if (dot(wave.xyz, key.direction) > 0.0 && !below) {
            Material film = Material(vec3(0.0), vec3(0.02), wave.w, wave.w * wave.w, 0.0, 0.0, 0.0);
            vec3 share = reflectedShare(max(dot(wave.xyz, v), 0.02), film.roughness);
            sparkle = min(key.color * highlight(film, share, wave.xyz, v, key.direction, keySize), vec3(400.0));
            if (highest(sparkle) > 0.002) {
                sparkle *= frameShadow(scene, face, key, false, light.y, noise).light;
            }
        }
        float foam = wakeFoam(world.xz, wake.w, wide);
        if (foam > 0.0) {
            // Fine bubbles are white and dull
            vec3 lit = key.color * (max(dot(wave.xyz, key.direction), 0.0) / PI) * frameShadow(scene, face, key, false, light.y, noise).light;
            lit += frameSky(world, wave.xyz).average * skyAccess(light.y) + frameLamps(light.x, world) + minimumLight();
#ifdef CRYSTAL_IRIDESCENCE
            // The skin of a bubble gets thinner towards the edge of the foam
            lit *= mix(vec3(1.0), 0.5 + thinFilm(max(dot(face, v), 0.0), 180.0 + 420.0 * foam), 0.40 * (1.0 - foam));
#endif
            sparkle = mix(sparkle, 0.80 * lit, foam);
        }
        // Without foam there is no cover, composite1 puts the water itself below the sparkle
        outColor = vec4(sparkle, foam);
        outSurface = packSurface(wave.xyz, faceCode(face), light, packWater(tint.rgb, noise), WATER);
        return;
    }

    vec4 color = texture(gtexture, uv) * tint;
    if (color.a < 0.004) {
        discard;
    }
#ifdef PARALLAX_ICE
    if (material == ICE) {
        float cracks = iceDepth(color.rgb, world, face, v, pixelWidth(away, dot(face, v)));
        color.a = mix(color.a, 1.0, 0.35 * cracks);
    }
#endif
    mat3 frame = surfaceFrame(flatNormal, flatTangent);
    if (material == NETHER_PORTAL) {
#if NETHER_PORTAL_STYLE == 0
        const float cover = 0.90;
        vec3 glow = netherRift(scene, face, portalEdge(face, noise.x));
        // Eyes that are used to the dark would only see a white area, most of that goes back
        float exposure = texelFetch(colortex5, ivec2(0), 0).a;
        glow *= 1.1 * clamp(pow(0.33 / max(exposure, 0.01), 0.75), 0.15, 1.2);
#else
        float cover = min(color.a, 0.70);
        vec3 glow = toLinear(color.rgb) * (0.8 + 3.0 * sqr(luminance(color.rgb))) * 2.0;
#endif
        outColor = vec4(glow * (EMISSION_STRENGTH * cover), cover);
        outSurface = packSurface(face, faceCode(face), light, 1.0, NETHER_PORTAL);
        return;
    }

    vec4 pack = vec4(0.0);
    vec4 bent = vec4(0.0, 0.0, 1.0, 1.0);
#ifdef LABPBR
#ifdef MC_SPECULAR_MAP
    pack = texture(specular, uv);
#endif
#ifdef MC_NORMAL_MAP
    bent = packNormal(texture(normals, uv));
#endif
#endif
    vec3 normal = frame * bent.xyz;
    normal = turned ? -normal : normal;

    vec3 base = toLinear(color.rgb);
    Material m = readMaterial(materialData(finish, vec4(0.0), color.rgb, pack), base);
    // The color of the glass is the light that comes through
    m.subsurface = max(m.subsurface, 0.5);
    vec3 f0 = m.f0;
    m.f0 = vec3(0.0);
    Surface s = Surface(normal, face, light, 1.0, material);
    Shadow shadow = frameShadow(scene, face, key, true, light.y, noise);
    // Thin panes, the thickness to the next wall says nothing about them
    shadow.thickness = 0.1;
    SkyLight sky = frameSky(world, normal);
    vec3 lamps = frameLamps(light.x, world);
    vec3 result = shadeSurface(s, m, v, key, shadow, sky, lamps, 1.0) * color.a;
    result += glowLight(base, m.emission) * color.a;

    // The shine lies on top and does not depend on how clear the glass is
    m.f0 = f0;
    vec3 share = reflectedShare(max(dot(normal, v), 0.02), m.roughness);
    if (highest(shadow.light) > 0.0) {
        result += min(key.color * highlight(m, share, normal, v, key.direction, keySize), vec3(400.0)) * shadow.light;
    }
    if (SNOW_SPARKLE > 0.0 && material == ICE && dot(face, key.direction) > 0.0) {
        float spark = crystals(world, face, normalize(v + key.direction), pixelWidth(away, dot(face, v)));
        result += key.color * shadow.light * (spark * 3.0 * SNOW_SPARKLE);
    }
#ifdef HANDHELD_LIGHT
    result += heldLight(s, m, scene, v) * color.a;
#endif
    outColor = vec4(result, color.a);
    outSurface = packSurface(normal, faceCode(face), light, 1.0, material);
}

#endif
