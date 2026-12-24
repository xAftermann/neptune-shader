// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Reflections of the things on the screen, and of the blocks around the camera that are not on it.
// Needs common, packing, forward and gbuffer.

#ifdef FRAGMENT

// Follows a reflected ray through the depth buffer. Result: place on the screen in xy, way of the ray in blocks in z
// and in w how much the hit can be trusted, 0 is a miss.
vec4 traceScreen(vec3 view, vec3 direction, float noise) {
    float away = -view.z;
    // Never walk behind the camera
    float reach = max(far, 128.0) * 1.5;
    reach = direction.z > 0.0 ? min(reach, 0.95 * away / direction.z) : reach;
    vec3 end = view + direction * reach;
    vec2 start = viewToScreen(view).xy;
    vec2 way = viewToScreen(end).xy - start;
    way += vec2(equal(way, vec2(0.0))) * 1e-7;
    // Only the part inside of the picture
    vec2 border = max(-start / way, (1.0 - start) / way);
    float last = min(1.0, min(border.x, border.y));
    if (last <= 0.0) {
        return vec4(0.0);
    }

    // One divided by the depth is a straight line on the screen
    vec2 slope = vec2(1.0 / away, 1.0 / -end.z);
    float first = min(1.5 / max(length(way * viewSize), 1e-3), last);
    float before = 0.0;
    float awayBefore = away;
    for (int i = 0; i < SSR_STEPS; i++) {
        float x = (float(i) + noise) / float(SSR_STEPS);
        float t = first + (last - first) * x * mix(x, 1.0, 0.35);
        float ray = 1.0 / mix(slope.x, slope.y, t);
        float found = solidAway(ivec2((start + way * t) * viewSize));
        float behind = ray - found;
        // As thick as the last step was long, everything else is something in front of the ray
        float thick = abs(ray - awayBefore) + 0.25 + 0.02 * found;
        if (behind > 0.002 * found && behind < thick) {
            // Close in on the hit
            float low = before;
            float high = t;
            for (int j = 0; j < 5; j++) {
                float middle = 0.5 * (low + high);
                float gap = 1.0 / mix(slope.x, slope.y, middle) - solidAway(ivec2((start + way * middle) * viewSize));
                low = gap > 0.0 ? low : middle;
                high = gap > 0.0 ? middle : high;
            }
            vec2 spot = start + way * high;
            found = solidAway(ivec2(spot * viewSize));
            ray = 1.0 / mix(slope.x, slope.y, high);
            if (abs(ray - found) < 0.15 + 0.03 * found + 0.1 * thick) {
                vec2 edge = smoothstep(vec2(0.0), vec2(0.08), min(spot, 1.0 - spot));
                return vec4(spot, abs(ray - away) / max(abs(direction.z), 0.05), edge.x * edge.y);
            }
        }
        before = t;
        awayBefore = ray;
    }
    return vec4(0.0);
}

#ifdef WALL_BOX

uniform usampler3D walls;

// Follows a ray from block to block through the box of lampfield.glsl. rgb is the light of what it meets, a how sure.
// start lies in front of the mirror, the cell around it does not count.
vec4 traceWalls(vec3 start, vec3 ray, vec2 uv) {
    vec3 p = fieldPlace(start);
    ivec3 cell = ivec3(floor(p));
    if (!inField(cell)) {
        return vec4(0.0);
    }
    ray += vec3(equal(ray, vec3(0.0))) * 1e-6;
    vec3 forth = step(0.0, ray);
    for (int i = 0; i < 80; i++) {
        // To the next wall of the block, or of the open room or hall around it
        int size = texelFetch(walls, hallCell(cell), 0).r == 0u ? 16 : texelFetch(walls, roomCell(cell), 0).r == 0u ? 4 : 1;
        ivec3 low = cell / size * size;
        vec3 next = (vec3(low) + forth * float(size) - p) / ray;
        bvec3 side = next.x < next.y && next.x < next.z ? bvec3(true, false, false)
            : next.y < next.z ? bvec3(false, true, false) : bvec3(false, false, true);
        vec3 axis = vec3(side);
        float t = dot(axis, next);
        ivec3 beyond = low + ivec3(forth * float(size + 1)) - 1;
        cell = ivec3(mix(vec3(clamp(ivec3(floor(p + ray * t)), low, low + size - 1)), vec3(beyond), axis));
        if (!inField(cell)) {
            break;
        }
        uint data = texelFetch(walls, cell, 0).r;
        if (data == 0u) {
            continue;
        }
        vec3 normal = axis * (1.0 - 2.0 * forth);
        if (normal.y > 0.5) {
            uint top = texelFetch(walls, cell + ivec3(0, fieldSize.y, 0), 0).r;
            data = top == 0u ? data : top;
        }
        Wall wall = unpackWall(data);
        vec3 scene = start + ray * t;
        vec3 world = scene + cameraPosition;
        KeyLight key = frameKey();
        float slant = max(dot(normal, key.direction), 0.0);
        vec3 light = skyLight(frameSky(world, normal), normal) * skyAccess(wall.light.y) + minimumLight();
        light += lampColor(uv, scene, normal) * (lampFalloff(wall.light.x) * lampPower);
        light += slant > 0.0 ? key.color * frameShadow(scene + normal * 0.06, key, wall.light.y) * slant : vec3(0.0);
        vec3 base = toLinear(wall.color);
        light = base * light + glowLight(base, wall.lamp ? 0.35 : 0.0);
        return vec4(light, fieldShare(scene));
    }
    return vec4(0.0);
}

#endif

// Sky with clouds from the panorama of the last frame, for everything that is not on the screen
vec3 mirrorSky(vec3 direction) {
    return textureLod(colortex7, skyUv(direction), 0.0).rgb;
}

#endif
