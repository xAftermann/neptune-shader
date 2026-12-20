// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Ambient occlusion from the horizon around a pixel. Needs common and gbuffer, made for half resolution.

#ifdef FRAGMENT

// Cosine weighted light of a half slice between the horizon and the normal, both as angles to the view direction
float openArc(float horizon, float tilt) {
    return 0.25 * (cos(tilt) - cos(2.0 * horizon - tilt) + 2.0 * horizon * sin(tilt));
}

// Part of the half sphere above the surface that is free, 1 in the open. normal is in view space.
float openSky(Spot spot, vec3 normal, vec2 noise) {
    const int slices = 2;
    vec3 v = normalize(-spot.view);
    // Reach of the search on the screen, close to the camera it would cover everything
    float reach = min(GTAO_RADIUS * 0.5 * gbufferProjection[1].y / spot.away, 0.28);
    if (reach * viewHeight < 2.0) {
        return 1.0;
    }
    vec2 uv = viewToScreen(spot.view).xy;
    float sum = 0.0;

    for (int i = 0; i < slices; i++) {
        float angle = PI * (float(i) + noise.x) / float(slices);
        vec2 way = vec2(cos(angle), sin(angle));
        // The slice is the plane through the view direction and this line on the screen
        vec3 line = vec3(way, 0.0);
        vec3 side = normalize(line - v * dot(line, v));
        vec3 axis = cross(side, v);
        vec3 inside = normal - axis * dot(normal, axis);
        float size = length(inside);
        if (size < 1e-4) {
            continue;
        }
        float tilt = fastAcos(clamp(dot(inside, v) / size, -1.0, 1.0)) * (dot(inside, side) < 0.0 ? -1.0 : 1.0);

        // Highest thing on both sides, as cosine to the view direction. It starts at the surface itself.
        vec2 floorLine = cos(vec2(tilt + 0.5 * PI, tilt - 0.5 * PI));
        vec2 top = floorLine;
        for (int j = 0; j < GTAO_STEPS; j++) {
            float part = (float(j) + noise.y) / float(GTAO_STEPS);
            part = part * part + 1.5 / (reach * viewHeight);
            vec2 offset = way * (part * reach) * vec2(1.0 / aspectRatio, 1.0);
            for (int k = 0; k < 2; k++) {
                vec2 place = k == 0 ? uv + offset : uv - offset;
                if (place != saturate(place)) {
                    continue;
                }
                ivec2 pixel = min(ivec2(place * viewSize), ivec2(viewSize) - 1);
                float away = solidAway(pixel);
                if (away >= skyAway) {
                    continue;
                }
                vec2 clip = (vec2(pixel) + 0.5) * pixelSize * 2.0 - 1.0 - taaOffset();
                vec3 other = vec3((clip + gbufferProjection[2].xy) / vec2(gbufferProjection[0].x, gbufferProjection[1].y), -1.0) * away;
                vec3 gap = other - spot.view;
                float square = dot(gap, gap);
                float height = dot(gap, v) * inversesqrt(square + 1e-8);
                // Things fade out at the end of the radius, a thin post in front of a far wall covers nothing
                float weight = saturate(1.4 - 1.4 * square / (GTAO_RADIUS * GTAO_RADIUS));
                if (k == 0) {
                    top.x = max(top.x, mix(floorLine.x, height, weight));
                } else {
                    top.y = max(top.y, mix(floorLine.y, height, weight));
                }
            }
        }
        float right = min(fastAcos(min(top.x, 1.0)), tilt + 0.5 * PI);
        float left = max(-fastAcos(min(top.y, 1.0)), tilt - 0.5 * PI);
        sum += size * (openArc(right, tilt) + openArc(left, tilt));
    }
    return saturate(sum / float(slices));
}

#endif
