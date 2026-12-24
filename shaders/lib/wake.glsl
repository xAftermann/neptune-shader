// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Waves that the player leaves on the water: the ring of a jump, the wake of a boat. Needs common, noise, packing and water.
// The loaders only tell where the camera is and how it moves, so nobody else can make waves.
//
// INTERACTIVE_WATER_PHYSICS 2 solves the wave equation on a square grid in a free corner of colortex7.
// Cells stand still in the world, the square moves with the camera in whole cells.
// x height, y speed of the surface, z foam
//
// Four pixels next to the light of the frame remember the body:
// 7   y level of the water, z contact from 1 to 0, x belongs to lens.glsl
// 8   way from the eye to the camera, w number of the frame
// 9   smooth velocity in x and z, y is 1 while the history is intact
// 10  splash: place in x and y (repeats every 64 blocks), seconds since then in z, strength in w

const float wakeCell = 0.25;
// Blocks per second. A boat does 8, that opens its wake about as wide as a real one.
const float wakeSpeed = 3.0;

// Pixels on one side of the square, 64 blocks from 1080 lines on
int wakeSide() {
    ivec2 room = ivec2(screenSize * 0.25) - 8;
    return clamp(min(room.x, room.y) / 2 * 2, 16, 256);
}

ivec2 wakeCorner() {
    return ivec2(screenSize * vec2(0.25, 0.75)) + 3;
}

// The grid in colortex7 belongs to the last frame until composite has written a new one
#ifdef FRESH_WAKE
vec3 wakeMiddle = cameraPosition;
#else
vec3 wakeMiddle = previousCameraPosition;
#endif

#if INTERACTIVE_WATER_PHYSICS == 2

vec4 wakeGrid(vec2 spot) {
    float side = float(wakeSide());
    vec2 p = spot / wakeCell + 0.5 * side;
    if (clamp(p, vec2(1.0), vec2(side - 1.0)) != p) {
        return vec4(0.0);
    }
    return textureLod(colortex7, (vec2(wakeCorner()) + p) / vec2(textureSize(colortex7, 0)), 0.0);
}

// Height in x, slope in y and z, foam in w
vec4 wakeShape(vec3 scene) {
    vec2 spot = scene.xz + cameraPosition.xz - wakeMiddle.xz + fract(wakeMiddle.xz / wakeCell) * wakeCell;
    vec4 middle = wakeGrid(spot);
    vec2 step = vec2(wakeCell, 0.0);
    float right = wakeGrid(spot + step.xy).x;
    float left = wakeGrid(spot - step.xy).x;
    float front = wakeGrid(spot + step.yx).x;
    float back = wakeGrid(spot - step.yx).x;
    float height = 0.5 * middle.x + 0.125 * (right + left + front + back);
    return vec4(height, vec2(right - left, front - back) / (2.0 * wakeCell), middle.z);
}

#elif INTERACTIVE_WATER_PHYSICS == 1

// The same picture drawn with curves. It knows nothing of the way that the boat took, only of its speed right now.
float wakeCurve(vec2 p, vec2 velocity, vec4 splash, vec2 world, out float foam) {
    foam = 0.0;
    float height = 0.0;
    float speed = length(velocity);
    if (speed > 0.4) {
        vec2 way = velocity / speed;
        float behind = -dot(p, way);
        float beside = abs(dot(p, vec2(-way.y, way.x)));
        float power = min(speed / 6.0, 1.3);
        float fade = exp(-max(behind, 0.0) / (2.0 + 1.3 * speed)) * smoothstep(-0.8, 0.8, behind);
        float arm = beside - 0.36 * behind - 0.35;
        height += 0.13 * power * fade * cos(4.6 * arm) * exp(-1.6 * arm * arm);
        // Waves across the way, only between the two arms
        height += 0.045 * power * fade * sin(2.4 * behind) * smoothstep(0.3, -0.6, arm);
        foam = 0.65 * smoothstep(2.5, 7.0, speed) * fade * exp(-6.0 * arm * arm);
    }
    if (splash.w > 0.0 && splash.z < 4.0) {
        vec2 gap = world - splash.xy;
        float away = length(gap - 64.0 * round(gap / 64.0));
        float ring = away - wakeSpeed * splash.z;
        float power = splash.w * exp(-1.1 * splash.z) / sqrt(1.0 + away);
        height += 0.30 * power * cos(4.0 * ring) * exp(-1.2 * ring * ring);
        foam = max(foam, 0.6 * saturate(1.6 * power) * exp(-5.0 * ring * ring));
    }
    return height;
}

vec4 wakeShape(vec3 scene) {
    vec4 body = texelFetch(colortex7, lightTexel(8), 0);
    vec2 velocity = texelFetch(colortex7, lightTexel(9), 0).xz;
    vec4 splash = texelFetch(colortex7, lightTexel(10), 0);
    vec2 p = scene.xz + cameraPosition.xz - wakeMiddle.xz + body.xz;
    vec2 world = scene.xz + cameraPosition.xz;
    velocity *= saturate(2.0 * texelFetch(colortex7, lightTexel(7), 0).z);
    float foam;
    float none;
    const float step = 0.12;
    float height = wakeCurve(p, velocity, splash, world, foam);
    float right = wakeCurve(p + vec2(step, 0.0), velocity, splash, world + vec2(step, 0.0), none);
    float front = wakeCurve(p + vec2(0.0, step), velocity, splash, world + vec2(0.0, step), none);
    return vec4(height, vec2(right - height, front - height) / step, foam);
}

#endif

// Everything at one point of a water surface, zero for other ponds above or below
vec4 wakeAt(vec3 scene) {
#if INTERACTIVE_WATER_PHYSICS > 0
    float level = texelFetch(colortex7, lightTexel(7), 0).y;
    float gap = abs(scene.y + cameraPosition.y - level);
    if (gap > 0.7 || dot(scene.xz, scene.xz) > 2400.0) {
        return vec4(0.0);
    }
    return wakeShape(scene) * smoothstep(0.7, 0.5, gap);
#else
    return vec4(0.0);
#endif
}

// How far the mesh moves up or down. Crests stay low, or they would stand above the blocks of the shore.
float wakeLift(vec3 scene) {
    return clamp(wakeAt(scene).x, -0.32, 0.17);
}

// Where the foam covers the water. The bubbles are fixed to the world and tear into a thin net while they get fewer.
float wakeFoam(vec2 spot, float foam, float wide) {
    if (foam < 0.02) {
        return 0.0;
    }
    vec2 bend = valueNoise2(spot * 2.3) - 0.5;
    float net = abs(valueNoise(spot * 4.0 + bend * 1.6) * 2.0 - 1.0);
    net = min(net, abs(valueNoise(spot * 9.5 + bend * 3.0 + 31.0) * 2.0 - 1.0) + 0.12);
    float bubbles = valueNoise(spot * 27.0);
    float holes = net + 0.35 * (bubbles - 0.5) * smoothstep(0.05, 0.01, wide);
    float soft = 0.10 + saturate(3.0 * wide);
    return smoothstep(foam + soft, foam - soft, holes + 0.08) * saturate(2.5 * foam) * (0.72 + 0.28 * bubbles);
}


//////////////////// The body ////////////////////

// Only composite needs this part, it moves the waves on by one frame
#if defined WAKE_STEP && INTERACTIVE_WATER_PHYSICS > 0

#ifdef VERTEX

flat out vec4 wakeBody;    // eye in x, y, z as seen from the camera, w radius of the hull
flat out vec4 wakeMotion;  // velocity in x and z, y force of the hull, w slow rocking
flat out vec4 wakeWater;   // level, contact, kick of a jump, 1 when the old grid is worthless
flat out vec4 wakeSplash;

// Is there water at the feet? Looks at 60 points of the picture. Height of the surface in x, 1 in y when it was found,
// 1 in z for dry ground.
vec3 findWater(vec3 eye) {
    vec3 found = vec3(0.0);
    float best = 3.2;
    for (int i = 0; i < 60; i++) {
        ivec2 pixel = ivec2((vec2(i % 10, i / 10) + 0.5) / vec2(10.0, 6.0) * vec2(1.0, 0.75) * viewSize);
        float depth = texelFetch(depthtex0, pixel, 0).r;
        if (depth >= 1.0 || isHand(depth)) {
            continue;
        }
        vec3 scene = viewToScene(screenToView(vec3((vec2(pixel) + 0.5) * pixelSize, depth)));
        float away = length(scene.xz - eye.xz);
        if (away > best) {
            continue;
        }
        Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
        float height = scene.y + cameraPosition.y;
        if (s.material == WATER && abs(s.flatNormal.y) > 0.9) {
            // Still water stands 8/9 of a block high, waves move it a little
            float level = floor(height - 0.3888889) + 0.8888889;
            if (abs(height - level) < 0.35) {
                found.xy = vec2(level, 1.0);
                best = away;
            }
        } else if (s.material < WATER && !isBeing(s.material) && away < 1.4 && abs(scene.y - eye.y + 1.62) < 0.3) {
            found.z = 1.0;
        }
    }
    return found;
}

// Very small steps get lost in a half float, they only arrive now and then
float dropSlowly(float value, float amount) {
    const float grain = 0.002;
    float part = amount >= grain ? amount : random(ivec2(frameCounter & 4095, 91)) * grain < amount ? grain : 0.0;
    return max(value - part, 0.0);
}

void prepareWake(bool cut) {
    float time = clamp(frameTime, 0.0005, 0.1);
    vec4 water = texelFetch(colortex7, lightTexel(7), 0);
    vec4 last = texelFetch(colortex7, lightTexel(8), 0);
    vec2 smoothed = texelFetch(colortex7, lightTexel(9), 0).xz;
    vec4 splash = texelFetch(colortex7, lightTexel(10), 0);
    bool was = texelFetch(colortex7, lightTexel(6), 0).w > 0.75;
    bool now = isEyeInWater == 1;
    vec3 eye = vec3(0.0);
#ifdef IS_IRIS
    // In third person the player is somewhere in front of the camera
    eye = -relativeEyePosition;
#endif
    vec3 velocity = (eye + last.xyz + cameraPosition - previousCameraPosition) / time;
    if (cut) {
        velocity = vec3(0.0);
        smoothed = vec2(0.0);
        water = vec4(0.0);
        splash = vec4(0.0);
        was = now;
    }
    float height = eye.y + cameraPosition.y;
    float before = height - velocity.y * time;
    float level = water.y;
    float contact = water.z;
    vec3 found = findWater(eye);
    if (now != was) {
        // The eye went through the surface, so it must be right here
        level = floor(max(height, before) - 0.8888889) + 0.8888889;
        contact = 1.0;
    } else if (found.y > 0.5) {
        level = found.x;
        contact = 1.0;
    } else if (!now) {
        contact = dropSlowly(contact, time * (found.z > 0.5 ? 4.0 : 0.25));
    }
    if (abs(height - level) > 8.0) {
        contact = 0.0;
    }

    // The feet are 1.62 below the eye, in a boat they hang in the water as well
    float feet = height - 1.62;
    bool wet = contact > 0.0 && feet < level;
    bool landed = wet && before - 1.62 >= level;
    float kick = 0.0;
    splash.z = min(splash.z + time, 60.0);
    if (contact > 0.0 && (landed || (now && !was && splash.z > 0.6)) && velocity.y < -0.8) {
        kick = min(-velocity.y / 11.0, 1.6);
        vec2 place = eye.xz + cameraPosition.xz;
        splash = vec4(place - 64.0 * floor(place / 64.0), 0.0, kick);
    }
    smoothed = mix(smoothed, velocity.xz, 1.0 - exp(-12.0 * time));
    float speed = length(smoothed);
    if (speed > 14.0) {
        smoothed *= 14.0 / speed;
    }
    // Deep below the surface nothing reaches it any more
    float touch = wet ? smoothstep(1.3, 0.2, level - height) : 0.0;
    wakeBody = vec4(eye, mix(0.42, 0.72, smoothstep(3.5, 7.5, speed)));
    wakeMotion = vec4(smoothed.x, touch * min(speed * speed / 8.0, 9.0), smoothed.y, touch * smoothstep(1.0, 0.2, speed));
    wakeWater = vec4(level, wet || found.y > 0.5 || now ? contact : min(contact, 0.99), kick, cut ? 1.0 : 0.0);
    wakeSplash = splash;
}

#else

flat in vec4 wakeBody;
flat in vec4 wakeMotion;
flat in vec4 wakeWater;
flat in vec4 wakeSplash;

vec4 rememberWake(int index) {
    if (index == 8) {
        return vec4(-wakeBody.xyz, float(frameCounter % 1001));
    }
    if (index == 9) {
        return vec4(wakeMotion.x, 1.0 - wakeWater.w, wakeMotion.z, 0.0);
    }
    return wakeSplash;
}

#if INTERACTIVE_WATER_PHYSICS == 2

ivec2 wakeShift;

vec4 oldWake(ivec2 cell) {
    int side = wakeSide();
    cell += wakeShift;
    if (cell.x < 0 || cell.y < 0 || cell.x >= side || cell.y >= side) {
        return vec4(0.0);
    }
    return texelFetch(colortex7, wakeCorner() + cell, 0);
}

// One step of the wave equation. The speed of the surface follows its curvature, the height follows the speed.
vec4 stepWake(ivec2 cell) {
    if (wakeWater.w > 0.5) {
        return vec4(0.0);
    }
    // Slower than 20 frames the waves slow down, longer steps would blow them up
    float time = clamp(frameTime, 0.0005, 0.05);
    wakeShift = ivec2(floor(cameraPosition.xz / wakeCell) - floor(previousCameraPosition.xz / wakeCell));
    vec4 old = oldWake(cell);
    vec4 right = oldWake(cell + ivec2(1, 0));
    vec4 left = oldWake(cell - ivec2(1, 0));
    vec4 front = oldWake(cell + ivec2(0, 1));
    vec4 back = oldWake(cell - ivec2(0, 1));
    float cross = right.x + left.x + front.x + back.x;
    float corners = oldWake(cell + ivec2(1, 1)).x + oldWake(cell + ivec2(-1, 1)).x
                  + oldWake(cell + ivec2(1, -1)).x + oldWake(cell - ivec2(1, 1)).x;
    float curve = (4.0 * cross + corners - 20.0 * old.x) / (6.0 * wakeCell * wakeCell);
    float speed = old.y + wakeSpeed * wakeSpeed * curve * time;

    // The hull pushes the water down and shoves it aside at the bow
    vec2 spot = (vec2(cell) + 0.5 - 0.5 * float(wakeSide())) * wakeCell - fract(cameraPosition.xz / wakeCell) * wakeCell;
    vec2 gap = spot - wakeBody.xz;
    float ball = dot(gap, gap) / (wakeBody.w * wakeBody.w);
    float hull = exp(-ball);
    float pace = length(wakeMotion.xz);
    vec2 way = wakeMotion.xz / max(pace, 0.01);
    speed += time * wakeMotion.y * hull * (7.5 * dot(way, gap) / wakeBody.w + 4.0 * (ball - 1.0));
    float turns = floor(0.55 * 3600.0);
    speed += time * wakeMotion.w * hull * 0.45 * sin(TAU * fract(turns * frameTimeCounter / 3600.0));
    if (wakeWater.z > 0.0) {
        // A jump presses a hollow into the water, what was in it goes up around it
        float size = 0.55 + 0.25 * wakeWater.z;
        float round = dot(gap, gap) / (size * size);
        speed += 6.0 * wakeWater.z * (round - 1.0) * exp(-round);
    }

    // Waves die out on their own, and quickly near the border, so none comes back from there
    float side = float(wakeSide());
    vec2 room = min(vec2(cell) + 0.5, side - 0.5 - vec2(cell));
    float border = sqr(saturate(1.0 - min(room.x, room.y) / 20.0));
    speed *= exp(-(0.55 + 14.0 * border) * time);
    speed = clamp(speed, -9.0, 9.0);
    float height = clamp((old.x + speed * time) * exp(-(0.30 + 9.0 * border) * time), -0.8, 0.8);

    // Steep water breaks
    float slope = length(vec2(right.x - left.x, front.x - back.x)) / (2.0 * wakeCell);
    float foam = mix(old.z, 0.25 * (right.z + left.z + front.z + back.z), 1.0 - exp(-1.5 * time));
    foam *= exp(-0.75 * time);
    foam = max(foam - 0.02 * time, 0.75 * smoothstep(0.14, 0.75, slope) * saturate(1.2 - border));
    // Churned water right behind a fast hull
    foam = max(foam, 0.48 * smoothstep(4.5, 8.0, pace) * exp(-2.5 * dot(gap + 0.8 * way, gap + 0.8 * way)) * step(0.1, wakeMotion.y));
    vec2 state = vec2(height, speed);
    state *= vec2(greaterThan(abs(state), vec2(2e-5)));
    return vec4(state, foam < 0.004 ? 0.0 : min(foam, 1.0), 1.0);
}

#endif
#endif
#endif
