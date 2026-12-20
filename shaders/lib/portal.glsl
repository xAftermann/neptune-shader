// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// The inside of portals. Layers far below the surface that slide against each other. Needs common and noise.

#ifdef FRAGMENT

//////////////////// End ////////////////////

// scene is the pixel, normal the side of the portal. Returns radiance.
vec3 portalStars(vec3 scene, vec3 normal) {
    vec3 direction = normalize(scene);
    vec3 a = abs(normal);
    int axis = a.y > 0.5 ? 1 : a.x > a.z ? 0 : 2;
    vec3 world = scene + cameraPosition;
    vec2 spot = axis == 1 ? world.xz : axis == 0 ? world.zy : world.xy;
    vec2 way = axis == 1 ? direction.xz : axis == 0 ? direction.zy : direction.xy;
    way /= max(abs(dot(direction, normal)), 0.08);

    // 128 cells in 12 turns per hour, then everything starts over
    float hour = frameTimeCounter / 3600.0;
    vec2 cloud = spot * 0.6 + way * 3.0;
    float veil = valueNoise(cloud + 256.0 * 2.0 * hour) * valueNoise(cloud * 2.3 - 256.0 * 3.0 * hour + 40.0);
    vec3 color = vec3(0.006, 0.020, 0.030) + vec3(0.06, 0.22, 0.30) * veil * veil * 2.0;
    // Nebula in two depths that curls around itself, violet behind magenta
    vec2 deep = spot * 0.35 + way * 5.5;
    vec2 curl = valueNoise2(deep * 0.9 + 256.0 * hour) - 0.5;
    float swirl = valueNoise(deep + 2.2 * curl + 90.0);
    float core = valueNoise(cloud * 0.8 - 1.8 * curl.yx + 30.0);
    color += vec3(0.30, 0.09, 0.62) * (sqr(sqr(swirl)) * 1.1);
    color += vec3(0.62, 0.07, 0.34) * (sqr(sqr(core)) * swirl * 1.2);
    // The rim glows when the eye almost looks along the surface
    float facing = abs(dot(direction, normal));
    color += vec3(0.20, 0.08, 0.42) * (0.5 * sqr(sqr(1.0 - facing)));

    for (int i = 0; i < 9; i++) {
        float depth = 0.35 + 0.22 * float(i * i);
        mat2 turn = rotation(2.1 * float(i));
        vec2 p = turn * (spot + way * depth) * (2.6 / (1.0 + 0.16 * depth));
        p.y += 128.0 * float(12 - i) * hour;
        vec2 cell = floor(p);
        ivec2 name = ivec2(int(cell.x), int(mod(cell.y, 128.0))) + 311 * i;
        vec3 dice = random3(name);
        if (dice.z > 0.75) {
            continue;
        }
        vec2 offset = p - cell - (0.15 + 0.7 * dice.xy);
        float wide = 0.016 + 0.034 * sqr(random(name + 57));
        float star = exp(-dot(offset, offset) / (wide * wide));
        vec3 hue = mix(vec3(0.25, 0.95, 0.85), vec3(0.70, 0.45, 1.00), random(name + 91));
        color += mix(hue, vec3(1.0), 0.35) * (star * 7.0 / (1.0 + 0.5 * depth));
    }
    return color * EMISSION_STRENGTH;
}


//////////////////// Nether ////////////////////

// Bright threads along the middle of the noise
float threads(vec2 p) {
    return 1.0 - abs(2.0 * valueNoise(p) - 1.0);
}

// The rift inside of an obsidian frame: a wormhole at the bottom, embers in front of it and four layers of energy
// that end right at the surface. edge is 1 next to the frame. Returns radiance.
vec3 netherRift(vec3 scene, vec3 normal, float edge) {
    vec3 direction = normalize(scene);
    bool turned = abs(normal.x) > 0.5;
    vec3 world = scene + cameraPosition;
    vec2 spot = turned ? world.zy : world.xy;
    vec2 way = turned ? direction.zy : direction.xy;
    float steep = max(abs(dot(direction, normal)), 0.12);
    way /= steep;
    float away = abs(dot(scene, normal));
    float hour = frameTimeCounter / 3600.0;
    float time = 256.0 * hour;

    // The tunnel is so deep that its end always lies straight ahead
    vec2 q = way * (away + 3.0);
    float r = length(q);
    vec2 arm = rotation(1.7 * log(r + 0.25) - TAU * fract(110.0 * hour)) * q;
    vec2 bend = valueNoise2(arm * 0.8 + 3.0 * time) - 0.5;
    float wide = threads(arm * 0.55 + 0.9 * bend + 20.0);
    float thin = threads(arm * 1.45 - 1.2 * bend + 60.0);
    vec3 color = vec3(0.010, 0.005, 0.050);
    color += vec3(0.10, 0.03, 0.55) * sqr(sqr(wide));
    color += vec3(0.80, 0.10, 0.62) * (sqr(sqr(thin)) * wide * wide);
    color += vec3(0.42, 0.10, 0.90) * (0.5 * exp(-1.6 * r * r));

    // Sparks of the Nether, they rise slowly at the far end
    for (int i = 0; i < 2; i++) {
        vec2 p = rotation(0.5 * float(i)) * (spot + way * (2.6 + 1.5 * float(i))) * (1.5 + 0.5 * float(i));
        p.y -= 128.0 * float(9 + 4 * i) * hour;
        vec2 cell = floor(p);
        ivec2 name = ivec2(int(cell.x), int(mod(cell.y, 128.0))) + 211 * i;
        vec3 dice = random3(name);
        if (dice.z < 0.45) {
            vec2 offset = p - cell - (0.2 + 0.6 * dice.xy);
            float blink = 0.55 + 0.45 * sin(flickerSpeed(3.0 + 4.0 * dice.x) * frameTimeCounter + TAU * dice.y);
            float spark = exp(-dot(offset, offset) * 900.0) + 0.10 * exp(-dot(offset, offset) * 70.0);
            color += vec3(1.00, 0.26, 0.04) * (spark * blink * 4.0);
        }
    }

    // Filaments, violet in the depth and magenta close to the surface
    for (int i = 3; i >= 0; i--) {
        float depth = 0.10 + 0.22 * float(i * i) * 0.8 + 0.12 * float(i);
        vec2 p = rotation(0.8 * float(i)) * (spot + way * depth) * (1.15 - 0.13 * float(i)) + 37.0 * float(i);
        vec2 curl = valueNoise2(p * 0.8 + vec2(3.0, -4.0) * time) - 0.5;
        float line = threads(p * vec2(1.5, 1.0) + 1.5 * curl + vec2(-2.0, 5.0) * time);
        float cover = smoothstep(0.45, 0.75, valueNoise(p * 0.6 - 2.0 * time + 11.0));
        line = sqr(sqr(line));
        vec3 hue = mix(vec3(0.95, 0.16, 0.78), vec3(0.28, 0.07, 1.00), float(i) / 3.0);
        color *= 1.0 - 0.25 * cover * line;
        color += hue * (line * line * line * 1.6 + 0.04 * line) * cover;
    }

    // Plasma where the rift touches the frame
    if (edge > 0.0) {
        float arc = threads(spot * 2.6 + (valueNoise2(spot * 3.1 + 24.0 * time) - 0.5) * 1.6 + vec2(17.0, -23.0) * time);
        arc = sqr(sqr(arc));
        color += mix(vec3(0.42, 0.07, 0.95), vec3(1.00, 0.50, 1.00), arc * arc) * (edge * (0.35 + 2.6 * arc * arc));
    }
    return color * (0.88 + 0.24 * valueNoise(vec2(22.0 * time, 7.5)));
}

#endif
