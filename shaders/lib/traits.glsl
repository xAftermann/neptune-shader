// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// What a block or a mob is made of, packed into few whole numbers for the way from the corners to the pixels. A world has
// millions of corners, and every value more costs time for each of them. Needs common.

// Numbers from 0 to 1 as whole ones, GLSL 330 has no function for that yet
uint toBits(float value, float most) {
    return uint(saturate(value) * most + 0.5);
}

// All that a block is made of in four numbers. The finish ends up in eight bits anyway, the range of the glow keeps more.
// grow holds halves, material and magic are small whole numbers.
uvec4 packTraits(vec4 finish, vec4 glowing, vec3 lamp, vec3 grow, int material, int magic) {
    uvec4 traits;
    traits.x = toBits(finish.x, 255.0) | (toBits(finish.y, 255.0) << 8) | (toBits(finish.z, 255.0) << 16) | (toBits(finish.w, 255.0) << 24);
    traits.y = toBits(glowing.y, 65535.0) | (toBits(glowing.z, 65535.0) << 16);
    traits.z = uint(material) | (uint(magic) << 5) | (uint(glowing.w + 0.5) << 8);
    traits.z |= (uint(grow.x * 2.0 + 0.5) << 11) | (uint(grow.y * 2.0 + 0.5) << 13) | (uint(grow.z + 0.5) << 15);
    // Ores carry a minus
    traits.z |= (toBits(abs(glowing.x), 32767.0) << 16) | (glowing.x < 0.0 ? 0x80000000u : 0u);
    traits.w = toBits(lamp.r, 1023.0) | (toBits(lamp.g, 1023.0) << 10) | (toBits(lamp.b, 1023.0) << 20);
    return traits;
}

void unpackTraits(uvec4 traits, out vec4 finish, out vec4 glowing, out vec3 lamp, out vec3 grow, out int material, out int magic) {
    finish = vec4(uvec4(traits.x, traits.x >> 8, traits.x >> 16, traits.x >> 24) & 255u) / 255.0;
    glowing.x = float((traits.z >> 16) & 32767u) / 32767.0 * ((traits.z & 0x80000000u) != 0u ? -1.0 : 1.0);
    glowing.yz = vec2(traits.y & 65535u, traits.y >> 16) / 65535.0;
    glowing.w = float((traits.z >> 8) & 7u);
    lamp = vec3(uvec3(traits.w, traits.w >> 10, traits.w >> 20) & 1023u) / 1023.0;
    grow = vec3(uvec3(traits.z >> 11, traits.z >> 13, traits.z >> 15) & uvec3(3u, 3u, 1u)) * vec3(0.5, 0.5, 1.0);
    material = int(traits.z & 31u);
    magic = int((traits.z >> 5) & 7u);
}

// Numbers from item.properties and entity.properties, surface and number of the single animal, red when hurt and white
// before an explosion
uvec4 packNames(int item, int kind, int mob, int one, vec4 flash) {
    return uvec4(min(item, 65535) | (kind << 16), min(max(mob, 0), 65535) | (one << 16),
                 toBits(flash.r, 1023.0) | (toBits(flash.g, 1023.0) << 10) | (toBits(flash.b, 1023.0) << 20), toBits(flash.a, 65535.0));
}

void unpackNames(uvec4 names, out int item, out int kind, out int mob, out int one, out vec4 flash) {
    item = int(names.x & 65535u);
    kind = int(names.x >> 16);
    mob = int(names.y & 65535u);
    one = int(names.y >> 16);
    flash = vec4(vec3(uvec3(names.z, names.z >> 10, names.z >> 20) & 1023u) / 1023.0, float(names.w) / 65535.0);
}
