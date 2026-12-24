// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Light flows from cell to cell, see lampfield.glsl

#extension GL_ARB_shader_image_load_store : enable
#define FIELD_WRITER
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"

layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;

#ifdef LAMP_FIELD

const ivec3 workGroups = ivec3(16, 8, 16);

layout(r32ui) uniform readonly uimage3D cellImage;
layout(rgba16f) uniform image3D fieldImageA;
layout(rgba16f) uniform image3D fieldImageB;

// Light of the last frame. The box moved with the camera.
vec4 before(ivec3 cell) {
    if (!inField(cell)) {
        return vec4(0.0);
    }
    return (frameCounter & 1) == 0 ? imageLoad(fieldImageB, cell) : imageLoad(fieldImageA, cell);
}

void main() {
    ivec3 cell = ivec3(gl_GlobalInvocationID);
    uint found = imageLoad(cellImage, cell).r;
    int block = int(found & 0xFFFu);
    float level = float((found >> 12) & 15u) / 15.0;
    vec4 light = vec4(0.0);
    if ((found & fullCell) == 0u) {
        ivec3 old = cell + ivec3(floor(cameraPosition)) - ivec3(floor(previousCameraPosition));
        light = before(old + ivec3(1, 0, 0)) + before(old - ivec3(1, 0, 0)) + before(old + ivec3(0, 0, 1))
              + before(old - ivec3(0, 0, 1)) + before(old + ivec3(0, 1, 0)) + before(old - ivec3(0, 1, 0));
        light *= vec4(vec3(0.985), 0.945) / 6.0;
    }
    light.rgb += lampHue(block) * (level * level);
    if (block == 209 && cell.y > 0 && (imageLoad(cellImage, cell - ivec3(0, 1, 0)).r & 0xFFFu) != 209u) {
        // The water hits something
        light.a += 0.45;
    }
    light = clamp(light, 0.0, 1000.0);
    light = any(isnan(light)) ? vec4(0.0) : light;
    if ((frameCounter & 1) == 0) {
        imageStore(fieldImageA, cell, light);
    } else {
        imageStore(fieldImageB, cell, light);
    }
}

#else

const ivec3 workGroups = ivec3(1, 1, 1);

void main() {
}

#endif
