// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Light for everything that is drawn after the solid blocks: glass, water, particles and translucent mobs.
// The light of the frame comes from colortex7, composite wrote it there one frame earlier.
// deferred1 and composite define FRESH_LIGHT and work it out from the sky.
// Needs all libraries up to lighting, volumetricclouds, netheratmosphere and water.

#ifdef VERTEX

// No array: Iris fills varyings that the vertex shader leaves out, and it cannot do that with arrays
flat out vec3 frameWay;
flat out vec3 frameColor;
flat out vec3 frameAverage;
flat out vec3 frameSlopeX;
flat out vec3 frameSlopeY;
flat out vec3 frameSlopeZ;

void prepareForward() {
    KeyLight key;
    SkyLight sky;
#ifdef FRESH_LIGHT
    prepareSky();
    key = keyLight();
    sky = ambientLight();
#else
    loadLight(key, sky);
#endif
    frameWay = key.direction;
    frameColor = key.color;
    frameAverage = sky.average;
    frameSlopeX = sky.slopeX;
    frameSlopeY = sky.slopeY;
    frameSlopeZ = sky.slopeZ;
#if defined NETHER && !defined FRESH_LIGHT
    prepareSky();
#endif
}

#else

flat in vec3 frameWay;
flat in vec3 frameColor;
flat in vec3 frameAverage;
flat in vec3 frameSlopeX;
flat in vec3 frameSlopeY;
flat in vec3 frameSlopeZ;

KeyLight frameKey() {
    return KeyLight(frameWay, frameColor);
}

// With the glow of the lava below in the Nether
SkyLight frameSky(vec3 world, vec3 normal) {
    SkyLight sky = SkyLight(frameAverage, frameSlopeX, frameSlopeY, frameSlopeZ);
#ifdef NETHER
    sky.average += lavaGlow(world, normal);
#endif
    return sky;
}

// Shadow map, clouds and the water above
Shadow frameShadow(vec3 scene, vec3 face, KeyLight key, bool thin, float level, vec2 noise) {
#ifdef NETHER
    return Shadow(vec3(0.0), 0.4, 0.0);
#else
    Shadow shadow = softShadow(scene, face, dot(face, key.direction), thin, sunAccess(level), noise);
    float guard = caveGuard(level);
    shadow.light *= guard;
    shadow.thickness += 8.0 * (1.0 - guard);
    if (highest(shadow.light) > 0.0) {
        shadow.light *= cloudShadow(scene + cameraPosition, key.direction);
        if (shadow.water > 0.05) {
            shadow.light *= waterClear(plainWater(), shadow.water);
        }
    }
    return shadow;
#endif
}

// The same for small things without a surface, one lookup
vec3 frameShadow(vec3 scene, KeyLight key, float level) {
#ifdef NETHER
    return vec3(0.0);
#else
    float fade = linearStep(0.8, 0.95, length(scene) / shadowDistance);
    vec4 shadow = fade < 1.0 ? quickShadow(sceneToShadow(scene)) : vec4(1.0, 1.0, 1.0, 0.0);
    vec3 light = mix(shadow.rgb, vec3(sunAccess(level)), fade) * caveGuard(level);
    light *= cloudShadow(scene + cameraPosition, key.direction);
    return shadow.a > 0.05 ? light * waterClear(plainWater(), shadow.a) : light;
#endif
}

vec3 frameLamps(float level, vec3 world) {
    vec3 hue = lampColor(gl_FragCoord.xy * pixelSize, world - cameraPosition, vec3(0.0));
    return hue * (lampFalloff(level) * flameFlicker(world, hue));
}

// Light that hits a particle or a drop from all sides
vec3 mistLight(vec3 scene, vec3 v, vec2 light, float forward) {
    KeyLight key = frameKey();
    SkyLight sky = frameSky(scene + cameraPosition, vec3(0.0, 1.0, 0.0));
    vec3 color = sky.average * skyAccess(light.y) + frameLamps(light.x, scene + cameraPosition) * lampPower + minimumLight();
    // Half of it goes on in the same direction, so rain and smoke shine in front of the sun
    float lobe = 0.25 + PI * forward * phase(-dot(v, key.direction), 0.6);
    return color + key.color * frameShadow(scene, key, light.y) * lobe;
}

#endif
