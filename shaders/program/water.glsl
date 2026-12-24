// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Water, stained glass, ice, slime, honey and the Nether portal.
// Absorption, refraction and reflections need the finished picture, composite1 adds them.
// This pass brings the waves, the sparkle of the sun, the foam and the colored layers.
//
// INVARIANT: the mesh only moves by surface waves times eyeCalm, waterline.glsl repeats the same sum.
// INVARIANT: which side of the surface shows comes from the drawn triangle. gl_FrontFacing cannot tell, the game draws the
// underside as a second, turned quad with the normal of the upper one.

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
#include "/lib/wake.glsl"
#include "/lib/materials.glsl"
#include "/lib/forward.glsl"
#include "/lib/portal.glsl"
#include "/lib/crystal.glsl"

#ifdef VERTEX

in vec2 mc_Entity;
in vec2 mc_midTexCoord;
in vec4 at_tangent;

out vec2 uv;
out vec2 light;
out vec4 tint;
out vec3 scene;
flat out vec3 flatNormal;
flat out vec4 flatTangent;
flat out vec4 tile;
flat out vec4 finish;
flat out int material;
flat out float falling;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    tile = vec4(mc_midTexCoord, abs(uv - mc_midTexCoord));

    mat3 turn = mat3(gbufferModelViewInverse);
    flatNormal = normalize(turn * (gl_NormalMatrix * gl_Normal));
    flatTangent = vec4(turn * (gl_NormalMatrix * at_tangent.xyz), at_tangent.w);

    int block = int(max(mc_Entity.x, 0.0) + 0.5);
    material = materialOf(block);
    falling = block == 209 ? 1.0 : 0.0;
    material = material < WATER ? TRANSLUCENT : material;
    finish = finishOf(block);

    scene = viewToScene((gl_ModelViewMatrix * gl_Vertex).xyz);
    if (material == WATER) {
        // Only the surface moves. Its vertices never lie on the border of a block, those of the walls and the bottom do.
        vec3 world = scene + cameraPosition;
        float part = fract(world.y + 0.005);
        if (part > 0.02) {
            scene.y += (waveOffset(world.xz).y + wakeLift(scene)) * smoothstep(0.0, 0.3, part) * eyeCalm(scene);
        }
    }
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scene), 1.0);
    gl_Position = jittered(gl_Position);
    prepareForward();
}

#else

uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;

in vec2 uv;
in vec2 light;
in vec4 tint;
in vec3 scene;
flat in vec3 flatNormal;
flat in vec4 flatTangent;
flat in vec4 tile;
flat in vec4 finish;
flat in int material;
flat in float falling;

layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outSurface;

#if NETHER_PORTAL_STYLE == 0

// Next to the frame? Four rays along the portal, obsidian that covers their end stands right beside the pixel.
// noise makes them short or long, so the average of some frames fades out softly.
float portalEdge(vec3 normal, float noise) {
    vec3 side = abs(normal.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
    float edge = 0.0;
    for (int i = 0; i < 4; i++) {
        vec3 way = (i < 2 ? side : vec3(0.0, 1.0, 0.0)) * ((i & 1) == 0 ? 1.0 : -1.0);
        vec3 view = sceneToView(scene + way * (0.04 + 0.62 * noise));
        vec2 spot = viewToScreen(view).xy;
        if (view.z > -0.05 || spot != saturate(spot)) {
            continue;
        }
        float gap = -view.z - linearDepth(texelFetch(depthtex1, min(ivec2(spot * viewSize), ivec2(viewSize) - 1), 0).r);
        edge = gap > -0.02 && gap < 1.3 ? 1.0 : edge;
    }
    return edge;
}

#endif

// Foam where the water is thin: on beaches, around rocks and posts. It comes and goes with the waves.
float shoreFoam(vec3 world, vec3 v, float wide) {
#ifdef SHORELINE_FOAM
    float depth = texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).r;
    if (depth >= 1.0 || isHand(depth)) {
        return 0.0;
    }
    vec3 ground = viewToScene(screenToView(vec3(gl_FragCoord.xy * pixelSize, depth)));
    float path = max(length(ground) - length(scene), 0.0);
    // Down to the ground, or across to a wall. Whichever is closer counts.
    float thin = path * max(v.y, 0.30);
    if (thin > 0.45) {
        return 0.0;
    }
    float hour = frameTimeCounter / 3600.0;
    float swell = 0.62 + 0.38 * sin(TAU * fract(700.0 * hour) + 5.0 * valueNoise(world.xz * 0.32));
    return 0.62 * smoothstep(0.45 * swell, 0.04, thin) * smoothstep(0.30, 0.05, wide);
#else
    return 0.0;
#endif
}

// White water. Falling water tears into streaks that race down, and where it lands the pool boils.
float fallFoam(vec3 world, vec3 face, float wide) {
#ifdef WATERFALLS
    float spray = saturate(1.7 * sprayAt(scene + 0.4 * face));
    float time = scrollSpeed * frameTimeCounter;
    if (abs(face.y) < 0.5) {
        if (falling < 0.5) {
            return 0.0;
        }
        float across = dot(world, vec3(face.z, 0.0, -face.x));
        across += 0.12 * (valueNoise(vec2(across * 1.3, world.y * 0.4 + 30.0 * time)) - 0.5);
        float broad = valueNoise(vec2(across * 2.6, world.y * 0.30 + 24.0 * time));
        float threads = valueNoise(vec2(across * 11.0, world.y * 0.55 + 46.0 * time));
        float drops = valueNoise(vec2(across * 23.0, world.y * 2.6 + 210.0 * time));
        threads = mix(0.5, 0.62 * threads + 0.38 * drops, smoothstep(0.10, 0.03, wide));
        float white = 0.55 * broad + 0.55 * threads - 0.05;
        return saturate(smoothstep(0.40 - 0.32 * spray, 0.72 - 0.30 * spray, white) * 0.78 + 0.40 * spray + 0.10);
    }
    if (spray < 0.01 || face.y < 0.0) {
        return 0.0;
    }
    float boil = 0.6 * valueNoise(vec3(world.xz * 2.1, 34.0 * time)) + 0.4 * valueNoise(vec3(world.xz * 6.3, 61.0 * time));
    return saturate(smoothstep(0.72 - 0.78 * spray, 0.98 - 0.62 * spray, boil) * smoothstep(0.0, 0.12, spray));
#else
    return 0.0;
#endif
}

#if defined OVERWORLD && !defined MODDED
// Tiny algae in warm seas light up at night where something stirs the water
vec3 seaSparks(vec3 world, vec4 wake, float foam, float wide) {
#ifdef NIGHT_BIOLUMINESCENCE
    float there = mix(seaWarm, neptuneBioluminescence, saturate(neptuneWaterModActive));
    there *= smoothstep(0.02, -0.12, sin(TAU * sunAngle));
    float stir = saturate(5.0 * abs(wake.x) + 0.9 * length(wake.yz) - 0.06) + foam;
    if (there * stir <= 0.001) {
        return vec3(0.0);
    }
    float grain = valueNoise(world.xz * 17.0) * valueNoise(world.xz * 41.0 + 9.0);
    float dots = mix(0.35, 5.0 * grain * grain, smoothstep(0.05, 0.01, wide));
    return vec3(0.010, 0.33, 0.50) * (0.16 * EMISSION_STRENGTH * saturate(there) * min(stir, 1.2) * (0.35 + dots));
#else
    return vec3(0.0);
#endif
}
#endif

void main() {
    stayInside();
    float away = length(scene);
    vec3 v = -scene / away;
    vec3 world = scene + cameraPosition;
    bool turned = dot(flatNormal, v) < 0.0;
    vec3 face = turned ? -flatNormal : flatNormal;
    vec2 noise = blueNoise2(ivec2(gl_FragCoord.xy), ditherFrame);
    KeyLight key = frameKey();

    if (material == WATER) {
        // Waves lift parts of the surface above an eye that is still above the water, so the height says nothing about the side
        vec3 across = cross(dFdx(scene), dFdy(scene));
        if (abs(flatNormal.y) > 0.5 && abs(across.y) > 1e-12) {
            bool upper = (dot(across, v) < 0.0 ? -across.y : across.y) > 0.0;
            face = (flatNormal.y > 0.0) == upper ? flatNormal : -flatNormal;
        }
        float wide = pixelWidth(away, abs(dot(face, v)));
        bool below = face.y < -0.5;
        vec4 wave = waterNormal(world, face, below ? 0.5 : 1.0, wide);
        if (face.y > 0.5 && light.y > 0.9) {
            vec2 rings = rainRings(world.xz, wide);
            wave.xyz = normalize(wave.xyz + vec3(rings.x, 0.0, rings.y));
        }
        vec4 wake = abs(face.y) > 0.5 ? wakeAt(scene) : vec4(0.0);
        wave.xyz = normalize(wave.xyz - vec3(wake.y, 0.0, wake.z) * wave.y);
        // Far waves show the side that faces the eye
        float back = dot(wave.xyz, v);
        wave.xyz = back < 0.02 ? normalize(wave.xyz + v * (0.02 - back)) : wave.xyz;

        vec3 sparkle = vec3(0.0);
        if (dot(wave.xyz, key.direction) > 0.0 && !below) {
            Material film = Material(vec3(0.0), vec3(0.02), wave.w, wave.w * wave.w, 0.0, 0.0, 0.0);
            vec3 share = reflectedShare(max(dot(wave.xyz, v), 0.02), film.roughness);
            sparkle = min(key.color * highlight(film, share, wave.xyz, v, key.direction, keySize), vec3(400.0));
            if (highest(sparkle) > 0.002) {
                sparkle *= frameShadow(scene, face, key, false, light.y, noise).light;
            }
        }
        float foam = wakeFoam(world.xz, max(wake.w, face.y > 0.5 ? shoreFoam(world, v, wide) : 0.0), wide);
        foam = max(foam, fallFoam(world, face, wide));
        if (foam > 0.0) {
            // Fine bubbles are white and dull
            vec3 lit = key.color * (max(dot(wave.xyz, key.direction), 0.0) / PI) * frameShadow(scene, face, key, false, light.y, noise).light;
            lit += frameSky(world, wave.xyz).average * skyAccess(light.y) + frameLamps(light.x, world) + minimumLight();
#ifdef CRYSTAL_IRIDESCENCE
            // The skin of a bubble gets thinner towards the edge of the foam
            lit *= mix(vec3(1.0), 0.5 + thinFilm(max(dot(face, v), 0.0), 180.0 + 420.0 * foam), 0.40 * (1.0 - foam));
#endif
            sparkle = mix(sparkle, 0.80 * lit, foam);
        }
#if defined OVERWORLD && !defined MODDED
        if (abs(face.y) > 0.5) {
            sparkle += seaSparks(world, wake, foam, wide);
        }
#endif
#if defined CRYSTAL_IRIDESCENCE && !defined NETHER
        // Swamps carry a thin skin of oil from rotting plants, it shows colors at a flat angle
        float sheen = mix(0.45 * seaSwamp, neptuneSurfaceSheen, saturate(neptuneWaterModActive));
        if (sheen > 0.01 && face.y > 0.5) {
            float skin = smoothstep(0.45, 0.75, valueNoise(world.xz * 0.27 + 7.0));
            vec3 hue = thinFilm(max(dot(face, v), 0.0), 220.0 + 380.0 * valueNoise(world.xz * 0.55));
            sparkle += frameSky(world, wave.xyz).average * skyAccess(light.y) * hue * (0.14 * saturate(sheen) * skin * (1.0 - foam));
        }
#endif
        // Without foam there is no cover, composite1 puts the water itself below the sparkle
        outColor = vec4(sparkle, foam);
        outSurface = packSurface(wave.xyz, faceCode(face), light, packWater(tint.rgb, noise), WATER);
        return;
    }

    vec4 color = texture(gtexture, uv, textureBias) * tint;
    if (color.a < 0.004) {
        discard;
    }
#ifdef PARALLAX_ICE
    if (material == ICE) {
        float cracks = iceDepth(color.rgb, world, face, v, pixelWidth(away, dot(face, v)));
        color.a = mix(color.a, 1.0, 0.35 * cracks);
    }
#endif
    mat3 frame = surfaceFrame(flatNormal, flatTangent);
    if (material == NETHER_PORTAL) {
#if NETHER_PORTAL_STYLE == 0
        const float cover = 0.90;
        vec3 glow = netherRift(scene, face, portalEdge(face, noise.x));
        // Eyes that are used to the dark would only see a white area, most of that goes back
        float exposure = texelFetch(colortex5, ivec2(0), 0).a;
        glow *= 1.1 * clamp(pow(0.33 / max(exposure, 0.01), 0.75), 0.15, 1.2);
#else
        float cover = min(color.a, 0.70);
        vec3 glow = toLinear(color.rgb) * (0.8 + 3.0 * sqr(luminance(color.rgb))) * 2.0;
#endif
        outColor = vec4(glow * (EMISSION_STRENGTH * cover), cover);
        outSurface = packSurface(face, faceCode(face), light, 1.0, NETHER_PORTAL);
        return;
    }

    vec4 pack = vec4(0.0);
    vec4 bent = vec4(0.0, 0.0, 1.0, 1.0);
#ifdef LABPBR
#ifdef MC_SPECULAR_MAP
    pack = texture(specular, uv, textureBias);
#endif
#ifdef MC_NORMAL_MAP
    bent = packNormal(texture(normals, uv, textureBias));
#endif
#endif
    vec3 normal = frame * bent.xyz;
    normal = turned ? -normal : normal;

    vec3 base = toLinear(color.rgb);
    Material m = readMaterial(materialData(finish, vec4(0.0), color.rgb, pack), base);
    // The color of the glass is the light that comes through
    m.subsurface = max(m.subsurface, 0.5);
    vec3 f0 = m.f0;
    m.f0 = vec3(0.0);
    Surface s = Surface(normal, face, light, 1.0, material);
    Shadow shadow = frameShadow(scene, face, key, true, light.y, noise);
    // Thin panes, the thickness to the next wall says nothing about them
    shadow.thickness = 0.1;
    SkyLight sky = frameSky(world, normal);
    vec3 lamps = frameLamps(light.x, world);
    vec3 result = shadeSurface(s, m, v, key, shadow, sky, lamps, 1.0) * color.a;
    result += glowLight(base, m.emission) * color.a;

    // The shine lies on top and does not depend on how clear the glass is
    m.f0 = f0;
    vec3 share = reflectedShare(max(dot(normal, v), 0.02), m.roughness);
    if (highest(shadow.light) > 0.0) {
        result += min(key.color * highlight(m, share, normal, v, key.direction, keySize), vec3(400.0)) * shadow.light;
    }
    if (SNOW_SPARKLE > 0.0 && material == ICE && dot(face, key.direction) > 0.0) {
        float spark = crystals(world, face, normalize(v + key.direction), pixelWidth(away, dot(face, v)));
        result += key.color * shadow.light * (spark * 3.0 * SNOW_SPARKLE);
    }
#ifdef HANDHELD_LIGHT
    result += heldLight(s, m, scene, v) * color.a;
#endif
    outColor = vec4(result, color.a);
    outSurface = packSurface(normal, faceCode(face), light, 1.0, material);
}

#endif
