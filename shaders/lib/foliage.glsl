// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Plants give way to the player. Only for vertex shaders, the shadow pass uses the same code.
// Needs common, noise, water, waving and flame.

#if INTERACTIVE_FOLIAGE > 0

// Eye of the player as seen from the camera, in third person they are apart
vec3 playerEye() {
#ifdef IS_IRIS
    return -relativeEyePosition;
#else
    return vec3(0.0);
#endif
}

// Walking direction, length 0 at rest and nearly 1 in a run. Evens out the small jumps of the frame time.
vec2 playerStride() {
    vec3 way = cameraPosition - previousCameraPosition;
    // A camera behind the player circles around, that is no walk
    if (length(way) > 16.0 || length(playerEye()) > 0.5) {
        return vec2(0.0);
    }
    vec2 speed = way.xz / clamp(frameTime, 0.001, 0.25);
    return speed / sqrt(4.0 + dot(speed, speed));
}

// Way of a vertex that the body pushes aside, w tells how much the body holds the plant.
// scene   position of the vertex relative to the camera
// face    normal of the surface, vines slide along their wall
vec4 brushPlant(int id, vec3 scene, vec3 middle, bool upper, vec3 face) {
    const float power = INTERACTIVE_FOLIAGE == 2 ? 1.0 : 0.45;
    bool rooted = (id >= 100 && id <= 104) || id == 110 || id == 111 || id == 131 || id == 132 || id == 151 || id == 152;
    bool standing = id == 108 || id == 109 || id == 116;
    bool hanging = id == 106 || id == 107 || id == 130;
    if (!rooted && !standing && !hanging) {
        return vec4(0.0);
    }
    // A column cannot tell its ends without the center of the block
    bool known = middle != vec3(0.0);
    if (!rooted && !known) {
        return vec4(0.0);
    }

    vec3 eye = playerEye();
    vec2 apart = scene.xz + (id == 106 ? vec2(0.0) : middle.xz) - eye.xz;
    float far = length(apart);
    if (far > 1.35) {
        return vec4(0.0);
    }
    // Right below the player there is no side to go to, the direction fades out instead of flipping over
    vec2 away = apart / max(far, 0.35);
    float y = scene.y - eye.y;

    if (rooted) {
        float height = known ? saturate(0.5 - middle.y) : upper ? 1.0 : 0.0;
        height += id == 104 || id == 111 ? 1.0 : 0.0;
        // The eye is 1.62 above the feet, a jump lifts them over short grass
        float base = known ? y + middle.y - 0.5 - (id == 104 || id == 111 ? 1.0 : 0.0) : y - height;
        float tip = base + (id == 103 || id == 104 ? 1.9 : 0.9);
        float touch = (1.0 - smoothstep(0.50, 1.35, far)) * linearStep(-1.95, -1.45, tip) * (1.0 - linearStep(-0.10, 0.25, base));
        float reach = id == 100 ? 0.72 : id == 103 || id == 104 ? 0.36 : id == 110 || id == 111 ? 0.34 : 0.55;
        vec2 push = (away * reach + playerStride() * 0.14) * (power * touch * height * (0.7 + 0.3 * height));
        vec3 offset = bendStem(push, height);
        offset.y -= 0.22 * power * touch * height * (1.0 - smoothstep(0.0, 0.7, far));
        return vec4(offset, touch);
    }

    // Columns of several blocks do not know where they begin. A body cannot come closer than 0.8 to a column that
    // starts one step higher, and next to its own root the push is zero at the feet or at the ceiling.
    float touch = 1.0 - smoothstep(0.1, 0.8, far);
    float reach = 0.45;
    if (standing) {
        touch *= id == 109 ? smoothstep(-0.4, 0.6, y) : smoothstep(-1.2, -0.2, y);
        touch *= 1.0 - smoothstep(1.0, 2.5, y);
    } else {
        touch *= 1.0 - smoothstep(-0.7, 0.15, y);
        if (id == 106) {
            away -= face.xz * dot(away, face.xz);
            reach = 0.20;
        }
    }
    vec2 push = away * (power * touch * reach);
    return vec4(push.x, 0.0, push.y, touch);
}

#endif

// Wind and player together, a plant that is held swings less. Flames have their own way.
vec3 plantOffset(int id, vec3 scene, vec3 middle, bool upper, float level, vec3 face) {
    if (isFlame(id, face)) {
        return flameOffset(scene + cameraPosition, middle, upper);
    }
    vec3 offset = windOffset(id, scene + cameraPosition, middle, upper, level);
#if INTERACTIVE_FOLIAGE > 0
    vec4 brush = brushPlant(id, scene, middle, upper, face);
    offset = offset * (1.0 - 0.65 * brush.w) + brush.xyz;
#endif
    return offset;
}
