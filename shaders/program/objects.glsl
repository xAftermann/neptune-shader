// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Mobs, dropped items, chests, signs and the hand.
// One of ENTITIES, BLOCK or HELD is set. SEETHROUGH marks the programs for see-through layers,
// FORWARD the ones that are drawn after the solid blocks and have to light themselves.

#if defined SEETHROUGH && (defined HELD || (defined IS_IRIS && MC_VERSION >= 11800))
#define FORWARD
#endif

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
#include "/lib/materials.glsl"
#ifdef FORWARD
#include "/lib/forward.glsl"
#endif

uniform int entityId;
uniform int blockEntityId;
#ifdef IS_IRIS
uniform int currentRenderedItemId;
#endif

#ifdef VERTEX

// Glint and eyes are drawn again at exactly the same depth
invariant gl_Position;

in vec2 mc_midTexCoord;
in vec4 at_tangent;

out vec2 uv;
out vec2 light;
out vec4 tint;
out vec3 scene;
out vec3 flatNormal;
flat out vec4 flatTangent;
flat out vec4 tile;
flat out vec4 finish;
flat out vec4 glowing;
flat out vec3 lamp;
flat out int material;
flat out int item;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    tile = vec4(mc_midTexCoord, abs(uv - mc_midTexCoord));

    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = viewToScene(view);
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);

    mat3 turn = mat3(gbufferModelViewInverse);
    flatNormal = turn * (gl_NormalMatrix * gl_Normal);
    flatTangent = vec4(turn * (gl_NormalMatrix * at_tangent.xyz), at_tangent.w);

    item = 0;
#ifdef IS_IRIS
    item = max(currentRenderedItemId, 0);
#endif
#if defined HELD
    if (item == 0) {
        // Without help from the loader the side of the screen tells the two hands apart
        item = max(view.x >= 0.0 ? heldItemId : heldItemId2, 0);
    }
    material = HAND;
    finish = item > 0 ? finishOf(item) : finishOfEntity(803);
    glowing = glowRule(item);
    lamp = lampHue(item);
#elif defined BLOCK
    material = materialOf(max(blockEntityId, 0));
    material = material >= WATER ? SOLID : material;
    finish = finishOf(blockEntityId);
    glowing = glowRule(blockEntityId);
    lamp = lampHue(blockEntityId);
#else
    material = entityId == 800 ? UNLIT : ENTITY;
    finish = item > 0 ? finishOf(item) : finishOfEntity(entityId);
    glowing = item > 0 ? glowRule(item) : glowRuleEntity(entityId);
    lamp = item > 0 ? lampHue(item) : vec3(1.0);
#endif

    finish = coated(finish);
    vec2 jitter = taaOffset();
#if defined FORWARD && defined ENTITIES
    // Names and holograms stand still on the screen
    jitter = material == UNLIT ? vec2(0.0) : jitter;
#endif
    gl_Position.xy += jitter * gl_Position.w;
#ifdef FORWARD
    prepareForward();
#endif
}

#else

#ifdef BLOCK
#include "/lib/portal.glsl"
#endif

uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;
uniform float alphaTestRef;
#ifdef ENTITIES
uniform vec4 entityColor;
#endif

in vec2 uv;
in vec2 light;
in vec4 tint;
in vec3 scene;
in vec3 flatNormal;
flat in vec4 flatTangent;
flat in vec4 tile;
flat in vec4 finish;
flat in vec4 glowing;
flat in vec3 lamp;
flat in int material;
flat in int item;

layout(location = 0) out vec4 outFirst;
layout(location = 1) out vec4 outSecond;
#ifndef FORWARD
layout(location = 2) out vec4 outSurface;
layout(location = 3) out vec4 outData;
#endif

void main() {
    vec3 v = -normalize(scene);
    // Some layers like text come without a normal
    vec3 face = cross(dFdx(scene), dFdy(scene));
    face = dot(flatNormal, flatNormal) > 0.01 ? normalize(flatNormal) : face * inversesqrt(max(dot(face, face), 1e-20));
    bool turned = dot(face, v) < 0.0;
    vec3 front = turned ? -face : face;

#ifdef BLOCK
    if (material == UNLIT) {
        vec3 stars = portalStars(scene, front);
        outFirst = vec4(stars, 1.0);
#ifdef FORWARD
        outSecond = packSurface(front, faceCode(front), light, 1.0, UNLIT);
#else
        outSecond = vec4(0.0, 0.0, 0.0, 1.0);
        outSurface = packSurface(front, faceCode(front), light, 1.0, UNLIT);
        outData = vec4(0.0, 0.0, 0.0, 0.1);
#endif
        return;
    }
#endif

    vec4 color = texture(gtexture, uv);
    vec3 plain = color.rgb;
    color *= tint;
#ifdef ENTITIES
    // The flat blob below mobs would be a second shadow
    if (entityId == 801) {
        discard;
    }
#endif
    if (color.a < max(alphaTestRef, 0.004)) {
        discard;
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
    // Metal tools have wooden handles
    bool handle = item >= 504 && item <= 511 && isHandle(plain);
    vec4 data = materialData(handle ? finishOf(515) : finish, glowing, color.rgb, pack);
    if (item > 0 && data.a > 0.2 && glowing.x > 0.0) {
        color.rgb = tintGlow(color.rgb, lamp, glowMask(glowing, color.rgb));
    }
#ifdef ENTITIES
    // Red when hurt, white before an explosion
    color.rgb = mix(color.rgb, entityColor.rgb, entityColor.a);
    data.a = max(data.a, lowest(entityColor.rgb) * entityColor.a * 0.25);
#endif

#ifdef SPECTRAL
    // The game draws the colored line of a team itself, the body only gets a faint rim
    data.a = max(data.a, 0.12 * pow5(1.0 - saturate(dot(front, v))));
#endif

    mat3 frame = surfaceFrame(face, flatTangent);
#ifdef AUTO_PBR
    if (AUTO_NORMAL_STRENGTH > 0.0 && bent.z > 0.9999 && highest(pack.rgb) <= 0.0 && tile.x > 0.0) {
        vec2 size = vec2(textureSize(gtexture, 0));
        float fade = linearStep(0.9, 0.3, max(length(dFdx(uv) * size), length(dFdy(uv) * size)));
        // Faces are painted, half the relief is enough for mobs
        bent.xyz = reliefNormal(gtexture, uv, tile, 0.5 * fade);
    }
#endif
    vec3 normal = frame * bent.xyz;
    normal = turned ? -normal : normal;
    float back = dot(normal, v);
    normal = back < 0.02 ? normalize(normal + v * (0.02 - back)) : normal;

#ifdef FORWARD
    vec3 base = toLinear(color.rgb);
    Material m = readMaterial(data, base);
    Surface s = Surface(normal, front, light, bent.w, TRANSLUCENT);
    vec3 world = scene + cameraPosition;
    KeyLight key = frameKey();
    vec2 noise = blueNoise2(ivec2(gl_FragCoord.xy), ditherFrame);
    Shadow shadow = frameShadow(scene, front, key, m.subsurface > 0.0, light.y, noise);
    vec3 lamps = frameLamps(light.x, scene + cameraPosition);
    vec3 result;
    if (material == UNLIT) {
        // Names look the same by day and by night and never bloom
        result = base * (1.5 / clamp(texelFetch(colortex5, ivec2(0), 0).a, 0.02, 100.0));
    } else {
        result = shadeSurface(s, m, v, key, shadow, frameSky(world, normal), lamps, bent.w);
#ifdef HANDHELD_LIGHT
        result += heldLight(s, m, scene, v);
#endif
    }
    result += glowLight(base, m.emission);
    outFirst = vec4(result * color.a, color.a);
#ifdef HELD
    outSecond = packSurface(normal, faceCode(front), light, 1.0, TRANSLUCENT);
#else
    outSecond = packSurface(normal, faceCode(front), light, 1.0, material == UNLIT ? TEXT : ENTITY);
#endif
#else
    outFirst = vec4(material == UNLIT ? toLinear(color.rgb) : vec3(0.0), color.a);
    outSecond = color;
    outSurface = packSurface(normal, faceCode(front), light, bent.w, material);
    outData = data;
#endif
}

#endif
