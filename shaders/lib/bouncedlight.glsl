// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Light that one block throws on another, found on the screen. Needs common, noise, packing and gbuffer,
// made for half resolution.

#ifdef FRAGMENT
#ifdef SSGI

const float bounceReach = 12.0;   // blocks

// Walks along one ray. Returns the light of what it hits, as the last finished picture shows it.
// ray is the direction in view space, way the same one in scene space.
vec3 bounceRay(vec3 view, vec3 ray, vec3 way, float noise) {
    float reach = ray.z > 0.0 ? min(bounceReach, 0.9 * -view.z / ray.z) : bounceReach;
    float before = 0.0;
    for (int i = 0; i < SSGI_STEPS; i++) {
        float part = (float(i) + noise) / float(SSGI_STEPS);
        float t = reach * part * part + 0.06;
        vec3 p = view + ray * t;
        vec2 uv = viewToScreen(p).xy;
        if (p.z > -0.05 || uv != saturate(uv)) {
            break;
        }
        ivec2 pixel = min(ivec2(uv * viewSize), ivec2(viewSize) - 1);
        float found = solidAway(pixel);
        float behind = -p.z - found;
        // As thick as the last step was long, a thin post in front of the ray stops nothing
        if (behind > 0.004 * found && behind < 0.3 + (t - before)) {
            Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
            Spot other = readSpot(pixel, false);
            vec2 old = historyUv(other.scene);
            bool turned = s.material != PLANT && dot(s.flatNormal, way) > 0.0;
            if (turned || s.material == LAVA || !remembered(other, old)) {
                return vec3(0.0);
            }
            // The light of lamps already comes from the light map
            float emission = texelFetch(colortex3, pixel, 0).a;
            float dull = emission < 0.998 ? 1.0 - min(emission * 4.0, 1.0) : 1.0;
            return texelFetch(colortex5, ivec2(old * screenSize), 0).rgb * dull;
        }
        before = t;
    }
    return vec3(0.0);
}

vec4 bouncedLight(ivec2 low) {
    ivec2 pixel = fullPixel(low);
    Spot spot = readSpot(pixel, false);
    Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
    if (spot.sky || s.material == HAND || s.material == LAVA || s.material == UNLIT) {
        return vec4(0.0, 0.0, 0.0, 1.0);
    }
    const int rays = 2;
    vec3 start = spot.view + mat3(gbufferModelView) * s.flatNormal * (0.02 + 0.003 * spot.away);
    mat3 frame = frameAround(s.flatNormal);
    vec2 noise = blueNoise2(low, ditherFrame);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < rays; i++) {
        // More rays leave straight up than flat, so each of them counts the same
        vec2 dice = fract(noise + float(i) * vec2(0.5, 0.56984029));
        float angle = TAU * dice.x;
        vec3 way = frame * vec3(sqrt(dice.y) * vec2(cos(angle), sin(angle)), sqrt(1.0 - dice.y));
        sum += bounceRay(start, mat3(gbufferModelView) * way, way, fract(noise.y + 0.61803399 * float(i + 1)));
    }
    sum /= float(rays);
    // One ray that finds the mirror of the sun would leave a white spot for seconds
    sum *= min(1.0, 12.0 / max(highest(sum), 1e-4));

    vec2 before = historyUv(spot.scene);
    if (remembered(spot, before)) {
        sum = mix(textureLod(colortex6, bounceUv(before), 0.0).rgb, sum, 0.06);
    }
    return any(isnan(sum)) || any(isinf(sum)) ? vec4(0.0, 0.0, 0.0, 1.0) : vec4(sum, 1.0);
}

// Full resolution again. Soft over a few pixels, but never across an edge.
vec3 sharpBounce(Spot spot, Surface s, float noise) {
    ivec2 last = ivec2(viewSize * 0.5) - 1;
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 9; i++) {
        float angle = 2.39996323 * float(i) + TAU * noise;
        vec2 shift = vec2(cos(angle), sin(angle)) * (1.9 * sqrt(float(i)));
        ivec2 low = clamp(ivec2(gl_FragCoord.xy * 0.5 + shift), ivec2(0), last);
        ivec2 pixel = fullPixel(low);
        Spot other = readSpot(pixel, false);
        vec3 normal = unpackSurface(texelFetch(colortex2, pixel, 0)).flatNormal;
        float gap = abs(dot(other.scene - spot.scene, s.flatNormal)) / (0.03 + 0.006 * spot.away);
        float alike = exp(-gap * gap) * sqr(sqr(saturate(dot(normal, s.flatNormal)))) + 1e-5;
        sum += vec4(texelFetch(colortex6, low + bounceCorner(), 0).rgb, 1.0) * alike;
    }
    return sum.rgb / sum.a * SSGI_STRENGTH;
}

#endif
#endif
