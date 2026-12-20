// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Reflections of the things on the screen. Needs common, packing and gbuffer.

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

// Sky with clouds from the panorama of the last frame, for everything that is not on the screen
vec3 mirrorSky(vec3 direction) {
    return textureLod(colortex7, skyUv(direction), 0.0).rgb;
}

#endif
