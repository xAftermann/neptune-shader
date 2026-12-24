// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Everything between the camera and the pixel: haze, morning mist, rain, smoke, water and the light that shines
// through them. Needs all other libraries, made for half resolution.

#include "/lib/storm.glsl"

#ifdef VOLUMETRIC_LIGHT
const int fogSteps = VOLUMETRIC_STEPS;
#else
const int fogSteps = 5;
#endif

// Does the sky light reach the end of the ray? The pass sets it, without an opening no beam may shine through the rock.
float fogOpen = 1.0;

// A short ray needs fewer steps. full is the length in blocks that gets all of them.
int fogCount(float reach, float full) {
    return clamp(int(ceil(float(fogSteps) * sqrt(reach / full))), min(4, fogSteps), fogSteps);
}

// Short steps close to the camera. x is the distance, y the length of the step, both in parts of the way.
vec2 fogStep(int index, int count, float noise) {
    float part = 1.0 / float(count);
    float x = (float(index) + noise) * part;
    return vec2(x * x, (2.0 * float(index) + 1.0) * part * part);
}


//////////////////// Water ////////////////////

#ifndef NETHER

// Light of the sun or the hole at a point, blocks of water above it in alpha
vec4 fogShadow(vec3 clip, float outside) {
#ifdef VOLUMETRIC_LIGHT
    // Nothing is known about places outside of the map, there the sky light at the camera decides
    if (highest(abs(vec3(clip.xy, clip.z * shadowDepth))) > 1.0) {
        return vec4(vec3(outside), 0.0);
    }
    return quickShadow(clip);
#else
    return vec4(vec3(outside), 0.0);
#endif
}

// The waves split the light into beams, 1 on average. spot is the place where the light came through the surface.
float sunbeams(vec2 spot) {
    float time = frameTimeCounter * 256.0 / 3600.0;
    float wide = valueNoise(vec3(spot * 0.42, 9.0 * time));
    float thin = valueNoise(vec3(spot * 1.15 + 40.0, 14.0 * time));
    float beam = 1.0 - abs(wide + thin - 1.0);
    beam *= beam;
    beam *= beam;
    return 0.15 + 3.0 * beam * beam;
}

// Only the light. Red gets lost faster than blue, so one number is not enough for the background: applyFog does it.
vec4 waterFog(vec3 direction, float away, KeyLight key, SkyLight around, float noise) {
    Water top;
    Water bottom;
    waterLayers(top, bottom);
    Water water = mixWater(top, bottom, haloclineShare(vec3(0.0), direction, min(away, 64.0)));
    vec3 light = sunkenLight(key.direction);
    // The clear blocks around the eye make the way longer before nothing comes through any more
    float reach = min(away, 0.8 * sunkenNear + 4.0 / lowest(water.loss));
    // Water takes one level of the sky light per block
    float level = float(eyeBrightnessSmooth.y) / 240.0;
    float depth = max(15.0 * (1.0 - level), 0.0);
    float lobe = 0.1375 + 0.45 * PI * phase(dot(direction, light), 0.75);
    vec3 sun = key.color * (lobe * VOLUMETRIC_STRENGTH);
    vec3 soft = around.average * mix(0.25, 1.0, smoothstep(0.0, 0.3, level));
    float outside = linearStep(0.0, 0.6, level);
    // Where the light of the sky ends, a deep indigo is the last color that is left
    vec3 abyss = vec3(0.0016, 0.0050, 0.0240) * (4.0 * luminance(around.average) * smoothstep(0.7, 0.0, level));

    vec3 start = sceneToShadow(vec3(0.0));
    vec3 stride = sceneToShadow(direction * reach) - start;
    vec3 sum = vec3(0.0);
    int count = fogCount(reach, 32.0);
    for (int i = 0; i < count; i++) {
        vec2 x = fogStep(i, count, noise);
        float at = x.x * reach;
        vec3 scene = direction * at;
        float below = max(depth - scene.y, 0.0);
        // Water at this point, and the average of everything before it
        Water here = mixWater(top, bottom, haloclineShare(scene, direction, 0.0));
        vec3 loss = mix(top.loss, bottom.loss, haloclineShare(vec3(0.0), direction, at));
#ifdef UNDERWATER_GODRAYS
        vec4 shadow = fogShadow(start + stride * x.x, outside);
#else
        vec4 shadow = vec4(vec3(outside), 0.0);
#endif
        // The shadow map knows the way through the water, without it the sky light gives a rough idea
        float above = shadow.a > 0.0 ? shadow.a : below / light.y;
        vec3 direct = sun * shadow.rgb * exp(-here.loss * above);
#if defined VOLUMETRIC_LIGHT && defined UNDERWATER_GODRAYS
        direct *= sunbeams(scene.xz + cameraPosition.xz + light.xz * above);
#endif
        direct += soft * exp(-here.loss * (1.15 * below)) + abyss;
        // The blocks close to the eye count less, the same way applyFog counts them
        vec3 keep = exp(-here.loss * (x.y * reach * sunkenWeight(at)));
        sum += direct * here.glow * exp(-loss * sunkenPath(at)) * (1.0 - keep) / here.loss;
    }
    // Night vision lifts the light a second time, the haze must not glow neon blue then
    return vec4(sum * (2.0 - 0.6 * nightVision), 1.0);
}

#endif


//////////////////// Air ////////////////////

#ifdef OVERWORLD

// What haze and mist take away per block. amount holds haze, rain and mist at sea level.
vec2 airDensity(vec3 world, vec3 amount) {
    float height = max(world.y - 63.0, 0.0);
    float time = frameTimeCounter * 256.0 / 3600.0;
    float haze = amount.x * exp(-height / 130.0);
    if (amount.y > 0.0) {
        // Gusts of rain
        float gust = valueNoise(world * 0.035 + vec3(19.0 * time, 0.0, 7.0 * time));
        haze += amount.y * exp(-height / 75.0) * (0.45 + 1.1 * gust);
    }
    float mist = 0.0;
    float above = max(world.y - float(MIST_BASE_HEIGHT), 0.0);
    if (amount.z > 0.0 && above < 50.0) {
        vec3 p = world * vec3(0.042, 0.120, 0.042);
        float shape = 0.65 * valueNoise(p + vec3(2.0 * time, 0.0, time));
        shape += 0.35 * valueNoise(p * 2.6 + vec3(8.0 * time, 0.0, 3.0 * time));
        mist = amount.z * exp(-above / 9.0) * smoothstep(0.28, 0.74, shape);
    }
    return vec2(haze, mist);
}

// The last drops in the air split the sunlight. cosine is the one between the ray and the sun.
// The bright arc stands 42 degrees around the shadow of the head, the faint one at 51 with its colors turned around.
vec3 rainbow(float cosine) {
    float angle = degrees(fastAcos(clamp(-cosine, -1.0, 1.0)));
    if (angle > 56.0) {
        return vec3(0.0);
    }
    vec3 first = (angle - vec3(42.1, 41.4, 40.7)) / vec3(0.75, 0.65, 0.65);
    vec3 second = (angle - vec3(50.5, 51.7, 53.0)) / vec3(1.00, 0.90, 0.95);
    vec3 color = exp(-first * first) + 0.30 * exp(-second * second);
    // Violet at the inner edge, and the sky inside of the arc is brighter than outside
    color.r += 0.30 * exp(-sqr((angle - 40.1) / 0.45));
    return color + 0.10 * smoothstep(41.2, 39.0, angle);
}

vec4 airFog(vec3 direction, float away, bool sky, KeyLight key, SkyLight around, float noise) {
    // Behind the last block the sky has its own air
    away = sky ? min(away, max(far, 256.0)) : away;
    float reach = min(away, 320.0);
    float level = linearStep(0.0, 0.6, float(eyeBrightnessSmooth.y) / 240.0);
    float open = max(level, fogOpen);

    // A low sun lights up more of the haze, and it gathers over wet land
    float low = smoothstep(0.45, 0.05, key.direction.y);
    vec3 amount;
    amount.x = 0.00042 * FOG_DENSITY * (1.0 + 1.3 * low) * max(1.0 + 0.8 * biomeHumidity, 0.5);
    // Dust over dry land, damp air between the trees of a jungle or a swamp
    float dust = BIOME_FOG * biomeDry * (1.0 - biomeSnow);
    float damp = BIOME_FOG * biomeMarsh;
    amount.x *= 1.0 + 10.0 * dust + 8.0 * damp;
    amount.y = 0.0042 * RAIN_FOG * rainStrength * (1.0 + 0.6 * biomeSnow);
    float morning = fract(sunAngle + 0.5) - 0.5;
    morning = smoothstep(-0.07, -0.01, morning) * smoothstep(0.13, 0.05, morning);
#ifdef MODDED
    morning = 0.0;
#endif
#ifdef VALLEY_MIST
    // Woods and swamps hold it for longer. A trace is left at night, and over a swamp even at noon.
    float woods = smoothstep(0.05, 0.40, biomeHumidity);
    float night = smoothstep(0.50, 0.58, sunAngle);
#ifdef MODDED
    night = 0.0;
#endif
    amount.z = max(morning * (1.0 + 0.5 * woods), max(0.16 * night * woods, 0.07 * biomeMarsh));
    amount.z *= 0.022 * MORNING_MIST * (1.0 - rainStrength) * (1.0 - biomeDry);
#else
    amount.z = 0.0;
#endif

    // Haze takes the color of the sky behind it, so it never stands out against the horizon. The sun has a part
    // in that color, and only this part disappears in a shadow.
    vec3 horizon = softSky(normalize(vec3(direction.x, max(direction.y, 0.03), direction.z)));
    horizon *= mix(vec3(1.0), vec3(1.16, 0.97, 0.70), min(0.85 * dust, 1.0));
    horizon *= mix(vec3(1.0), vec3(0.86, 1.03, 0.88), min(0.60 * damp, 1.0));
    // The deep dark lies under the rock, its gloom comes from the spores of the sculk
    vec2 storm = stormForce();
    float blow = 0.044 * STORM_STRENGTH * max(storm.x, storm.y);
    vec3 grit = mix(vec3(1.0), vec3(1.08, 0.70, 0.38), storm.x);
    float gloom = 0.016 * BIOME_FOG * biomeDeep;
    float time = frameTimeCounter * 256.0 / 3600.0;
    float cosine = dot(direction, key.direction);
    vec3 sun = key.color * (PI * (0.7 * phase(cosine, 0.62) + 0.3 * phase(cosine, -0.2)));
    float share = luminance(sun) / (luminance(sun) + luminance(around.average) + 1e-5);
    share = min(0.85 * share * VOLUMETRIC_STRENGTH, 1.0);
    vec3 beam = sun * ((0.0007 + 0.0021 * low) * VOLUMETRIC_STRENGTH * (1.0 - 0.8 * rainStrength));
#ifndef VOLUMETRIC_LIGHT
    beam = vec3(0.0);
#endif

    vec3 start = sceneToShadow(vec3(0.0));
    vec3 stride = sceneToShadow(direction * reach) - start;
    vec3 sum = vec3(0.0);
    float through = 1.0;
    float lit = 0.0;
    int count = fogCount(reach, 96.0);
    for (int i = 0; i < count; i++) {
        vec2 x = fogStep(i, count, noise) * vec2(1.0, reach);
        vec3 world = cameraPosition + direction * (x.x * reach);
        vec3 light = fogShadow(start + stride * x.x, level).rgb * open;
        light *= highest(light) > 0.0 ? cloudShadow(world, key.direction) : 1.0;
        // No haze in caves. Where the sun shines in, there is an opening.
        vec2 density = airDensity(world, amount) * max(level, highest(light));
        float sand = blow > 0.0 ? blow * stormGust(world, time) * exp(-max(world.y - 62.0, 0.0) / 60.0) * level : 0.0;
        float murk = gloom > 0.0 ? gloom * (0.4 + 1.2 * valueNoise(world * 0.07 + vec3(time, 0.0, 2.0 * time))) : 0.0;
        float loss = density.x + density.y + murk + sand;
        float keep = exp(-loss * x.y);
        vec3 color = horizon * (1.0 - share + share * light) * density.x + (around.average + sun * light) * density.y;
        color += vec3(0.0009, 0.0042, 0.0050) * murk;
        color += grit * (around.average * 0.9 + sun * light * 0.5) * sand;
        sum += color * (through * (1.0 - keep) / max(loss, 1e-7));
        sum += beam * light * (through * x.y * exp(-0.008 * x.x * reach));
        through *= keep;
        lit += luminance(light) * x.y / reach;
    }

#if defined LAMP_FIELD && defined WATERFALLS
    // Fine drops over the foot of a waterfall. They are few blocks wide, so they get short steps of their own.
    float wet = 0.0;
    float span = min(away, 36.0);
    vec3 mist = vec3(0.0);
    for (int i = 0; i < 10; i++) {
        vec2 x = vec2((float(i) + noise) * 0.1, 0.1) * span;
        float drops = sprayAt(direction * x.x);
        if (drops > 0.004) {
            vec3 world = cameraPosition + direction * x.x;
            drops *= 0.45 + 1.1 * valueNoise(world * 0.9 + vec3(3.0 * time, -9.0 * time, 2.0 * time));
            mist += (around.average * open + sun * 0.35 * fogShadow(start + stride * (x.x / reach), level).rgb * open)
                  * (drops * x.y * exp(-wet));
            wet += 0.30 * drops * x.y;
        }
    }
    sum = sum * exp(-wet) + 0.30 * mist;
    through *= exp(-wet);
#endif

#ifdef POST_RAIN_RAINBOW
#ifndef MODDED
    // Wet ground under a clearing sky. While the rain begins it is the other way around.
    float clearing = smoothstep(0.05, 0.45, surfaceWetness() - rainStrength) * smoothstep(0.02, 0.10, sunVector.y);
    clearing *= (1.0 - biomeSnow) * (1.0 - biomeDry);
    if (clearing > 0.0) {
        sum += key.color * rainbow(cosine) * (0.080 * clearing * lit * (1.0 - exp(-0.010 * reach)));
    }
#endif
#endif

    // Distant Horizons goes on for kilometers, nothing in there changes fast enough for more steps
    if (away > reach) {
        float middle = cameraPosition.y + direction.y * 0.5 * (reach + away);
        float keep = exp(-airDensity(vec3(0.0, middle, 0.0), vec3(amount.xy, 0.0)).x * (away - reach));
        sum += horizon * (through * (1.0 - keep));
        through *= keep;
    }
    return vec4(sum, through);
}

#endif

#ifdef END

// Thin violet mist between the islands. It makes them look huge and never covers the sky.
vec4 airFog(vec3 direction, float away, bool sky, KeyLight key, SkyLight around, float noise) {
    float reach = min(away, max(far, 256.0));
    float cosine = dot(direction, key.direction);
    vec3 beam = key.color * (phase(cosine, 0.7) * 0.0042 * VOLUMETRIC_STRENGTH * END_FOG_DENSITY);
    vec3 color = endMist * ((0.8 + 5.5 * phase(cosine, 0.5)) * END_AMBIENT);
    float time = frameTimeCounter * 256.0 / 3600.0;

    vec3 start = sceneToShadow(vec3(0.0));
    vec3 stride = sceneToShadow(direction * reach) - start;
    vec3 sum = vec3(0.0);
    float through = 1.0;
    int count = fogCount(reach, 96.0);
    for (int i = 0; i < count; i++) {
        vec2 x = fogStep(i, count, noise) * vec2(1.0, reach);
        vec3 world = cameraPosition + direction * (x.x * reach);
        // It gathers at the height of the islands and sinks into the void below them
        float height = world.y - 52.0;
        float density = exp(-abs(height) / (height > 0.0 ? 34.0 : 60.0));
        density *= 0.4 + 1.2 * valueNoise(world * vec3(0.022, 0.05, 0.022) + vec3(2.0 * time, 0.0, time));
        density *= 0.0030 * END_FOG_DENSITY;
        float keep = exp(-density * x.y);
        sum += color * (through * (1.0 - keep));
#ifdef VOLUMETRIC_LIGHT
        sum += beam * quickShadow(start + stride * x.x).rgb * (through * x.y * exp(-0.012 * x.x * reach));
#endif
        through *= keep;
    }
    // In front of the sky only a trace of it is left, and that close to the horizon
    float open = sky ? 0.45 * smoothstep(0.20, 0.0, abs(direction.y)) : 1.0;
    return vec4(sum * open, mix(1.0, through, open));
}

#endif

#ifdef NETHER

vec4 airFog(vec3 direction, float away, bool sky, KeyLight key, SkyLight around, float noise) {
    float reach = sky ? max(far, 192.0) : away;
    vec3 sum = vec3(0.0);
    float through = 1.0;
    int count = fogCount(reach, 96.0);
    for (int i = 0; i < count; i++) {
        vec2 x = fogStep(i, count, noise) * reach;
        vec3 world = cameraPosition + direction * x.x;
        float keep = exp(-netherMist.a * hazeDensity(world) * x.y);
        vec3 color = hazeColor(direction, x.x / (x.x + 70.0));
        color += lavaTint * (0.30 * netherGlow.a * lavaReach(world.y));
        sum += color * (through * (1.0 - keep));
        through *= keep;
    }
    return vec4(sum, through);
}

#endif


//////////////////// Complete fog ////////////////////

// How fast lava and powder snow swallow the light per block
float nearFog() {
    return isEyeInWater == 2 ? 1.8 : isEyeInWater == 3 ? 0.8 : 0.0;
}

float blindFog() {
    return 0.40 * blindness + 0.11 * darknessFactor;
}

// Light in rgb, the visible part of the background in alpha. scene is the end of the ray and sky is true when
// nothing stands there.
vec4 renderFog(vec3 scene, bool sky, KeyLight key, SkyLight around, float noise) {
    float away = max(length(scene), 1e-3);
    vec3 direction = scene / away;
    vec4 fog;
    if (isEyeInWater == 2) {
        float keep = exp(-nearFog() * away);
        fog = vec4(vec3(2.4, 0.42, 0.03) * (LAVA_BRIGHTNESS * (1.0 - keep)), keep);
    } else if (isEyeInWater == 3) {
        float keep = exp(-nearFog() * away);
        fog = vec4((around.average * 0.8 + 0.02) * (1.0 - keep), keep);
#ifndef NETHER
    } else if (sunken) {
        fog = waterFog(direction, away, key, around, noise);
#endif
    } else {
        fog = airFog(direction, away, sky, key, around, noise);
    }
    // Blindness and the pulse of the warden hide everything but the next few blocks
    float dark = blindFog() * away;
    return fog * exp(-dark * vec4(0.5, 0.5, 0.5, 1.0));
}

// Puts the finished fog in front of a pixel
vec3 applyFog(vec3 color, vec4 fog, vec3 direction, float away) {
    vec3 keep = vec3(fog.a);
    if (sunken) {
        keep *= waterClear(waterAlong(direction, away), sunkenPath(away));
    }
    return color * keep + fog.rgb;
}
