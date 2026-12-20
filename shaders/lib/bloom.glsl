// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Places of the blurred pictures for the bloom. Level 1 has half the size of the screen, level 6 one sixty-fourth.
// All of them share two buffers: level 1 on the left, the others in a column on the right with a gap in between.
// Needs common.glsl.

vec2 tileSize(int level) {
    return max(ceil(viewSize / float(1 << level)), 1.0);
}

vec2 tileCorner(int level) {
    float row = level < 3 ? 0.0 : ceil(viewSize.y * (0.5 - 1.0 / float(1 << (level - 1)))) + 9.0 * float(level - 2);
    return vec2(level == 1 ? 0.0 : ceil(viewSize.x * 0.5) + 9.0, row);
}

// uv runs from 0 to 1 over the picture, the filter never reaches its neighbors
vec2 tileUv(vec2 uv, int level) {
    vec2 size = tileSize(level);
    return (tileCorner(level) + clamp(uv * size, vec2(0.5), size - 0.5)) * pixelSize;
}

// Corner of a quad that covers one tile and nothing else, the other tiles have to survive
vec4 tileCover(vec2 quad, int level) {
    return vec4((tileCorner(level) + quad * tileSize(level)) * pixelSize * 2.0 - 1.0, 0.0, 1.0);
}
