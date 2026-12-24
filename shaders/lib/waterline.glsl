// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// The surface of the water while it runs through the middle of the picture.
// The game only knows above and below, this finds the line between them. Needs common, packing, noise, water and wake.
//
// INVARIANT: surfaceLift moves a point exactly like the vertex shader of program/water.glsl moves the mesh.
// INVARIANT: only a level face of water counts, and only where the game agrees: under water the surface is above the eye,
// in air below it. The walls of water next to glass, leaves and ice stand at every height, taking one of them for the
// surface drew the whole picture dry for a frame at every block on the way up.

#ifdef VERTEX

flat out float waterline;
flat out vec4 waveCorners;

// Everything that moves the mesh of the water at a point next to the camera
float surfaceLift(vec2 spot, float level) {
    vec3 scene = vec3(spot.x, level, spot.y);
    float calm = eyeCalm(scene);
    return calm > 0.0 ? (waveOffset(cameraPosition.xz + spot).y + wakeLift(scene)) * calm : 0.0;
}

// Height of the surface below or above the camera, 1000 when it is not close.
// Still water stands 8/9 of a block high. The depth buffer has to show such a surface right next to the eye.
void findWaterline() {
    waterline = 1000.0;
    waveCorners = vec4(0.0);
    float level = floor(cameraPosition.y) + 0.88888889 - cameraPosition.y;
    bool under = isEyeInWater == 1;
    if (isEyeInWater > 1 || abs(level) > 0.16 || (under ? level < -0.02 : level > 0.02)) {
        return;
    }
    float reach = under ? 6.0 : 1.5;
    for (int i = 0; i < 40; i++) {
        float angle = 0.78539816 * float(i & 7);
        float away = 0.15 * exp2(1.3 * float(i >> 3));
        vec3 spot = vec3(cos(angle) * away, level, sin(angle) * away);
        spot.y += surfaceLift(spot.xz, level);
        vec3 view = sceneToView(spot);
        if (view.z > -0.06) {
            continue;
        }
        vec2 uv = viewToScreen(view).xy;
        if (uv != saturate(uv)) {
            continue;
        }
        ivec2 pixel = min(ivec2(uv * viewSize), ivec2(viewSize) - 1);
        float depth = texelFetch(depthtex0, pixel, 0).r;
        if (depth >= 1.0 || isHand(depth)) {
            continue;
        }
        Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
        if (s.material != WATER || abs(s.flatNormal.y) < 0.9) {
            continue;
        }
        vec3 found = viewToScene(screenToView(vec3((vec2(pixel) + 0.5) * pixelSize, depth)));
        if (abs(found.y - spot.y) < 0.20 && length(found.xz - spot.xz) < 0.25 + 0.25 * away && length(found) < reach) {
            waterline = level;
            // The mesh only moves its corners, between them the surface is flat
            vec2 corner = -fract(cameraPosition.xz);
            waveCorners = vec4(surfaceLift(corner, level), surfaceLift(corner + vec2(1.0, 0.0), level),
                               surfaceLift(corner + vec2(0.0, 1.0), level), surfaceLift(corner + vec2(1.0), level));
            return;
        }
    }
}

#else

flat in float waterline;
flat in vec4 waveCorners;

// Height of the pixel above the surface, right at the lens
float waterGap(vec2 uv) {
    vec3 lens = viewToScene(screenToView(vec3(uv, 0.0)));
    vec2 part = fract(cameraPosition.xz) + lens.xz;
    vec2 sides = mix(waveCorners.xz, waveCorners.yw, part.x);
    return lens.y - waterline - mix(sides.x, sides.y, part.y);
}

// Does the ray of this pixel start in the water?
bool startsSunken(vec2 uv) {
    return waterline > 999.0 ? isEyeInWater == 1 : waterGap(uv) < 0.0;
}

// The water climbs a little up the glass. Distance to that edge in heights of the screen, below it is negative.
float meniscus(vec2 uv) {
    if (waterline > 999.0) {
        return 1.0;
    }
    float tall = length(screenToView(vec3(0.5, 1.0, 0.0)) - screenToView(vec3(0.5, 0.0, 0.0)));
    return waterGap(uv) / tall;
}

#endif
