// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Shadow map: blocks, mobs and colored light behind glass. In the Nether only the light box gets filled.

#extension GL_ARB_shader_image_load_store : enable
#define FIELD_WRITER
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/water.glsl"

#ifdef VERTEX

// Iris hands the ids of mobs and chests over in the place where blocks have mc_Entity. Read as a block such an id can
// be any plant, so these two programs (OBJECTS) must not look at it.
#ifndef OBJECTS
#include "/lib/waving.glsl"
#include "/lib/flame.glsl"
#include "/lib/foliage.glsl"

in vec2 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_midBlock;

#ifdef LAMP_FIELD
layout(r32ui) uniform uimage3D cellImage;

// Tells the light box what stands here. The highest number wins when a block has several kinds of corners, so the
// result does not depend on the order of the vertices.
void noteBlock(vec3 middle, int block) {
    ivec3 cell = ivec3(floor(fieldPlace(middle)));
    if (!inField(cell)) {
        return;
    }
    // Leaves, water and glass let light through
    bool clear = block == 105 || (block >= 200 && block <= 250);
    bool full = all(greaterThan(abs(at_midBlock.xyz), vec3(31.0))) && !clear;
    uint level = uint(clamp(at_midBlock.w, 0.0, 15.0) + 0.5);
    if (full || level > 0u || block == 209) {
        imageAtomicMax(cellImage, cell, uint(block & 0xFFF) | (level << 12) | (full ? fullCell : 0u));
    }
}

#ifdef WALL_BOX
layout(r32ui) uniform uimage3D wallImage;
uniform sampler2D gtexture;

// And what it looks like. Only faces as large as a block count, so slabs, carpets and flowers do not turn into cubes.
void noteWall(vec3 middle, int block, vec3 normal, vec2 light) {
    ivec3 cell = ivec3(floor(fieldPlace(middle)));
    vec2 size = abs(gl_MultiTexCoord0.xy - mc_midTexCoord) * vec2(textureSize(gtexture, 0));
    bool square = min(size.x, size.y) > 0.85 * max(size.x, size.y);
    if (!inField(cell) || !square || lowest(abs(at_midBlock.xyz)) < 31.0 || (block >= 200 && block <= 250)) {
        return;
    }
    // One point of the smallest picture is the average of the whole face
    vec4 color = textureLod(gtexture, mc_midTexCoord, floor(log2(max(2.0 * size.x, 1.0)) + 0.5));
    if (color.a < (block == 105 ? 0.1 : 0.5)) {
        return;
    }
    color.rgb *= gl_Color.rgb;
    vec3 a = abs(normal);
    uint rank = normal.y > 0.5 ? 1u : a.y > 0.5 ? 2u : a.z > 0.5 ? 3u : 4u;
    bool lamp = at_midBlock.w > 6.5;
    imageStore(wallImage, roomCell(cell), uvec4(1u));
    imageStore(wallImage, hallCell(cell), uvec4(1u));
    imageAtomicMax(wallImage, cell, packWall(rank, lamp, light, color.rgb));
    if (rank == 1u) {
        imageAtomicMax(wallImage, cell + ivec3(0, fieldSize.y, 0), packWall(rank, lamp, light, color.rgb));
    }
}
#endif
#endif
#endif

out vec2 uv;
out vec4 tint;
flat out int block;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;

    vec3 scene = transform(shadowModelViewInverse, (gl_ModelViewMatrix * gl_Vertex).xyz);
#ifdef OBJECTS
    block = 0;
#else
    block = int(max(mc_Entity.x, 0.0) + 0.5);
    vec2 light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    // The shadow of a single plant is smaller than a pixel far away. Every block has its own limit, so there is no line.
    vec3 middle = scene + at_midBlock.xyz / 64.0;
#ifdef LAMP_FIELD
    noteBlock(middle, block);
#endif
    vec3 face = normalize(mat3(shadowModelViewInverse) * (gl_NormalMatrix * gl_Normal));
#ifdef WALL_BOX
    noteWall(middle, block, face, light);
#endif
#endif
#ifdef NETHER
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
#else
#ifndef OBJECTS
    if (block >= 100 && block <= 104 && length(middle) > 56.0 + 24.0 * fract(dot(floor(middle + cameraPosition).xz, vec2(0.618, 0.383)))) {
        gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
        return;
    }
    scene += plantOffset(block, scene, at_midBlock.xyz / 64.0, gl_MultiTexCoord0.y < mc_midTexCoord.y, light.y, face);
#endif
    gl_Position = vec4(distortShadow(sceneToShadow(scene)), 1.0);
#endif
}

#else

uniform sampler2D gtexture;
uniform int entityId;
uniform float alphaTestRef;

in vec2 uv;
in vec4 tint;
flat in int block;

layout(location = 0) out vec4 result;

void main() {
#ifdef NETHER
    discard;
#else
    // Names, the round blob below mobs, flames, the crystal beam and lightning cast no shadow
    if (entityId == 800 || entityId == 801 || entityId == 802 || entityId == 812 || entityId == 825) {
        discard;
    }
    if (block == 200 || block == 209) {
        result = vec4(1.0, 1.0, 1.0, CASTER_WATER);
        return;
    }
    vec4 color = texture(gtexture, uv);
    color.rgb *= tint.rgb;
    if (color.a < max(alphaTestRef, 0.1)) {
        discard;
    }
    bool clear = block == 201 || block == 250 || (block >= 203 && block <= 206);
    if (clear) {
        // Dense parts of the glass take more out of the light
        vec3 hue = toLinear(color.rgb / max(highest(color.rgb), 0.01));
        result = packTint(mix(vec3(1.0), hue, saturate(1.5 * color.a)) * (1.0 - 0.25 * color.a), CASTER_GLASS);
        return;
    }
    result = vec4(color.rgb, CASTER_SOLID);
#endif
}

#endif
