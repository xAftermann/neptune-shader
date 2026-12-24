// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Water, glass, particles and fog in front of the finished solid world
//
// INVARIANT: startsSunken decides for every pixel alone which side of the surface its ray starts on. Fog, blur and the
// optics of the surface all follow that answer, never isEyeInWater.

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/overworldsky.glsl"
#include "/lib/endsky.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#define FRESH_WAKE
#include "/lib/wake.glsl"
#include "/lib/waterline.glsl"
#include "/lib/volumetrics.glsl"
#include "/lib/forward.glsl"
#include "/lib/gbuffer.glsl"
#include "/lib/reflections.glsl"

#ifdef VERTEX

void main() {
    gl_Position = cornerQuad(gl_MultiTexCoord0.xy);
    prepareForward();
    findWaterline();
}

#else

layout(location = 0) out vec4 result;

// Fog from the half resolution picture, only from pixels at a similar distance
vec4 sharpFog(ivec2 pixel, float away) {
    vec2 place = (vec2(pixel) + 0.5) * 0.5 - 0.5;
    ivec2 corner = ivec2(floor(place));
    vec2 part = place - vec2(corner);
    ivec2 last = ivec2(viewSize * 0.5) - 1;
    vec4 a = texelFetch(colortex7, clamp(corner, ivec2(0), last), 0);
    vec4 b = texelFetch(colortex7, clamp(corner + ivec2(1, 0), ivec2(0), last), 0);
    vec4 c = texelFetch(colortex7, clamp(corner + ivec2(0, 1), ivec2(0), last), 0);
    vec4 d = texelFetch(colortex7, clamp(corner + 1, ivec2(0), last), 0);
    // Four times the same fog, then it does not matter what stands there
    vec4 high = max(max(a, b), max(c, d));
    if (waterline > 999.0 && all(lessThan(high - min(min(a, b), min(c, d)), 0.02 * high + 1e-5))) {
        return mix(mix(a, b, part.x), mix(c, d, part.x), part.y);
    }
    vec4 sum = vec4(0.0);
    float total = 0.0;
    for (int i = 0; i < 4; i++) {
        ivec2 side = ivec2(i & 1, i >> 1);
        ivec2 low = clamp(corner + side, ivec2(0), last);
        bool water;
        ivec2 other = fullPixel(low);
        float gap = abs(fogEnd(other, water).away - away) / (0.06 * away + 0.1);
        if (waterline < 999.0 && startsSunken((vec2(other) + 0.5) * pixelSize) != sunken) {
            gap = 1000.0;
        }
        vec2 share = mix(1.0 - part, part, vec2(side)) + 0.02;
        float weight = share.x * share.y / (1.0 + gap * gap * 8.0) + 1e-6;
        sum += (i == 0 ? a : i == 1 ? b : i == 2 ? c : d) * weight;
        total += weight;
    }
    return sum / total;
}

// What a smooth surface shows. ray is in scene space, rest replaces the sky where none can be seen, share is how much
// of the mirror will be left in the picture.
vec3 mirrorImage(Spot spot, vec3 face, vec3 ray, float access, vec3 rest, float noise, float share) {
    vec3 image = mirrorSky(ray) * access + rest;
#ifdef SSR
    vec4 hit = traceScreen(spot.view, mat3(gbufferModelView) * ray, noise);
#ifdef WALL_BOX
    if (hit.w < 1.0 && share > 0.035) {
        vec4 wall = traceWalls(spot.scene + 0.02 * face, ray, gl_FragCoord.xy * pixelSize);
        image = mix(image, wall.rgb, wall.a);
    }
#endif
    if (hit.w > 0.0) {
        image = mix(image, texelFetch(colortex0, ivec2(hit.xy * viewSize), 0).rgb, hit.w);
    }
#endif
    return image;
}

// Place in the finished picture after a shift. A shifted point in front of the surface would tear the edges of a shore.
ivec2 bentPixel(vec2 uv, vec2 shift, float limit, ivec2 pixel) {
    ivec2 other = ivec2(clamp(uv + shift, vec2(0.0), 1.0 - pixelSize) * viewSize);
    return solidAway(other) > limit ? other : pixel;
}

// The world above as seen from below. The whole half sphere fits into a cone of 97 degrees, so the edges get squeezed.
vec3 waterWindow(Spot front, vec3 normal, vec3 direction, float path, float access, KeyLight key) {
    vec3 bent = refract(direction, normal, 1.333);
    if (dot(bent, bent) < 0.1) {
        return vec3(0.0);
    }
    vec3 image = mirrorSky(bent) * access;
#if defined OVERWORLD && !defined MODDED
    // The panorama has no sun, the waves tear it to pieces
    image += key.color * (30.0 * smoothstep(0.9988, 0.9998, dot(bent, key.direction)) * access * (1.0 - rainStrength));
#endif
    vec3 view = sceneToView(front.scene + bent * path);
    if (view.z < -0.1) {
        vec2 uv = viewToScreen(view).xy;
        vec2 room = min(uv, 1.0 - uv);
        float inner = smoothstep(0.0, 0.08, min(room.x, room.y));
        if (inner > 0.0) {
            ivec2 pixel = ivec2(uv * viewSize);
            Spot other = readSpot(pixel, false);
            if (other.sky || other.scene.y > front.scene.y) {
                image = mix(image, texelFetch(colortex0, pixel, 0).rgb, inner);
            }
        }
    }
    return image;
}

vec3 throughWater(Spot front, Surface s, vec3 direction, vec2 uv, ivec2 pixel, KeyLight key, SkyLight sky, float noise) {
    float away = length(front.scene);
    bool below = sunken;
    Spot back = readSpot(pixel, false);
    float path = back.sky ? 64.0 : max(length(back.scene) - away, 0.0);
    ivec2 other = bentPixel(uv, waterShift(s.normal, s.flatNormal, path, away), front.away, pixel);
    back = readSpot(other, false);
    path = back.sky ? 64.0 : max(length(back.scene) - away, 0.0);
    vec3 color = texelFetch(colortex0, other, 0).rgb;

    float access = skyAccess(s.light.y);
    vec3 lamps = lampColor(uv, front.scene, s.flatNormal) * (lampFalloff(s.light.x) * lampPower);
    vec3 ray = reflect(direction, s.normal);
    vec3 light = sunkenLight(key.direction);
    vec3 rest = vec3(0.0);
    if (below) {
        // Mirrored from below there is only more water, as bright as it is down here
        vec3 sun = key.color * sunAccess(s.light.y);
        Water water = waterAlong(direction, away);
        vec3 around = sky.average * access;
        vec3 image = waterGlow(water, 40.0, 0.0, max(-ray.y, 0.0), sun, light, dot(ray, light), around);
#ifdef SSR
        // The sea floor in the mirror, the way to it goes through water as well
        vec4 hit = traceScreen(front.view, mat3(gbufferModelView) * ray, noise);
        if (hit.w > 0.0) {
            ivec2 found = ivec2(hit.xy * viewSize);
            float depth = length(readSpot(found, false).scene - front.scene);
            vec3 floorLight = texelFetch(colortex0, found, 0).rgb * waterClear(water, depth);
            floorLight += waterGlow(water, depth, 0.0, max(-ray.y, 0.0), sun, light, dot(ray, light), around);
            image = mix(image, floorLight, hit.w);
        }
#endif
        float mirror = waterMirror(dot(s.normal, -direction), true);
        // The total reflection has a cool silver sheen
        image = mix(image, image * vec3(0.90, 1.00, 1.10) + 0.12 * luminance(image), mirror);
        if (mirror < 1.0) {
            image = mix(waterWindow(front, s.normal, direction, back.sky ? 300.0 : max(path, 1.0), access, key), image, mirror);
        }
        return image;
    } else {
        Water water = waterBody(toLinear(unpackWater(s.occlusion)));
        vec3 sun = key.color * (sunAccess(s.light.y) * cloudShadow(front.scene + cameraPosition, key.direction));
        vec3 bent = refract(direction, s.normal, 0.75);
        float layer = haloclineShare(front.scene, bent, path) * smoothstep(64.0, 32.0, away);
        if (layer > 0.0) {
            // The dark water below shines through the clear water on top
            Water dense = waterBody(neptuneWaterBottomColor);
            dense.loss *= clamp(neptuneWaterBottomTurbidity, 0.2, 4.0);
            dense.glow *= clamp(neptuneWaterBottomTurbidity, 0.2, 4.0);
            water = mixWater(water, dense, layer);
        }
        vec3 around = sky.average * access + lamps * 0.5 + minimumLight();
        color = color * waterClear(water, path) + waterGlow(water, path, 0.0, -bent.y, sun, light, dot(bent, light), around);
        // Waves can point a ray into the water, it would come out again after a second bounce
        ray.y = s.flatNormal.y > 0.5 ? abs(ray.y) : ray.y;
        rest = lamps * 0.25 + minimumLight();
    }
    float mirror = waterMirror(dot(s.normal, -direction), false);
    return mix(color, mirrorImage(front, s.flatNormal, ray, access, rest, noise, mirror), mirror);
}

// The rift bends the light that comes through it. Shift on the screen.
vec2 portalShift(Spot front, vec3 face) {
    vec3 world = front.scene + cameraPosition;
    vec2 spot = abs(face.x) > 0.5 ? world.zy : world.xy;
    float time = frameTimeCounter * 256.0 / 3600.0;
    vec2 curl = valueNoise2(spot * 1.6 + vec2(4.0, -6.0) * time) - 0.5;
    curl += 0.5 * (valueNoise2(spot * 4.1 + vec2(-9.0, 5.0) * time) - 0.5);
    return curl * (0.22 / max(front.away, 1.0)) * vec2(gbufferProjection[0].x, gbufferProjection[1].y);
}

// Panes and ice are never perfectly flat. What stands far behind them moves the most.
vec2 glassShift(Spot front, Surface s, float back) {
    vec3 world = front.scene + cameraPosition;
    vec3 a = abs(s.flatNormal);
    vec2 spot = a.y > 0.5 ? world.xz : a.x > 0.5 ? world.zy : world.xy;
    bool ice = s.material == ICE;
    vec2 bump = (valueNoise2(spot * (ice ? 3.7 : 1.9)) - 0.5) * (ice ? 0.16 : 0.045);
    vec3 bend = a.y > 0.5 ? vec3(bump.x, 0.0, bump.y) : a.x > 0.5 ? vec3(0.0, bump.y, bump.x) : vec3(bump, 0.0);
    bend += 0.20 * (s.flatNormal - s.normal);
    float path = min(max(back - front.away, 0.0), 2.0);
    return (mat3(gbufferModelView) * bend).xy * (path / max(front.away, 0.5)) * 0.5 * vec2(gbufferProjection[0].x, gbufferProjection[1].y);
}

#if UNDERWATER_MARINE_SNOW > 0 && !defined NETHER
// Specks that drift and sink in the water, lit like the haze around them, so they shine inside the light shafts.
// Five shells around the eye each show the specks that lie close to them, moving makes them twinkle in and out.
vec3 marineSnow(vec3 direction, float limit, vec3 haze) {
    vec3 sum = vec3(0.0);
    float time = frameTimeCounter;
    vec3 drift = vec3(0.05 * time + 0.3 * sin(0.21 * time), 0.12 * time, 0.04 * time + 0.3 * cos(0.17 * time));
    for (int i = 0; i < 5; i++) {
        float at = 1.2 + 1.6 * float(i);
        if (at > limit) {
            break;
        }
        vec3 p = (cameraPosition + direction * at) * 2.2 + drift;
        ivec3 cell = ivec3(floor(p));
        vec3 chance = random3(cell + ivec3(i * 71));
        if (chance.x > 0.35) {
            continue;
        }
        vec3 center = vec3(cell) + 0.2 + 0.6 * chance;
        float speck = smoothstep(0.06, 0.0, length(p - center));
        sum += haze * (speck * (1.0 - at / 10.0));
    }
    return sum;
}
#endif

#if WATER_TURBIDITY_BLUR > 0
// Fine particles in the water scatter the light on its way, so distant things lose their edges. Close to the eye everything
// stays sharp, a swamp blurs from about eight blocks on and a warm sea only far away. Nothing in front of the pixel may
// smear into it. The points turn every frame, TAA joins them.
vec3 murkyPicture(ivec2 pixel, float path, float murk, float noise) {
    vec3 middle = texelFetch(colortex0, pixel, 0).rgb;
    float clear = clamp(8.0 / max(murk, 0.1), 5.0, 14.0);
    float radius = (path - clear) * murk * murk * (0.20 * float(WATER_TURBIDITY_BLUR)) * (1.0 - 0.35 * underwaterAdapt());
    radius = clamp(radius, 0.0, 3.0 + 3.0 * float(WATER_TURBIDITY_BLUR)) * viewSize.y / 1080.0;
    if (radius < 0.4 || isHand(texelFetch(depthtex1, pixel, 0).r)) {
        return middle;
    }
    float away = solidAway(pixel);
    vec4 sum = vec4(middle, 1.0);
    const int count = 8;
    for (int i = 0; i < count; i++) {
        float angle = TAU * (GOLDEN * float(i) + noise);
        vec2 side = vec2(cos(angle), sin(angle)) * (radius * sqrt((float(i) + 0.5) / float(count)));
        ivec2 other = clamp(pixel + ivec2(floor(side + 0.5)), ivec2(0), ivec2(viewSize) - 1);
        float weight = isHand(texelFetch(depthtex1, other, 0).r) ? 0.0 : smoothstep(0.65, 0.90, solidAway(other) / away);
        sum += vec4(texelFetch(colortex0, other, 0).rgb, 1.0) * weight;
    }
    return sum.rgb / sum.a;
}
#endif

// The border between two kinds of water bends the light like hot air. Shift on the screen, streaks of brightness in light.
vec2 haloclineShift(vec3 direction, float limit, out float light) {
    light = 0.0;
    float power = haloclinePower();
    vec2 gap = haloclineGap(vec3(0.0), direction);
    float at = abs(gap.y) > 1e-3 ? -gap.x / gap.y : -1.0;
    if (power <= 0.0 || at < 0.3 || at > min(limit, 40.0)) {
        return vec2(0.0);
    }
    vec2 spot = (direction * at + cameraPosition).xz;
    float hour = frameTimeCounter / 3600.0;
    vec2 drift = 4.0 * vec2(sin(30.0 * TAU * hour), cos(30.0 * TAU * hour));
    vec2 curl = valueNoise2(spot * 1.3 + drift) - 0.5;
    curl += 0.5 * (valueNoise2(spot * 3.1 - drift + 11.0 * curl) - 0.5);
    // Salt against fresh water is a difference of about 0.027
    power *= saturate(30.0 * neptuneWaterDensityDiff + 0.15) * smoothstep(0.3, 1.4, at) * exp(-at / 16.0);
    power *= smoothstep(0.015, 0.12, abs(gap.y));
    light = 0.30 * power * (curl.x + curl.y);
    return curl * (0.10 * power / max(at, 1.0)) * vec2(gbufferProjection[0].x, gbufferProjection[1].y);
}

#if defined FOREST_LIGHT && defined OVERWORLD && !defined MODDED
// Pollen and dust that drift between the trees. A speck only shows where a shaft of sun reaches it, so they dance in
// the light and vanish in the shade.
vec3 sunMotes(vec3 direction, float limit) {
    vec3 sum = vec3(0.0);
    float time = frameTimeCounter;
    vec3 drift = vec3(0.11 * time + 0.5 * sin(0.13 * time), 0.04 * time + 0.35 * sin(0.29 * time), 0.07 * time);
    for (int i = 0; i < 6; i++) {
        float at = 1.0 + 1.3 * float(i);
        if (at > limit) {
            break;
        }
        vec3 p = (cameraPosition + direction * at) * 2.0 + drift;
        ivec3 cell = ivec3(floor(p));
        vec3 chance = random3(cell + ivec3(i * 97));
        if (chance.x > 0.34) {
            continue;
        }
        vec3 center = vec3(cell) + 0.2 + 0.6 * random3(cell + ivec3(31));
        float speck = smoothstep(0.070, 0.012, length(p - center));
        if (speck > 0.0) {
            vec3 lit = quickShadow(sceneToShadow((center - drift) * 0.5 - cameraPosition)).rgb;
            sum += lit * (speck * (1.2 + 4.0 * chance.x) * (1.0 - at / 10.0));
        }
    }
    return sum;
}
#endif

void main() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec2 uv = gl_FragCoord.xy * pixelSize;
    vec2 noise = blueNoise2(pixel, ditherFrame);
    sunken = startsSunken(uv);
    float edge = meniscus(uv);
    Spot front = readSpot(pixel, true);
    Spot back = readSpot(pixel, false);
    vec3 direction = normalize(front.scene);
    vec4 layer = texelFetch(colortex4, pixel, 0);
    Surface s = unpackSurface(texelFetch(colortex2, pixel, 0));
    bool covered = front.away < back.away * 0.9999;
    bool water = covered && s.material == WATER;
    bool glass = covered && s.material > WATER && s.material < FAR_TERRAIN && s.material != NETHER_PORTAL;

    KeyLight key = frameKey();
    SkyLight sky = frameSky(front.scene + cameraPosition, s.normal);
    vec3 color;
    float away = length(water ? front.scene : back.scene);

    if (water) {
        color = throughWater(front, s, direction, uv, pixel, key, sky, noise.x);
    } else {
        vec2 shift = heatShimmer(uv, direction, back.away);
        float limit = 0.8 * min(back.away, 1000.0);
#if NETHER_PORTAL_STYLE == 0
        if (covered && s.material == NETHER_PORTAL) {
            shift += portalShift(front, s.flatNormal);
            limit = front.away;
        }
#endif
#ifdef GLASS_REFRACTION
        if (glass) {
            shift += glassShift(front, s, back.away);
            limit = front.away;
        }
#endif
        if (abs(edge) < 0.05) {
            // The edge of the water is a lens of its own
            shift.y -= sign(edge) * 0.030 * exp(-abs(edge) / 0.010);
        }
        float streak = 0.0;
        if (sunken) {
            shift += haloclineShift(direction, length(back.scene), streak);
        }
        ivec2 other = shift == vec2(0.0) ? pixel : bentPixel(uv, shift, limit, pixel);
#if WATER_TURBIDITY_BLUR > 0
        if (sunken) {
            float path = back.sky ? 200.0 : away;
            color = murkyPicture(other, path, waterAlong(direction, path).murk, noise.x);
        } else {
            color = texelFetch(colortex0, other, 0).rgb;
        }
#else
        color = texelFetch(colortex0, other, 0).rgb;
#endif
        color *= 1.0 + streak;
    }
    // Sparkle of the water and everything without a depth of its own lies between the eye and the fog end
    vec4 fog = sharpFog(pixel, water ? front.away : back.away);
    if (water) {
        color = color * (1.0 - layer.a) + layer.rgb;
        color = applyFog(color, fog, direction, away);
    } else {
        color = applyFog(color, fog, direction, back.sky ? 400.0 : away);
        if (layer.a > 0.0 || highest(layer.rgb) > 0.0 || glass) {
            // Only the part of the fog in front of it, rain without a depth is close to the camera
            float gap = covered ? length(front.scene) : 8.0;
            float part = saturate(gap / max(back.sky ? 400.0 : away, 0.1));
            // Behind thick fog alpha has run out of numbers, the thick kinds are known without it
            float keep = min(pow(max(fog.a, 1e-4), part), exp(-(nearFog() + blindFog()) * gap));
            if (covered && s.material == TEXT && isEyeInWater == 0) {
                // Names and signs of servers stay readable behind the haze
                keep = max(keep, 0.92 * exp(-(nearFog() + blindFog()) * gap));
            }
            vec3 mist = fog.rgb * ((1.0 - keep) / max(1.0 - fog.a, 1e-4));
            vec3 clear = sunken ? waterClear(waterAlong(direction, part * away), sunkenPath(part * away)) : vec3(1.0);
            vec3 near = layer.rgb;
            // Light from behind the layer, without the fog in front of it
            vec3 behind = max(color - mist, 0.0) * (1.0 - layer.a);
            if (glass) {
                // Colored glass swallows the other colors of the light behind it
                vec3 hue = layer.rgb / max(highest(layer.rgb), 1e-5);
                behind *= mix(vec3(1.0), hue, 0.75 * layer.a);
                float roughness = s.material == ICE ? 0.10 : 0.04;
                float nv = max(dot(s.normal, -direction), 0.02);
                vec3 mirror = mirrorShare(vec3(0.04), reflectedShare(nv, roughness));
                vec3 rest = lampColor(uv, front.scene, s.flatNormal) * (lampFalloff(s.light.x) * lampPower * 0.25);
                vec3 image = mirrorImage(front, s.flatNormal, reflect(direction, s.normal), skyAccess(s.light.y), rest, noise.x, highest(mirror));
                near = near * (1.0 - mirror) + image * mirror;
                behind *= 1.0 - mirror;
            }
            color = mist + behind + near * clear * keep;
        }
    }
#if UNDERWATER_MARINE_SNOW > 0 && !defined NETHER
    if (sunken) {
        float reach = water ? front.away : back.sky ? 400.0 : back.away;
        color += marineSnow(direction, min(reach, 9.0), fog.rgb * (0.5 * texelFetch(colortex7, lightTexel(12), 0).x));
    }
#endif
#if defined OVERWORLD && !defined MODDED
    vec2 storm = stormForce();
    float blow = max(storm.x, storm.y) * min(STORM_STRENGTH, 1.5) * linearStep(0.55, 0.95, float(eyeBrightnessSmooth.y) / 240.0);
    if (blow > 0.01 && !sunken && isEyeInWater == 0) {
        // The hand is not part of the storm
        float reach = back.sky ? 400.0 : back.away;
        float grains = isHand(texelFetch(depthtex1, pixel, 0).r) ? 0.0 : stormGrains(direction, reach, blow);
        vec3 grit = mix(vec3(1.05), vec3(1.0, 0.66, 0.36), storm.x);
        color = mix(color, grit * (1.15 * sky.average + 0.10 * key.color), grains);
    }
#endif
#if defined FOREST_LIGHT && defined OVERWORLD && !defined MODDED
    float canopy = underCanopy() * (1.0 - rainStrength) * step(sunAngle, 0.5);
    if (!sunken && isEyeInWater == 0 && canopy > 0.01) {
        float reach = back.sky ? 400.0 : back.away;
        // Brightest when the sun stands before the eye
        float toward = sqr(sqr(saturate(0.5 + 0.5 * dot(direction, key.direction))));
        color += key.color * sunMotes(direction, min(reach, 9.0)) * (0.36 * canopy * (0.35 + 0.65 * toward));
    }
#endif
#ifdef WATER_DIVE_SURGE
    // For a moment the eye still has air in front of it, then the blue closes in
    float dive = sunken ? texelFetch(colortex7, lightTexel(6), 0).y : 0.0;
    if (dive > 0.0) {
        color = mix(color, texelFetch(colortex0, pixel, 0).rgb, 0.75 * dive * dive);
    }
#endif
    if (abs(edge) < 0.12) {
        // Bright line where the edge catches the light, a dark one above it and a soft glow in the water below
        vec3 light = 3.0 * sky.average * skyAccess(float(eyeBrightnessSmooth.y) / 240.0) + lampColor(uv, vec3(0.0), vec3(0.0)) * 0.02;
        float shine = exp(-sqr((edge + 0.0015) / 0.0032));
        float dark = exp(-sqr((edge - 0.0055) / 0.0035));
        color *= 1.0 - 0.45 * dark;
        color = mix(color, light * vec3(0.75, 1.02, 1.10), 0.90 * shine);
        color += edge < 0.0 ? light * vec3(0.06, 0.26, 0.30) * exp(edge / 0.022) : vec3(0.0);
    }
    result = vec4(hideSteps(clamp(color, 0.0, 60000.0), noise.y), 1.0);
}

#endif
