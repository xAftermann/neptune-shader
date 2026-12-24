// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// All solid blocks, also those with holes

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/materials.glsl"
#include "/lib/traits.glsl"
#include "/lib/flame.glsl"

#ifdef VERTEX

#include "/lib/waving.glsl"
#include "/lib/foliage.glsl"

in vec2 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_tangent;
in vec4 at_midBlock;

// Every value more costs time for each corner of the world, so they travel close together
out vec4 place;        // on the texture, light of the game
out vec4 tint;
out vec3 scene;
flat out vec3 flatNormal;
flat out vec4 flatTangent;
flat out vec4 tile;
flat out uvec4 traits;  // packTraits
out vec3 inside;       // seen from the middle of the block
out vec3 rest;         // place in the world without the wind

void main() {
    vec2 uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec2 light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    place = vec4(uv, light);
    tint = gl_Color;
    tile = vec4(mc_midTexCoord, abs(uv - mc_midTexCoord));

    mat3 turn = mat3(gbufferModelViewInverse);
    flatNormal = normalize(turn * (gl_NormalMatrix * gl_Normal));
    flatTangent = vec4(turn * (gl_NormalMatrix * at_tangent.xyz), at_tangent.w);

    int block = int(max(mc_Entity.x, 0.0) + 0.5);
    int material = materialOf(block);
    // Clear glass and modded blocks of the translucent group can end up here as well
    material = material >= WATER ? SOLID : material;
    material = isFlame(block, flatNormal) ? FLAME : material;
    vec4 finish = finishOf(block);
    vec4 glowing = glowRule(block);
    // Nothing reads the color of a block that does not shine
    vec3 lamp = glowing.x > 0.0 || material == FLAME ? lampHue(block) : vec3(1.0);
    // 1 crying obsidian, 2 respawn anchor, 3 solid ice, 4 crystal
    int magic = block == 371 ? 1 : block == 372 ? 2 : block == 520 ? 3 : 0;
    magic = block == 370 || block == 513 || block == 524 || block == 530 ? 4 : magic;
#ifdef MODDED_LIGHTS
#ifdef IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
    if (glowing.z <= 0.0 && block == 0 && at_midBlock.w > 0.5) {
        glowing = vec4(0.8 * at_midBlock.w / 15.0, 0.40, 0.90, BY_LIGHT);
        lamp = vec3(1.0);
        material = GLOWING;
    }
#endif
#endif

    scene = transform(gbufferModelViewInverse, (gl_ModelViewMatrix * gl_Vertex).xyz);
    inside = -at_midBlock.xyz / 64.0;
    rest = scene + cameraPosition;
    // Single plants from the ground up, the two halves of tall ones, and no dark feet for what hangs or floats
    // lush.glsl: start and length of this part of a plant, z 1 when it blooms.
    vec3 grow;
    grow.xy = block == 103 ? vec2(0.0, 0.5) : block == 104 ? vec2(0.5, 0.5)
            : block == 100 || block == 101 || block == 102 || block == 110 || block == 131 || block == 132
            || block == 151 || block == 152 ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
    grow.z = block == 101 || block == 103 || block == 104 || block == 113 || block == 131 ? 1.0 : 0.0;
    traits = packTraits(finish, glowing, lamp, grow, material, magic);
    scene += plantOffset(block, scene, at_midBlock.xyz / 64.0, gl_MultiTexCoord0.y < mc_midTexCoord.y, light.y, flatNormal);
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scene), 1.0);
    gl_Position = jittered(gl_Position);
#ifdef NETHER
    prepareSky();
#endif
}

#else

#include "/lib/parallax.glsl"
#include "/lib/crystal.glsl"
#include "/lib/lush.glsl"
#include "/lib/seasons.glsl"

uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;
uniform float alphaTestRef;

in vec4 place;
in vec4 tint;
in vec3 scene;
flat in vec3 flatNormal;
flat in vec4 flatTangent;
flat in vec4 tile;
flat in uvec4 traits;
in vec3 inside;
in vec3 rest;

vec2 uv;
vec2 light;
vec4 finish;
vec4 glowing;
vec3 lamp;
vec3 grow;
int material;
int magic;

layout(location = 0) out vec4 outGlow;
layout(location = 1) out vec4 outColor;
layout(location = 2) out vec4 outSurface;
layout(location = 3) out vec4 outData;

// Violet energy that flows through the cracks of crying obsidian and turns in the core of an anchor.
// Changes the color and returns the strength of the glow.
float magicGlow(inout vec3 color, vec3 world, vec3 face) {
    float time = frameTimeCounter * 256.0 / 3600.0;
    vec2 spot = face.y != 0.0 && abs(face.y) > 0.5 ? world.xz : abs(face.x) > 0.5 ? world.zy : world.xy;
    float flow;
    if (magic == 2 && face.y > 0.5) {
        vec2 p = fract(spot) - 0.5;
        float r = length(p);
        vec2 arm = rotation(2.4 * log(r + 0.06) - TAU * fract(frameTimeCounter / 3600.0 * 540.0)) * p;
        flow = 1.0 - abs(2.0 * valueNoise(arm * 7.0 + 30.0) - 1.0);
        flow = 0.10 + 0.75 * flow * flow * flow + 0.5 * exp(-60.0 * r * r);
        color *= 0.35 + 0.65 * flow;
    } else {
        flow = 0.45 + 0.75 * valueNoise(vec3(spot * 1.7, 14.0 * time)) * (0.6 + 0.8 * valueNoise(spot * 4.0 - 9.0 * time));
    }
    vec3 hue = mix(vec3(0.46, 0.16, 1.00), vec3(1.00, 0.34, 0.92), saturate(1.3 * flow - 0.3));
    color = mix(color, hue * max(highest(color), magic == 2 ? 0.3 : 0.75), 0.7);
    return 0.7 * min(flow, 1.25);
}

void main() {
    stayInside();
    uv = place.xy;
    light = place.zw;
    unpackTraits(traits, finish, glowing, lamp, grow, material, magic);
    // TAA brings back the detail of a sharper mip level
#ifdef TAA
    const float sharper = 0.007 * float(RENDER_SCALE);
#else
    const float sharper = 0.01 * float(RENDER_SCALE);
#endif
    vec2 uvX = dFdx(uv) * sharper;
    vec2 uvY = dFdy(uv) * sharper;
    float away = length(scene);
    vec3 v = -scene / away;
    mat3 frame = surfaceFrame(flatNormal, flatTangent);
    vec2 spot = uv;
    float sunlit = 1.0;

#ifdef POM
#ifdef LABPBR
#ifdef MC_NORMAL_MAP
    float near = linearStep(1.0, 0.7, away / float(POM_DISTANCE));
    if (near > 0.0 && material != PLANT && material != LEAVES && material != LAVA && material != FLAME) {
        vec2 scale = uvPerBlock(dFdx(scene), dFdy(scene), dFdx(uv), dFdy(uv), frame);
        float noise = blueNoise(ivec2(gl_FragCoord.xy), ditherFrame);
        vec3 found = parallax(normals, uv, tile, scale, -v * frame, uvX, uvY, near, noise);
        spot = found.xy;
#ifdef POM_SHADOWS
#ifndef NETHER
        vec3 sun = sceneDirection(shadowLightPosition) * frame;
        sunlit = parallaxShadow(normals, found, tile, scale, sun, uvX, uvY, near, noise);
#endif
#endif
    }
#endif
#endif
#endif

#ifdef LIVING_FIRE
    if (material == FLAME) {
        spot = flameSpot(spot, tile, scene + cameraPosition);
    }
#endif

    vec4 color = textureGrad(gtexture, spot, uvX, uvY);
    if (color.a < alphaTestRef) {
        discard;
    }
    color.rgb *= tint.rgb;
#if SEASONS > 0 && defined OVERWORLD
    if (material == LEAVES) {
        if (leafFallen(tint.rgb, rest - 0.02 * flatNormal)) {
            discard;
        }
        seasonLeaves(color.rgb, tint.rgb, rest);
    } else if (material == PLANT || material == SOLID) {
        seasonGrass(color.rgb, tint.rgb, rest);
    }
#endif

    // Seen from behind, plants and leaves have two sides
    vec3 face = dot(flatNormal, v) < 0.0 ? -flatNormal : flatNormal;

    if (material == LAVA) {
        vec3 base = toLinear(color.rgb);
        float wide = pixelWidth(away, dot(face, v));
        outGlow = vec4(lavaSurface(scene + cameraPosition, face, base, wide), color.a);
        outColor = vec4(color.rgb, 1.0);
        outSurface = packSurface(face, faceCode(face), light, 1.0, LAVA);
        outData = vec4(0.3, 0.04, 0.0, 0.99607843);
        return;
    }

    vec4 pack = vec4(0.0);
#ifdef LABPBR
#ifdef MC_SPECULAR_MAP
    pack = textureGrad(specular, spot, uvX, uvY);
#endif
#endif
    vec4 rule = glowing;
#ifdef MODDED_LIGHTS
#ifndef IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
    // Only a lamp itself has full light on its whole surface, its neighbors are one level darker
    if (rule.z <= 0.0 && material == SOLID && light.x > 0.995) {
        rule = vec4(0.35, 0.55, 0.95, BY_LIGHT);
    }
#endif
#endif
    vec4 data = materialData(finish, rule, color.rgb, pack);
    bool deep = false;
    if (magic == 1 && away < 24.0) {
        // The cracks are a tenth of a block deep. Where the ray ends beside one, it hits the dark wall inside.
        vec2 scale = uvPerBlock(dFdx(scene), dFdy(scene), dFdx(uv), dFdy(uv), frame);
        vec3 inward = -v * frame;
        if (glowMask(rule, color.rgb) > 0.3) {
            vec2 bottom = wrapTile(spot + inward.xy / max(-inward.z, 0.25) * scale * 0.09, tile);
            vec3 found = textureGrad(gtexture, bottom, uvX, uvY).rgb * tint.rgb;
            deep = glowMask(rule, found) <= 0.3;
            color.rgb = found;
            data = materialData(finish, rule, found, pack);
        }
    }
    if (data.a > 0.2 && glowing.x > 0.0) {
        color.rgb = tintGlow(color.rgb, lamp, glowMask(rule, color.rgb));
        data.a = magic == 1 || magic == 2 ? min(data.a * magicGlow(color.rgb, scene + cameraPosition, flatNormal), 0.99) : data.a;
    } else if (deep) {
        // The wall of the crack catches the light of the crystal
        color.rgb = mix(color.rgb, vec3(0.55, 0.20, 0.95), 0.6);
        data.a = 0.16;
    }

#ifdef LIVING_FIRE
    if (material == FLAME) {
        data.a = flameColor(color.rgb, spot, tile, lamp);
    }
#endif
#ifdef PARALLAX_ICE
    if (magic == 3) {
        iceDepth(color.rgb, scene + cameraPosition, face, v, pixelWidth(away, dot(face, v)));
    }
#endif
#ifdef CRYSTAL_IRIDESCENCE
    if (magic == 4) {
        color.rgb = saturate(color.rgb * crystalTint(scene + cameraPosition, dot(face, v)));
    }
#endif

    float occlusion = tint.a;
    vec3 normal = face;
    int code = faceCode(face);
    if (material == PLANT) {
        // Crossed planes have no useful side, light them like the ground they stand on
        code = 6;
        normal = normalize(vec3(0.0, 1.0, 0.0) + 0.25 * face);
    } else if (material != FLAME) {
        vec4 bent = vec4(0.0, 0.0, 1.0, 1.0);
#ifdef LABPBR
#ifdef MC_NORMAL_MAP
        bent = packNormal(textureGrad(normals, spot, uvX, uvY));
        occlusion *= bent.w;
#endif
#endif
#ifdef AUTO_PBR
        // Flat texture without specular data: there is no PBR pack, so the relief comes from the colors
        if (AUTO_NORMAL_STRENGTH > 0.0 && bent.z > 0.9999 && highest(pack.rgb) <= 0.0) {
            vec2 size = vec2(textureSize(gtexture, 0));
            float texels = max(length(uvX * size), length(uvY * size));
            float fade = linearStep(0.9, 0.3, texels);
            bent.xyz = fade > 0.0 ? reliefNormal(gtexture, spot, tile, fade) : bent.xyz;
        }
#endif
        normal = frame * bent.xyz;
        normal = dot(flatNormal, v) < 0.0 ? -normal : normal;
        // A normal that points away from the eye would turn black
        float back = dot(normal, v);
        normal = back < 0.02 ? normalize(normal + v * (0.02 - back)) : normal;
    }

#if LUSH_FOLIAGE > 0
    if (material == LEAVES) {
        float wide = pixelWidth(away, dot(face, v));
        float rim = leafRim(gtexture, spot, tile, alphaTestRef, wide);
        lushLeaves(color.rgb, normal, data, face, v, inside, rest, rim, wide);
    } else if (material == PLANT) {
        float wide = pixelWidth(away, dot(face, v));
        float rim = grow.z > 0.5 ? leafRim(gtexture, spot, tile, alphaTestRef, wide) : 0.0;
        vec2 t = spot * vec2(textureSize(gtexture, 0));
        lushPlant(color.rgb, normal, occlusion, data, inside, rest, grow, t, rim, wide);
    } else if (material == SOLID && flatNormal.y > 0.9 && tint.g > 1.1 * max(tint.r, tint.b)) {
        // Only the grass block is tinted green on top
        lushGrass(color.rgb, data, rest);
    }
#endif

    outGlow = vec4(0.0, 0.0, 0.0, color.a);
    outColor = vec4(color.rgb, sunlit);
    outSurface = packSurface(normal, code, light, occlusion, material);
    outData = data;
}

#endif
