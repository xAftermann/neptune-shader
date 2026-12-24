// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Reads the finished G-buffer in the deferred and composite passes.
// Needs common, noise, packing, color, pbr and water.

// Coming back to a world brings old buffers with it, the number of their last frame gives them away
int historyGap() {
    return (frameCounter % 1001 - int(texelFetch(colortex7, lightTexel(8), 0).w + 0.5) + 1001) % 1001;
}

bool historyOld() {
    int gap = historyGap();
    return gap > 8 && gap < 993;
}

// Does the last frame show another place? After a teleport, a respawn or a change of the world nothing of it may stay.
bool historyCut() {
    if (length(cameraPosition - previousCameraPosition) > 16.0) {
        return true;
    }
    // Composite has already judged this frame when it left its own number
    bool judged = historyGap() == 0 && texelFetch(colortex7, lightTexel(9), 0).y < 0.5;
    return judged || historyOld();
}

#ifdef FRAGMENT

// What stands behind a pixel of the screen
struct Spot {
    vec3 view;
    vec3 scene;
    float away;  // blocks along the view axis
    bool sky;
    bool lod;    // drawn by Distant Horizons
};

// Stands for the distance of the sky, the largest value that still fits into a half float is 65504
const float skyAway = 60000.0;

// front is true for the first surface including water and glass, false for the solid world behind it
Spot readSpot(ivec2 pixel, bool front) {
    vec2 uv = (vec2(pixel) + 0.5) * pixelSize;
    float depth = front ? texelFetch(depthtex0, pixel, 0).r : texelFetch(depthtex1, pixel, 0).r;
    Spot spot;
    spot.lod = false;
    spot.sky = depth >= 1.0;
    spot.view = screenToView(vec3(uv, isHand(depth) ? handDepth(depth) : depth));
    spot.away = spot.sky ? skyAway : -spot.view.z;
#ifdef DISTANT_HORIZONS
    float distant = front ? texelFetch(dhDepthTex0, pixel, 0).r : texelFetch(dhDepthTex1, pixel, 0).r;
    if (distant < 1.0) {
        vec3 view = screenToViewFar(vec3(uv, distant));
        // Distant water can lie in front of the last chunks, solid terrain never covers them
        if (spot.sky || (front && -view.z < spot.away && texelFetch(dhDepthTex1, pixel, 0).r > distant)) {
            spot.view = view;
            spot.away = -view.z;
            spot.sky = false;
            spot.lod = true;
        }
    }
#endif
    spot.scene = viewToScene(spot.view);
    return spot;
}

// Only the distance of the solid world. The hand counts as sky, nothing is ever reflected or hidden by it.
float solidAway(ivec2 pixel) {
    float depth = texelFetch(depthtex1, pixel, 0).r;
    if (depth < 1.0) {
        return isHand(depth) ? skyAway : linearDepth(depth);
    }
#ifdef DISTANT_HORIZONS
    depth = texelFetch(dhDepthTex1, pixel, 0).r;
    if (depth < 1.0) {
        return linearDepthFar(depth);
    }
#endif
    return skyAway;
}

// The edge of the loaded world, 0 nearby and 1 where the last blocks stand
float borderFog(vec3 scene) {
#ifdef BORDER_FOG
    float edge = far;
#ifdef DISTANT_HORIZONS
    edge = max(edge, float(dhRenderDistance));
#endif
    float x = linearStep(0.76, 1.0, length(scene.xz) / (edge - 10.0));
    return isEyeInWater == 0 ? x * x * (3.0 - 2.0 * x) : 0.0;
#else
    return 0.0;
#endif
}

// The fog of a pixel ends at the water surface, or else at the solid world. Glass is thin enough to ignore it.
// water is true where the surface in front is water.
Spot fogEnd(ivec2 pixel, out bool water) {
    Spot solid = readSpot(pixel, false);
#ifndef DISTANT_HORIZONS
    if (texelFetch(depthtex0, pixel, 0).r >= texelFetch(depthtex1, pixel, 0).r) {
        water = false;
        return solid;
    }
#endif
    Spot front = readSpot(pixel, true);
    water = front.away < solid.away * 0.9999 && unpackSurface(texelFetch(colortex2, pixel, 0)).material == WATER;
    return water ? front : solid;
}

// Place in the pictures of the last frame. Those stand still on the pixels, so the jitter of this frame that was taken
// out of the position has to come back in. Without it every edge would tremble.
vec2 historyUv(vec3 scene) {
    return previousScreen(scene).xy + 0.5 * taaOffset();
}

vec2 historyUvSky(vec3 direction) {
    return previousScreenSky(direction) + 0.5 * taaOffset();
}

// Was the same solid thing at this place one frame ago? colortex5 remembers the distances.
bool remembered(Spot solid, vec2 before) {
    if (before != saturate(before) || historyCut()) {
        return false;
    }
    float expected = skyAway;
    if (!solid.sky) {
        vec3 view = transform(gbufferPreviousModelView, solid.scene + cameraPosition - previousCameraPosition);
        expected = -view.z;
    }
    float found = texelFetch(colortex5, ivec2(before * screenSize), 0).a;
    return abs(found - expected) < 0.06 * expected + 0.1;
}

// Pixel of the full picture that stands for one of the half resolution passes
ivec2 fullPixel(ivec2 low) {
    return min(low * 2, ivec2(viewSize) - 1);
}

// Rain and snow on a surface. The light pass and the reflections both need exactly the same result.
// Gives back how much of the surface lies under snow.
float soak(inout Surface s, inout Material m, vec3 world, float wide) {
    if (s.material == HAND || s.material == LAVA || s.material == UNLIT) {
        return 0.0;
    }
    float white = 0.0;
#ifndef NETHER
    if (SNOW_COVER > 0.0) {
        bool moves = isBeing(s.material);
        bool thin = s.material == PLANT;
        vec3 snow = snowCover(world, thin ? vec3(0.0, 1.0, 0.0) : s.flatNormal + (s.material == LEAVES ? vec3(0.0, 0.55, 0.0) : vec3(0.0)),
            s.light, moves);
        white = snow.x * (thin ? 0.55 : 1.0);
        if (white > 0.0) {
            m.albedo = mix(m.albedo, vec3(0.80, 0.84, 0.90), white);
            m.f0 = mix(m.f0, vec3(0.02), white);
            m.roughness = mix(m.roughness, 0.78, white);
            m.alpha = m.roughness * m.roughness;
            m.porosity *= 1.0 - white;
            m.emission *= 1.0 - white;
            vec3 top = normalize(s.flatNormal + vec3(snow.y, 0.0, snow.z));
            s.normal = thin || moves ? s.normal : normalize(mix(s.normal, top, white));
        }
    }
#endif
    vec2 wet = rainWetness(world, s.flatNormal, s.light.y, m.porosity);
    if (wet.x <= 0.0) {
        return white;
    }
    bool ground = s.material != PLANT && s.material != LEAVES && !isBeing(s.material);
    wet.y = ground ? wet.y : 0.0;
    addWater(m, wet.x, wet.y);
    if (wet.y > 0.0) {
        vec2 rings = rainRings(world.xz, wide);
        s.normal = normalize(mix(s.normal, s.flatNormal + vec3(rings.x, 0.0, rings.y), wet.y));
    }
    return white;
}

#endif
