// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// What water and portals do to the eye itself: drops on the lens, the wave of a dive, the pull of a Nether portal.
// Two pixels of colortex7 next to the light of the frame remember it. Needs common, noise and packing.
//
// first   x drops, y dive, z portal, all of them run from 1 to 0, w is 1.0 below the surface and 0.5 above it
// second  x sway of the picture under water, y and z belong to wake.glsl

#ifdef VERTEX

// Does the camera stand in a portal? The game does not tell, so look for a portal right in front of the eye.
float insidePortal() {
    for (int i = 0; i < 24; i++) {
        ivec2 pixel = ivec2((vec2(i % 6, i / 6) + 0.5) / vec2(6.0, 4.0) * viewSize);
        float depth = texelFetch(depthtex0, pixel, 0).r;
        if (depth >= 1.0 || isHand(depth)) {
            continue;
        }
        Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
        if (s.material == NETHER_PORTAL) {
            vec3 scene = viewToScene(screenToView(vec3((vec2(pixel) + 0.5) * pixelSize, depth)));
            float gap = abs(dot(scene, s.flatNormal));
            if (gap < 0.34 && length(scene) < 1.6) {
                return 1.0;
            }
        }
    }
    return 0.0;
}

#else

// Steps of a half float are too large for one frame of a fast computer, so small amounts only arrive now and then
float lower(float value, float amount) {
    const float grain = 0.002;
    float part = amount >= grain ? amount : random(ivec2(frameCounter & 4095, 77)) * grain < amount ? grain : 0.0;
    return max(value - part, 0.0);
}

// line is true while the surface runs through the picture, whole is false after a jump to another place
vec4 rememberLens(int index, float portal, bool line, bool whole) {
    vec4 old = texelFetch(colortex7, lightTexel(6), 0);
    bool known = whole && old.w > 0.25;
    bool before = old.w > 0.75;
    bool now = isEyeInWater == 1;
    float time = min(frameTime, 0.1);
    if (index == 1) {
        float sway = texelFetch(colortex7, lightTexel(7), 0).x;
        float goal = now && !line ? 1.0 : 0.0;
        return vec4(known ? mix(sway, goal, 1.0 - exp(-4.0 * time)) : goal, 0.0, 0.0, 1.0);
    }
    // Who bobs up and down at the surface has a wet lens all the time. The great splash is only for a real dive, when
    // the drops of the last one are gone, and the sheet of water only runs off after a while below.
    float sunk = saturate(texelFetch(colortex7, lightTexel(7), 0).x);
    float drops = now || !known ? 0.0 : before ? mix(0.55, 1.0, sunk) : lower(old.x, time / 3.2);
    float dive = !known ? 0.0 : now && !before ? max(old.y, smoothstep(0.1, 1.0, 1.0 - old.x)) : lower(old.y, time / 0.45);
    // With the back to the portal nothing of it is on the screen. Who stands still is still inside, who walks is not.
    float gone = 0.08 * time + 0.9 * length(cameraPosition - previousCameraPosition);
    float pull = portal > 0.5 ? min(old.z + max(time / 1.5, 0.002), 1.0) : lower(old.z, gone);
    return vec4(drops, dive, known ? pull : 0.0, now ? 1.0 : 0.5);
}

// Shift of one drop. q runs from -1 to 1 over the drop, a drop turns the picture behind it upside down.
// The shadow at its rim and the glint come back in z.
vec3 waterDrop(vec2 q, float size) {
    float d = dot(q, q);
    if (d >= 1.0) {
        return vec3(0.0);
    }
    float rim = smoothstep(0.45, 1.0, d);
    vec2 glint = q - vec2(-0.35, 0.45);
    return vec3(-q * size * (1.1 + 1.4 * d) * smoothstep(1.0, 0.8, d), 0.35 * exp(-14.0 * dot(glint, glint)) - 0.30 * rim);
}

// All the water on the lens. wet goes from 1 to 0, way is in heights of the screen and y points up.
vec3 lensDrops(vec2 uv, float wet) {
    vec2 spot = uv * vec2(aspectRatio, 1.0);
    vec3 sum = vec3(0.0);
    // In the first moment a whole sheet of water runs off
    float sheet = smoothstep(0.86, 1.0, wet);
    if (sheet > 0.0) {
        float flow = valueNoise(vec2(spot.x * 5.0, spot.y * 1.6 + 9.0 * wet));
        sum.xy += vec2(flow - 0.5, 0.25 * flow) * (0.07 * sheet);
    }
    // Small drops stick where they are and dry up
    vec2 p = spot * 17.0;
    p.x += 7.0 * random(ivec2(int(floor(p.y)), 913));
    ivec2 cell = ivec2(floor(p));
    vec3 dice = random3(cell + 331);
    float size = (0.06 + 0.20 * sqr(random(cell + 77))) * saturate(3.0 * (wet - 0.15 - 1.5 * dice.z));
    if (size > 0.015) {
        sum += waterDrop((p - vec2(cell) - 0.5 - 0.46 * (dice.xy - 0.5)) / size, size / 17.0);
    }
    // Large ones gather and slide down, every column at its own pace
    for (int i = 0; i < 2; i++) {
        float scale = 6.0 + 3.5 * float(i);
        p = spot * vec2(scale, 0.42 * scale) + 17.0 * float(i);
        int column = int(floor(p.x));
        float pace = 0.5 + random(ivec2(column, 57 + i));
        // 3600 is the hour of the timer, after it the pattern starts over
        float fall = floor(pace * 0.42 * 3600.0) / 3600.0 * frameTimeCounter;
        p.y += fall + pace * 31.0;
        cell = ivec2(column, int(floor(p.y)));
        dice = random3(cell + 971 * i);
        float there = saturate(2.0 * (wet - 0.15 - 0.8 * dice.z));
        if (there <= 0.0) {
            continue;
        }
        // They stop for a moment and then run on
        float hold = 0.16 * sin(TAU * fract(fall * 2.0 + dice.x));
        vec2 middle = vec2(0.5 + 0.3 * (dice.x - 0.5), 0.40 + hold);
        vec2 q = p - vec2(cell) - middle;
        q.x += 0.03 * sin(q.y * 9.0 + 20.0 * dice.y);
        size = (0.14 + 0.10 * dice.y) * there;
        // A cell is taller than it is wide, the drop is round with a narrow top
        vec2 ball = vec2(q.x, q.y / 0.42);
        float top = ball.y > 0.0 ? 0.6 : 1.0;
        sum += waterDrop(vec2(ball.x / (size * (1.0 - 0.35 * saturate(ball.y / size))), ball.y * top / size), size / scale);
        // Wet trail behind it
        float trail = smoothstep(0.0, 0.05, q.y) * smoothstep(0.42, 0.05, q.y) * smoothstep(size * 0.55, 0.0, abs(q.x));
        sum.x -= q.x / scale * trail * 0.9 * there;
    }
    return sum;
}

// Puts everything together. state is the first pixel, sway the second one. Returns the shift on the screen,
// light holds the glints in x, the split of the colors in y and the darkness of the portal in z.
vec2 lensShift(vec2 uv, vec4 state, float sway, out vec3 light) {
    light = vec3(0.0);
    vec2 side = vec2(aspectRatio, 1.0);
    vec2 middle = (uv - 0.5) * side;
    float away = length(middle);
    // Nothing may move in from outside of the picture
    vec2 room = 4.0 * uv * (1.0 - uv);
    float inner = saturate(2.5 * min(room.x, room.y));
    vec2 shift = vec2(0.0);
    float hour = TAU * frameTimeCounter / 3600.0;

#if UNDERWATER_DISTORTION > 0
    if (sway > 0.001) {
        const float power = UNDERWATER_DISTORTION == 2 ? 0.0060 : 0.0017;
        vec2 wave = vec2(sin(uv.y * 8.0 + 900.0 * hour) + 0.5 * sin(uv.y * 17.0 - 1500.0 * hour + 6.0 * uv.x),
                         sin(uv.x * 9.0 - 760.0 * hour) + 0.5 * sin(uv.x * 15.0 + 1300.0 * hour + 5.0 * uv.y));
        shift += wave * (power * sway * inner);
    }
#endif
    if (state.y > 0.0) {
        // A ring runs from the middle to the corners and takes the rest of the air with it
        float ring = away - 1.15 * (1.0 - state.y);
        float wave = sin(ring * 26.0) * exp(-30.0 * ring * ring) * state.y;
        shift += middle / max(away, 0.02) * (0.045 * wave * inner);
        light.y += 0.006 * state.y * smoothstep(0.05, 0.6, away);
    }
    if (state.x > 0.0) {
        vec3 drops = lensDrops(uv, state.x);
        shift += drops.xy / side;
        light.x = drops.z;
    }
    if (state.z > 0.0) {
        // A slow vortex that leaves the middle readable
        float pulse = 0.5 + 0.5 * sin(1200.0 * hour);
        float pull = state.z * state.z * (3.0 - 2.0 * state.z);
        float angle = pull * (0.10 + 0.05 * pulse) * smoothstep(0.10, 0.75, away) * sin(5.0 * away - 1800.0 * hour);
        shift += (rotation(angle) * middle - middle) / side * inner;
        light.y += 0.005 * pull * away;
        light.z = pull * (0.75 + 0.25 * pulse);
    }
    return shift;
}

#endif
