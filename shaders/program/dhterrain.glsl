// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Distant terrain of Distant Horizons. It has no textures, every face brings one color.
// The loader declares dhMaterialId in the vertex shader.

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/materials.glsl"
#ifdef FRAGMENT
#include "/lib/seasons.glsl"
#endif

#ifdef VERTEX

out vec2 light;
out vec4 tint;
out vec3 scene;
flat out vec3 flatNormal;
flat out vec4 finish;
flat out float emission;
flat out int material;
flat out int growth;   // 1 leaves, 2 grass

void main() {
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = viewToScene(view);
    flatNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);

    material = FAR_TERRAIN;
    emission = 0.0;
    // The same values as the real blocks, otherwise the border between them shows
    int block = 0;
#ifdef DISTANT_HORIZONS
    if (dhMaterialId == DH_BLOCK_LEAVES) {
        block = 105;
    } else if (dhMaterialId == DH_BLOCK_WOOD) {
        block = 515;
    } else if (dhMaterialId == DH_BLOCK_METAL) {
        block = 504;
    } else if (dhMaterialId == DH_BLOCK_DIRT || dhMaterialId == DH_BLOCK_GRASS || dhMaterialId == DH_BLOCK_NETHER_STONE) {
        block = 517;
    } else if (dhMaterialId == DH_BLOCK_SNOW) {
        block = 519;
    } else if (dhMaterialId == DH_BLOCK_SAND) {
        block = 518;
    } else if (dhMaterialId == DH_BLOCK_LAVA) {
        material = LAVA;
    } else if (dhMaterialId == DH_BLOCK_ILLUMINATED) {
        emission = 0.5;
    }
#endif
    growth = block == 105 ? 1 : 0;
#ifdef DISTANT_HORIZONS
    growth = dhMaterialId == DH_BLOCK_GRASS ? 2 : growth;
#endif
    finish = finishOf(block);
#ifdef NETHER
    prepareSky();
#endif
}

#else

in vec2 light;
in vec4 tint;
in vec3 scene;
flat in vec3 flatNormal;
flat in vec4 finish;
flat in float emission;
flat in int material;
flat in int growth;

layout(location = 0) out vec4 outGlow;
layout(location = 1) out vec4 outColor;
layout(location = 2) out vec4 outSurface;
layout(location = 3) out vec4 outData;

void main() {
    stayInside();
    float away = length(scene);
    // Real chunks take over here, both overlap for a while
    if (away < far * mix(0.45, 0.60, gradientNoise(gl_FragCoord.xy, ditherFrame))) {
        discard;
    }
    vec3 v = -scene / away;
    vec3 world = scene + cameraPosition;
    float wide = pixelWidth(away, abs(dot(flatNormal, v)));
    vec3 color = tint.rgb;

    if (material == LAVA) {
        outGlow = vec4(lavaSurface(world, flatNormal, toLinear(color), wide), 1.0);
        outColor = vec4(color, 1.0);
        outSurface = packSurface(flatNormal, faceCode(flatNormal), light, 1.0, LAVA);
        outData = vec4(0.3, 0.04, 0.0, 0.99607843);
        return;
    }

#if SEASONS > 0 && defined OVERWORLD
    // The color of a far face is that of the biome times the middle of the texture
    if (growth == 1) {
        seasonLeaves(color, saturate(color * 1.9), world);
    } else if (growth == 2) {
        seasonGrass(color, saturate(color * 1.7), world);
    }
#endif
#ifdef DH_DETAIL
    // Grain like on the textures of real blocks, coarser steps survive further away
    vec3 spot = world + flatNormal * 0.02;
    float grain = 0.0;
    for (int i = 0; i < 3; i++) {
        float size = i == 0 ? 8.0 : i == 1 ? 2.0 : 0.5;
        float keep = smoothstep(1.2, 0.4, wide * size);
        if (keep > 0.0) {
            grain += (random(ivec3(floor(spot * size))) - 0.5) * keep;
        }
    }
    color *= 1.0 + 0.16 * grain;
    color = saturate(color);
#endif

    outGlow = vec4(0.0, 0.0, 0.0, 1.0);
    outColor = vec4(color, 1.0);
    outSurface = packSurface(flatNormal, faceCode(flatNormal), light, 1.0, FAR_TERRAIN);
    outData = materialData(finish, vec4(0.0), color, vec4(0.0));
    outData.a = emission;
}

#endif
