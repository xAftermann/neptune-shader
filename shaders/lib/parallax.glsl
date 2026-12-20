// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Depth inside of block textures. The height sits in the alpha channel of the normal texture, 1 is the surface.
// Needs common.glsl, only for fragment shaders.

#ifdef FRAGMENT

// Moves a spot that left the texture back in on the other side. tile is the middle and half of the size.
vec2 wrapTile(vec2 spot, vec4 tile) {
    vec2 low = tile.xy - tile.zw;
    vec2 size = max(2.0 * tile.zw, vec2(1e-6));
    return low + fract((spot - low) / size) * size;
}

// Texture coordinates per block along both axes of the surface, from the neighboring pixels.
// Slabs and stairs only show a part of a texture, the size of the quad would be wrong for them.
vec2 uvPerBlock(vec3 alongX, vec3 alongY, vec2 uvX, vec2 uvY, mat3 frame) {
    vec2 a = (alongX * frame).xy;
    vec2 b = (alongY * frame).xy;
    float area = a.x * b.y - a.y * b.x;
    if (abs(area) < 1e-12) {
        return vec2(0.0);
    }
    return vec2(uvX.x * b.y - uvY.x * a.y, uvY.y * a.x - uvX.y * b.x) / area;
}

float depthAt(sampler2D heights, vec2 spot, vec4 tile, vec2 uvX, vec2 uvY) {
    return 1.0 - textureGrad(heights, wrapTile(spot, tile), uvX, uvY).a;
}

// Follows the view ray into the surface. direction is in tangent space and points away from the eye.
// Returns the texture coordinate that the eye sees and its depth, 0 is the surface and 1 the bottom.
vec3 parallax(sampler2D heights, vec2 uv, vec4 tile, vec2 scale, vec3 direction, vec2 uvX, vec2 uvY, float fade, float noise) {
    if (depthAt(heights, uv, tile, uvX, uvY) <= 0.004) {
        return vec3(uv, 0.0);
    }
    float steep = max(-direction.z, 0.12);
    int steps = int(float(POM_STEPS) * mix(1.0, 0.5, steep));
    float stride = 1.0 / float(steps);
    vec2 way = direction.xy / steep * scale * (POM_DEPTH * fade);

    // Walk until the ray is below the surface, then close in on the hit
    float depth = stride * noise;
    float above = 0.0;
    for (int i = 0; i < steps; i++) {
        if (depth >= depthAt(heights, uv + way * depth, tile, uvX, uvY)) {
            break;
        }
        above = depth;
        depth = min(depth + stride, 1.0);
    }
    for (int i = 0; i < 4; i++) {
        float middle = 0.5 * (above + depth);
        bool inside = middle >= depthAt(heights, uv + way * middle, tile, uvX, uvY);
        above = inside ? above : middle;
        depth = inside ? middle : depth;
    }
    return vec3(wrapTile(uv + way * depth, tile), depth);
}

// Part of the sunlight that gets out of the texture again. light is in tangent space and points to the sun.
float parallaxShadow(sampler2D heights, vec3 spot, vec4 tile, vec2 scale, vec3 light, vec2 uvX, vec2 uvY, float fade, float noise) {
    if (light.z <= 0.0 || spot.z <= 0.01) {
        return 1.0;
    }
    const int steps = POM_STEPS / 3;
    vec2 way = light.xy / max(light.z, 0.15) * scale * (POM_DEPTH * fade);
    float cover = 0.0;
    for (int i = 0; i < steps; i++) {
        float rise = (float(i) + 0.2 + 0.8 * noise) / float(steps);
        float depth = spot.z * (1.0 - rise);
        // The hit is only exact to a fraction of a step, so a tiny wall is no wall
        float wall = depth - depthAt(heights, spot.xy + way * (spot.z - depth), tile, uvX, uvY) - 0.015;
        // Walls further away cast a softer edge
        cover = max(cover, wall / (0.02 + 0.10 * rise * spot.z));
    }
    return mix(1.0, 1.0 - saturate(cover), fade);
}

#endif
