// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Distant water of Distant Horizons, written like near water so that composite1 treats both the same

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/materials.glsl"
#include "/lib/forward.glsl"

#ifdef VERTEX

out vec2 light;
out vec4 tint;
out vec3 scene;
flat out vec3 flatNormal;
flat out int material;

void main() {
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = viewToScene(view);
    flatNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);
    material = TRANSLUCENT;
#ifdef DISTANT_HORIZONS
    material = dhMaterialId == DH_BLOCK_WATER ? WATER : TRANSLUCENT;
#endif
    prepareForward();
}

#else

in vec2 light;
in vec4 tint;
in vec3 scene;
flat in vec3 flatNormal;
flat in int material;

layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outSurface;

void main() {
    stayInside();
    float away = length(scene);
    vec2 noise = blueNoise2(ivec2(gl_FragCoord.xy), ditherFrame);
    // Near water ends in front of the last chunks. Solid blocks of the game are in another depth buffer.
    float depth = texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).r;
    if (length(scene.xz) < far * mix(0.82, 0.94, noise.x) || (depth < 1.0 && linearDepth(depth) < -sceneToView(scene).z)) {
        discard;
    }
    vec3 v = -scene / away;
    vec3 world = scene + cameraPosition;
    vec3 face = dot(flatNormal, v) < 0.0 ? -flatNormal : flatNormal;
    KeyLight key = frameKey();
    vec3 shade = frameShadow(scene, key, light.y);

    if (material == WATER) {
        vec4 wave = waterNormal(world, face, 1.0, pixelWidth(away, dot(face, v)));
        float back = dot(wave.xyz, v);
        wave.xyz = back < 0.02 ? normalize(wave.xyz + v * (0.02 - back)) : wave.xyz;
        Material film = Material(vec3(0.0), vec3(0.02), wave.w, wave.w * wave.w, 0.0, 0.0, 0.0);
        vec3 share = reflectedShare(max(dot(wave.xyz, v), 0.02), film.roughness);
        vec3 sparkle = min(key.color * highlight(film, share, wave.xyz, v, key.direction, keySize), vec3(400.0));
        sparkle = dot(wave.xyz, key.direction) > 0.0 ? sparkle : vec3(0.0);
        outColor = vec4(sparkle * shade, 0.0);
        outSurface = packSurface(wave.xyz, faceCode(face), light, packWater(tint.rgb, noise), WATER);
        return;
    }

    // Everything else, mostly ice and glass
    vec3 base = toLinear(tint.rgb);
    vec3 around = skyLight(frameSky(world, face), face) * skyAccess(light.y) + frameLamps(light.x, world) * lampPower + minimumLight();
    vec3 result = base * (around + key.color * shade * (0.2 + 0.6 * saturate(dot(face, key.direction))));
    outColor = vec4(result * tint.a, tint.a);
    outSurface = packSurface(face, faceCode(face), light, 1.0, TRANSLUCENT);
}

#endif
