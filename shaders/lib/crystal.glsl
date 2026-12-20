// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Depth inside of ice and the colors of thin layers on crystals. Needs common and noise, only for fragment shaders.

#ifdef FRAGMENT

// Cracks and milky clouds on three levels below the surface. They are fixed to the world, so no block repeats another.
// color is sRGB, v points to the eye. The cracks come back as a number, clear ice gets more solid where they are.
float iceDepth(inout vec3 color, vec3 world, vec3 face, vec3 v, float wide) {
    float fade = linearStep(0.10, 0.03, wide);
    if (fade <= 0.0) {
        return 0.0;
    }
    vec3 a = abs(face);
    vec2 spot = a.y > 0.5 ? world.xz : a.x > 0.5 ? world.zy : world.xy;
    vec2 side = a.y > 0.5 ? v.xz : a.x > 0.5 ? v.zy : v.xy;
    // The surface bends the ray, inside of the ice it gets steeper
    side /= 1.31;
    vec2 slope = -side / sqrt(max(1.0 - dot(side, side), 0.1));

    float cracks = 0.0;
    float milk = 0.0;
    for (int i = 0; i < 3; i++) {
        float level = float(i);
        float depth = 0.05 + 0.13 * level + 0.06 * level * level;
        vec2 p = spot + slope * depth + 23.7 * level;
        float gate = valueNoise(p * 0.8 + 5.0);
        // The border between two cells is a straight line like a real crack, most of them are closed
        vec2 cell = cellNoise(p * (0.75 + 0.35 * level) + 0.35 * (valueNoise2(p * 2.3) - 0.5), 0.0);
        float line = smoothstep(0.055, 0.008, cell.y - cell.x) * smoothstep(0.40, 0.62, gate);
        cracks += line * (0.85 - 0.25 * level) * (1.0 - cracks);
        milk += (valueNoise(p * 3.1) * 0.6 + valueNoise(p * 7.3) * 0.4) * (0.45 - 0.10 * level);
    }
    milk = smoothstep(0.35, 0.75, milk);
    color = mix(color, color * mix(vec3(0.56, 0.80, 1.00), vec3(1.06, 1.04, 1.02), milk), 0.65 * fade);
    color = mix(color, vec3(0.86, 0.96, 1.00), 0.55 * cracks * fade);
    return cracks * fade;
}

// Light that bounces inside of a layer thinner than its own wave cancels some colors and lifts others.
// nv is the cosine to the eye, layer the thickness in nanometers. 0.5 on average.
vec3 thinFilm(float nv, float layer) {
    float path = 2.66 * layer * sqrt(1.0 - (1.0 - nv * nv) / 1.77);
    return 0.5 + 0.5 * cos(TAU * path / vec3(650.0, 540.0, 450.0));
}

// Factor for the color of a crystal, strongest where the eye only grazes it
vec3 crystalTint(vec3 world, float nv) {
    float layer = 240.0 + 330.0 * valueNoise(world * 1.3);
    float rim = 1.0 - saturate(nv);
    return mix(vec3(1.0), 0.45 + 1.2 * thinFilm(saturate(nv), layer), 0.14 + 0.46 * rim * rim);
}

#endif
