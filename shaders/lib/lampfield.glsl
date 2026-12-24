// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Light of the lamps in space: a box of 128 x 64 x 128 blocks around the camera. The shadow pass writes down which block
// stands where, the compute shader shadowcomp lets the colors spread through the open cells, one block per frame.
// So a lamp keeps its color when it is behind the camera or around a corner. Needs common.
//
// Images of shaders.properties: cellImage holds the blocks, fieldImageA and fieldImageB the light, written in turns.
// A cell: block number in the lower 12 bits, light level in 4, then one bit for a full block.
// wallImage holds the look of every full block, for reflections: the lower 64 layers any side, the upper 64 the top.
// Behind z 128 one cell stands for a room of 4 or a hall of 16 blocks in each direction and is 0 when all of them are
// open, so a ray can jump over them.
// Such a cell from the top bit down: 3 bits rank of the side (the highest wins, 0 is empty), 1 bit for a lamp, 4 bits
// sky light, 4 bits block light, color with 7, 7 and 6 bits.
// The light: color times power in rgb, spray of a waterfall in alpha.
// In the Nether the shadow pass does nothing else, its map stays empty.
// INVARIANT: without these features of Iris and outside of the box LAMP_FIELD code must not decide
// anything, the colors then come from the screen as before.

#ifdef VOXEL_LIGHT
#if defined IS_IRIS && defined IRIS_FEATURE_CUSTOM_IMAGES && defined IRIS_FEATURE_COMPUTE_SHADERS && defined IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
#define LAMP_FIELD
#ifdef WORLD_REFLECTIONS
#define WALL_BOX
#endif
#endif
#endif

const ivec3 fieldSize = ivec3(128, 64, 128);

const uint fullCell = 0x10000u;

#ifdef LAMP_FIELD

// Place in the box, counted in blocks. It hangs on whole blocks, so nothing swims when the camera moves.
vec3 fieldPlace(vec3 scene) {
    return scene + fract(cameraPosition) + vec3(fieldSize / 2);
}

bool inField(ivec3 cell) {
    return all(greaterThanEqual(cell, ivec3(0))) && all(lessThan(cell, fieldSize));
}

#ifdef WALL_BOX

uint packWall(uint rank, bool lamp, vec2 light, vec3 color) {
    uvec3 c = uvec3(clamp(color, 0.0, 1.0) * vec3(127.0, 127.0, 63.0) + 0.5);
    uvec2 l = uvec2(clamp(light, 0.0, 1.0) * 15.0 + 0.5);
    return (rank << 29) | (lamp ? 0x10000000u : 0u) | (l.y << 24) | (l.x << 20) | (c.r << 13) | (c.g << 6) | c.b;
}

ivec3 roomCell(ivec3 cell) {
    return (cell >> 2) + ivec3(0, 0, fieldSize.z);
}

ivec3 hallCell(ivec3 cell) {
    return (cell >> 4) + ivec3(64, 0, fieldSize.z);
}

struct Wall {
    vec3 color;  // sRGB
    vec2 light;  // block light, sky light
    bool lamp;
};

Wall unpackWall(uint data) {
    vec3 color = vec3(uvec3(data >> 13, data >> 6, data) & uvec3(127u, 127u, 63u)) / vec3(127.0, 127.0, 63.0);
    return Wall(color, vec2(uvec2(data >> 20, data >> 24) & 15u) / 15.0, (data & 0x10000000u) != 0u);
}

#endif

#ifndef FIELD_WRITER

uniform sampler3D fieldA;
uniform sampler3D fieldB;

vec4 fieldAt(vec3 scene) {
    vec3 spot = fieldPlace(scene) / vec3(fieldSize);
    return (frameCounter & 1) == 0 ? textureLod(fieldA, spot, 0.0) : textureLod(fieldB, spot, 0.0);
}

// 1 inside of the box, 0 at its walls
float fieldShare(vec3 scene) {
    vec3 gap = 0.5 * vec3(fieldSize) - abs(fieldPlace(scene) - 0.5 * vec3(fieldSize));
    return smoothstep(1.0, 9.0, min(gap.x, min(gap.y, gap.z)));
}

#endif

#endif

// Spray around the foot of a waterfall
float sprayAt(vec3 scene) {
#if defined LAMP_FIELD && !defined FIELD_WRITER
    return fieldAt(scene).a * fieldShare(scene);
#else
    return 0.0;
#endif
}
