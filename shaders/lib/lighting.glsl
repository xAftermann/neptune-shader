// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Puts sun, sky, lamps and held lights on a surface. Needs common, packing, color, pbr and shadows.
// Light colors are irradiance divided by PI. White paper in the noon sun is about 8, next to a torch about 2.5.

#include "/lib/lampfield.glsl"

const float lampPower = 2.5 * BLOCKLIGHT_STRENGTH;
const float glowPower = 10.0 * EMISSION_STRENGTH;

// Radius of the sun, or of the glowing disk around the black hole, divided by the distance
#ifdef END
const float keySize = 0.2 * BLACK_HOLE_SIZE;
#else
const float keySize = 0.012 * SUN_SIZE;
#endif

// Sun, moon or black hole
struct KeyLight {
    vec3 direction;  // scene space, towards the light
    vec3 color;
};


//////////////////// Sky light ////////////////////

// Light of the whole sky, reduced to its average and one slope per axis.
// A vertex shader fills it once per frame, the fragments only add four colors.
struct SkyLight {
    vec3 average;
    vec3 slopeX;
    vec3 slopeY;
    vec3 slopeZ;
};

// share is 1 / number of directions, spread them evenly over the sphere
void addSky(inout SkyLight sky, vec3 direction, vec3 radiance, float share) {
    radiance *= share;
    sky.average += radiance;
    sky.slopeX += radiance * (2.0 * direction.x);
    sky.slopeY += radiance * (2.0 * direction.y);
    sky.slopeZ += radiance * (2.0 * direction.z);
}

vec3 skyLight(SkyLight sky, vec3 normal) {
    return max(sky.average + sky.slopeX * normal.x + sky.slopeY * normal.y + sky.slopeZ * normal.z, 0.0);
}

// composite writes the light of the frame to colortex7, water and particles read it there in their vertex shaders.
// That way the sky is worked out once and not for every single vertex. index runs from 0 to 5.
vec3 storeLight(KeyLight key, SkyLight sky, int index) {
    switch (index) {
        case 0: return key.direction;
        case 1: return key.color;
        case 2: return sky.average;
        case 3: return sky.slopeX;
        case 4: return sky.slopeY;
        default: return sky.slopeZ;
    }
    return vec3(0.0);
}

void loadLight(out KeyLight key, out SkyLight sky) {
    key.direction = texelFetch(colortex7, lightTexel(0), 0).rgb;
    key.color = texelFetch(colortex7, lightTexel(1), 0).rgb;
    sky.average = texelFetch(colortex7, lightTexel(2), 0).rgb;
    sky.slopeX = texelFetch(colortex7, lightTexel(3), 0).rgb;
    sky.slopeY = texelFetch(colortex7, lightTexel(4), 0).rgb;
    sky.slopeZ = texelFetch(colortex7, lightTexel(5), 0).rgb;
}

// Part of the sky that a spot can see. Only the Overworld has a sky light that can be trusted.
float skyAccess(float level) {
#ifdef OVERWORLD
    return level * level * level;
#else
    return 1.0;
#endif
}

// Decides between sun and shade where the shadow map ends
float sunAccess(float level) {
#ifdef OVERWORLD
    return linearStep(0.8, 0.95, level);
#else
    return 1.0;
#endif
}


// Deep in a cave no sun can arrive, whatever the shadow map says about chunks that are not drawn
float caveGuard(float level) {
#ifdef OVERWORLD
    return linearStep(0.0, 0.07, level);
#else
    return 1.0;
#endif
}


//////////////////// Lamps ////////////////////

// The light map loses one of 15 levels per block. This turns the level back into a distance and
// fades with its square, levels 15 and 0 stay at 1 and 0.
float lampFalloff(float level) {
    float away = 1.0 - level;
    return (1.0 / (1.0 + 28.0 * away * away) - 0.03448276) * 1.03571429;
}

// Flames look less orange than their temperature says, the eye gets used to a part of the tint
vec3 flameHue(float scale) {
    vec3 color = blackbody(float(BLOCKLIGHT_KELVIN) * scale);
    return color / mix(vec3(1.0), color, 0.3);
}

// Color of a light source, the numbers are those of block.properties and item.properties.
// Flames follow the color temperature of the menu, everything else has its own color.
vec3 lampHue(int id) {
    if (id < 121 || id > 600) {
        return flameHue(1.0);
    }
    switch (id) {
        case 121: case 301: return flameHue(1.06);                                // lantern
        case 302: case 304: case 306: case 307: return flameHue(0.92);            // fire, furnace, blaze rod, campfire
        case 303: return flameHue(0.83);                                          // candle
        case 122: case 310: case 311:
        case 312: case 313: return vec3(0.08, 0.72, 1.00);                        // soul fire
        case 123: case 320: case 321: return vec3(0.25, 1.00, 0.34);              // copper fire
        case 330: case 337: return vec3(1.00, 0.56, 0.17);                        // glowstone
        case 331: return vec3(1.00, 0.44, 0.13);                                  // shroomlight
        case 332: return vec3(1.00, 0.47, 0.17);                                  // redstone lamp
        case 333: return vec3(1.00, 0.55, 0.22);                                  // copper bulbs, clean to oxidized
        case 334: return vec3(1.00, 0.60, 0.28);
        case 335: return vec3(1.00, 0.72, 0.36);
        case 336: return vec3(0.85, 1.00, 0.55);
        case 340: return vec3(0.42, 0.90, 1.00);                                  // sea lantern
        case 341: return vec3(0.30, 0.75, 1.00);                                  // conduit
        case 342: return vec3(0.62, 0.93, 1.00);                                  // beacon
        case 343: return vec3(0.55, 1.00, 0.50);                                  // sea pickle
        case 344: return vec3(0.42, 1.00, 0.80);                                  // glow lichen
        case 345: return vec3(0.28, 0.95, 0.85);                                  // glow ink
        case 350: case 351: case 353: return vec3(1.00, 0.30, 0.05);              // lava
        case 352: return vec3(1.00, 0.20, 0.035);                                 // magma
        case 360: case 361: case 362: case 363:
        case 364: case 365: return vec3(1.00, 0.06, 0.025);                       // redstone
        case 370: return vec3(0.66, 0.40, 1.00);                                  // amethyst
        case 371: case 377: return vec3(0.42, 0.10, 1.00);                        // crying obsidian, dragon egg
        case 372: return vec3(0.62, 0.22, 1.00);                                  // respawn anchor
        case 373: return vec3(0.95, 0.84, 1.00);                                  // end rod
        case 374: case 375: return vec3(0.52, 0.32, 1.00);                        // enchanting table, ender chest
        case 376: return vec3(0.80, 0.52, 1.00);                                  // chorus flower
        case 378: return vec3(0.36, 1.00, 0.72);                                  // eye of ender in its frame
        case 379: return vec3(0.88, 0.76, 1.00);                                  // nether star, end crystal
        case 380: case 381: case 382:
        case 383: case 384: case 385: return vec3(0.06, 0.70, 0.85);              // sculk
        case 390: return vec3(1.00, 0.72, 0.30);                                  // froglights
        case 391: return vec3(0.58, 1.00, 0.50);
        case 392: return vec3(1.00, 0.60, 0.92);
        case 393: case 395: case 398: return vec3(1.00, 0.49, 0.17);              // trial chambers, brewing stand
        case 394: case 396: return vec3(0.16, 0.62, 1.00);                        // the same, ominous
        case 397: case 131: return vec3(1.00, 0.41, 0.10);                        // creaking heart, eyeblossom
        case 399: return vec3(0.55, 1.00, 0.20);                                  // experience bottle
        case 130: return vec3(1.00, 0.56, 0.17);                                  // glow berries
        case 132: return vec3(0.80, 1.00, 0.32);                                  // firefly bush
        case 206: return vec3(0.46, 0.14, 1.00);                                  // nether portal
        case 600: return vec3(0.28, 0.62, 0.70);                                  // end portal
        default: return flameHue(1.0);
    }
    return vec3(1.0);
}

// Color of the lamps around a pixel. colortex7 stores hue times weight and the weight.
// A little of the torch color is always in the mix, it takes over where no lamp is on the screen.
// The box of lampfield.glsl knows better, also behind corners. scene is the place and face the way out of the surface,
// 0 for things without one.
vec3 lampColor(vec2 uv, vec3 scene, vec3 face) {
    vec3 torch = flameHue(1.0);
#ifdef COLORED_LIGHTS
    vec4 glow = textureLod(colortex7, glowUv(uv), 0.0) * COLORED_LIGHT_STRENGTH;
    vec3 color = (torch * 0.05 + glow.rgb) / (0.05 + glow.a);
#if defined LAMP_FIELD && !defined FIELD_WRITER
    float share = fieldShare(scene);
    if (share > 0.0) {
        vec3 field = fieldAt(scene + 0.5 * face).rgb;
        float power = highest(field);
        field = mix(torch, field / max(power, 1e-7) * highest(torch), min(COLORED_LIGHT_STRENGTH, 1.0));
        color = mix(color, field, share * smoothstep(2e-6, 2e-5, power));
    }
#endif
    return color;
#else
    return torch;
#endif
}

// A flame never burns evenly. Three slow waves that differ from place to place, at most 2.4 of them per second.
// hue is the color of the light: only warm light comes from a fire.
float flameFlicker(vec3 world, vec3 hue) {
#if LIGHT_FLICKER > 0
    float warm = smoothstep(0.35, 0.75, (hue.r - hue.b) / max(hue.r, 1e-5));
    if (warm <= 0.0) {
        return 1.0;
    }
    const float power = LIGHT_FLICKER == 2 ? 0.135 : 0.070;
    float place = dot(sin(world * vec3(0.23, 0.31, 0.19)), vec3(2.2));
    float wave = 0.50 * sin(frameTimeCounter * flickerSpeed(4.3) + place);
    wave += 0.30 * sin(frameTimeCounter * flickerSpeed(9.1) - 1.7 * place);
    wave += 0.20 * sin(frameTimeCounter * flickerSpeed(15.1) + 2.9 * place);
    return 1.0 + power * warm * wave;
#else
    return 1.0;
#endif
}

// Lamps have no direction in the light map. Slightly different sides keep a cave from looking flat.
float lampShape(vec3 n) {
    return dot(n * n, vec3(0.9, n.y > 0.0 ? 1.0 : 0.84, 0.96));
}

vec3 glowLight(vec3 albedo, float emission) {
    return albedo * (emission * glowPower);
}

// The last bit of light in a cave. The brightness slider of the game and night vision raise it.
vec3 minimumLight() {
    float faint = 0.004 * caveLight * (0.5 + screenBrightness);
    return vec3(0.75, 0.87, 1.0) * ((faint + 0.4 * nightVision) * (1.0 - 0.8 * darknessLightFactor));
}


//////////////////// Occlusion ////////////////////

// Light that an occluded corner does not get straight from the sky still comes back from its walls.
// With the walls as bright as the corner itself the bounces add up to this, bright colors stay bright in creases.
vec3 bounceOcclusion(float occlusion, vec3 albedo) {
    return occlusion / (1.0 - min(albedo, 0.95) * (1.0 - occlusion));
}

// The open part of the half sphere is a cone around the normal. Does the mirror direction lie inside of it?
float mirrorOcclusion(float nv, float occlusion, float alpha) {
    float inside = linearStep(-0.25, 0.25, nv - sqrt(saturate(1.0 - occlusion)));
    return mix(min(inside + occlusion * occlusion, 1.0), occlusion, alpha);
}

// Part of the reflection that deferred2 traces later on
float tracedShare(float roughness) {
#ifdef SSR
#ifdef BLOCK_REFLECTIONS
    return linearStep(0.5, 0.25, roughness);
#endif
#endif
    return 0.0;
}


//////////////////// Forest ////////////////////

// 1 while the eye stands under a half open roof like a crown of leaves, 0 in the open and in the dark. One layer of
// leaves already takes one of the fifteen levels of sky light. Damp woods count a little even between the trees.
float underCanopy() {
#if defined FOREST_LIGHT && defined OVERWORLD
    float level = float(eyeBrightnessSmooth.y) / 240.0;
    float roof = smoothstep(0.996, 0.940, level);
    float woods = 0.5 * smoothstep(0.10, 0.35, biomeHumidity);
    return smoothstep(0.35, 0.62, level) * max(roof, woods);
#else
    return 0.0;
#endif
}


//////////////////// Living things ////////////////////

#if CREATURE_DETAIL > 0
// Fine hairs stand out of a coat and light up along its outline, brightest when the light stands behind the animal
vec3 fuzzLight(Surface s, Material m, vec3 v, KeyLight key, Shadow shadow, vec3 around) {
    float edge = 1.0 - saturate(dot(s.normal, v));
    edge *= edge;
    float against = saturate(-dot(v, key.direction));
    float halo = against * against * exp(-1.6 * shadow.thickness);
    float front = saturate(dot(s.normal, key.direction)) * highest(shadow.light);
    vec3 hair = mix(m.albedo, vec3(0.25), 0.3);
    return hair * ((key.color * (1.9 * halo + 0.45 * front) + around * 0.7) * edge);
}

// Light enters the skin and comes out beside the spot, the border between light and shade turns warm and soft
vec3 skinLight(Surface s, Material m, KeyLight key, Shadow shadow) {
    float nl = dot(s.normal, key.direction);
    float band = smoothstep(-0.65, 0.15, nl) * smoothstep(0.80, 0.05, nl);
    float reached = nl > 0.05 ? highest(shadow.light) : exp(-2.5 * shadow.thickness);
    return m.albedo * key.color * vec3(0.24, 0.075, 0.045) * (band * reached);
}
#endif

#if LUSH_FOLIAGE > 0
// Looking toward the sun a thin leaf glows from behind, yellow green and much brighter than its lit side
vec3 leafGlow(Material m, vec3 v, KeyLight key, Shadow shadow) {
    float against = saturate(-dot(v, key.direction));
    float glow = against * against * (0.35 + 0.65 * against) * exp(-0.8 * shadow.thickness);
    float green = smoothstep(0.0, 0.03, m.albedo.g - m.albedo.r);
    vec3 passed = m.albedo * mix(vec3(1.4, 1.1, 1.1), vec3(1.6, 1.9, 0.65), green);
    return key.color * passed * (glow * m.subsurface * SUBSURFACE * (LUSH_FOLIAGE == 2 ? 1.5 : 0.8));
}
#endif


//////////////////// Surfaces ////////////////////

// Light that entered on the other side. The first part lights the skin, the second goes three times deeper.
vec3 throughLight(Material m, vec3 v, vec3 l, float thickness) {
    float dense = mix(7.0, 0.9, sqrt(m.subsurface)) * thickness;
    float glow = 0.5 * exp(-dense) + 0.5 * exp(-dense * 0.333);
    // Brighter when the light stands behind the leaf
    float lobe = 0.6 + 0.4 * 4.0 * PI * phase(-dot(v, l), 0.4);
    return m.albedo * vec3(1.0, 0.94, 0.72) * (glow * lobe);
}

// Everything that a solid surface sends to the eye, except its own glow and the held lights.
// v points to the eye, lamps is lampColor times lampFalloff, occlusion is 1 where nothing is near.
vec3 shadeSurface(Surface s, Material m, vec3 v, KeyLight key, Shadow shadow, SkyLight sky, vec3 lamps, float occlusion) {
    vec3 n = s.normal;
    float nv = max(dot(n, v), 0.02);
    vec3 share = reflectedShare(nv, m.roughness);
    vec3 mirror = mirrorShare(m.f0, share);

    // Light from everywhere
    float access = skyAccess(s.light.y);
    vec3 rest = lamps * (lampPower * lampShape(n)) + minimumLight();
    vec3 color = m.albedo * (1.0 - mirror) * (skyLight(sky, n) * access + rest) * bounceOcclusion(occlusion, m.albedo);

    // Blurry reflection of the same light, metal would be black without it
    vec3 around = skyLight(sky, reflect(-v, n)) * access + rest;
    color += mirror * around * (mirrorOcclusion(nv, occlusion, m.alpha) * (1.0 - tracedShare(m.roughness)));

    // Light with a direction
    float through = min(0.5 * m.subsurface * SUBSURFACE, 0.8);
    float nl = dot(n, key.direction);
    if (nl > 0.0 && highest(shadow.light) > 0.0) {
        vec3 light = key.color * shadow.light;
        color += light * m.albedo * (nl * matte(m, share, nl) * (1.0 - through));
        // A mirror would show the full power of the sun, far more than the screen or the bloom can use
        color += min(light * highlight(m, share, n, v, key.direction, keySize), vec3(400.0));
    }
    if (through > 0.0) {
        color += key.color * throughLight(m, v, key.direction, shadow.thickness) * through;
    }
#if CREATURE_DETAIL > 0
    if (isBeing(s.material)) {
        // The sunlit ground throws warm light up into bellies and chins
        float up = saturate(0.55 - n.y) * access * smoothstep(0.0, 0.3, key.direction.y);
        color += m.albedo * key.color * vec3(0.042, 0.042, 0.034) * up;
    }
    if (s.material == FUR) {
        color += fuzzLight(s, m, v, key, shadow, around);
    } else if (s.material == SKIN) {
        color += skinLight(s, m, key, shadow);
    }
#endif
#if LUSH_FOLIAGE > 0
    if ((s.material == LEAVES || s.material == PLANT) && m.subsurface > 0.0) {
        color += leafGlow(m, v, key, shadow);
    }
#endif
    return color;
}


//////////////////// Held lights ////////////////////

#ifdef HANDHELD_LIGHT

// Blocks bring their own light level. Loose items have none, so a blaze rod or a lava bucket gets one here.
float heldLevel(int id, int level) {
    if (level > 0) {
        return min(float(level), 15.0);
    }
    switch (id) {
        case 350: return 15.0;                                         // lava bucket
        case 306: case 379: return 10.0;                               // blaze rod, nether star
        case 337: case 345: return 7.0;                                // glowstone dust, glow ink
        case 353: case 364: case 365: case 385: case 399: return 5.0;  // magma cream, redstone, echo shard, experience
        default: return 0.0;
    }
    return 0.0;
}

// side is 1 for the right hand and -1 for the left one
vec3 oneHeldLight(Surface s, Material m, vec3 scene, vec3 v, int id, int level, float side) {
    float strength = heldLevel(id, level);
    if (strength <= 0.0) {
        return vec3(0.0);
    }
    vec3 hand = gbufferModelViewInverse[3].xyz + mat3(gbufferModelViewInverse) * vec3(0.35 * side, -0.3, -0.4);
#ifdef IS_IRIS
    // In third person the camera is not where the player stands
    hand = firstPersonCamera ? hand : vec3(0.0, -0.5, 0.0) - relativeEyePosition;
#endif
    vec3 l = hand - scene;
    float away = length(l);
    float light = lampFalloff(saturate((strength - away) / 15.0)) * lampPower * HANDHELD_STRENGTH;
    if (light <= 0.0) {
        return vec3(0.0);
    }
    l /= max(away, 1e-3);

    // A quarter of it comes back from the walls and has no direction
    float nl = saturate(dot(s.normal, l));
    float nv = max(dot(s.normal, v), 0.02);
    vec3 share = reflectedShare(nv, m.roughness);
    vec3 color = m.albedo * ((0.25 + 0.75 * nl) * matte(m, share, max(nl, 0.02)));
    color += mirrorShare(m.f0, share) * (0.25 * (1.0 - tracedShare(m.roughness)));
    color += min(highlight(m, share, s.normal, v, l, 0.06), vec3(20.0));
    vec3 hue = lampHue(id);
    return color * hue * (light * flameFlicker(vec3(9.0 * side), hue));
}

vec3 heldLight(Surface s, Material m, vec3 scene, vec3 v) {
    return oneHeldLight(s, m, scene, v, heldItemId, heldBlockLightValue, 1.0)
         + oneHeldLight(s, m, scene, v, heldItemId2, heldBlockLightValue2, -1.0);
}

#endif


//////////////////// Rim light ////////////////////

#ifdef END

// Thin line along a silhouette in front of the black hole, only on the side that faces it.
// view is the position of the pixel and light the direction of the hole, both in view space.
float rimLight(vec2 uv, vec3 view, vec3 light) {
    float behind = smoothstep(0.3, 0.95, dot(normalize(view), light));
    if (behind <= 0.0 || END_RIM_LIGHT <= 0.0) {
        return 0.0;
    }
    // Where the point would move on the screen on its way to the hole
    float away = -view.z;
    vec2 way = light.xy * away + view.xy * light.z;
    way *= inversesqrt(dot(way, way) + 1e-8);
    // Two pixels on a full HD screen, far away it gets thinner
    float wide = clamp(0.025 * gbufferProjection[1].y * viewSize.y / away, 1.0, max(viewSize.y / 540.0, 1.0));
    float line = 0.0;
    for (int i = 1; i <= 2; i++) {
        vec2 spot = uv + way * pixelSize * (wide * float(i) * 0.5 + 0.5);
        float gap = linearDepth(texelFetch(depthtex1, ivec2(saturate(spot) * (viewSize - 1.0)), 0).r) - away;
        line += gap > 0.5 + 0.06 * away ? 0.5 : 0.0;
    }
    return line * behind * END_RIM_LIGHT;
}

#endif
