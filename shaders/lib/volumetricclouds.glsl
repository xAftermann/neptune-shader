// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Clouds of the Overworld and the shadows they cast. Needs common and noise.
// All results are free of color: x is the light of the sun or the moon, y the light of the sky, z the part of the
// background that stays visible. overworldsky.glsl turns them into a color.
//
// Only renderClouds needs textures/cloudnoise.png. It is bound to colortex4 in the deferred passes, see tools/noisegen.py.

// Above the clouds the sun goes down a little later than on the ground
vec3 cloudLight(vec3 sun) {
    return sun.y > -0.06 ? sun : -sun;
}

#if defined OVERWORLD && !defined MODDED

const float cloudFloor = float(CLOUD_ALTITUDE);
const float cloudHeight = float(CLOUD_THICKNESS);
const float cloudLoss = 0.16 * CLOUD_DENSITY;   // light lost per block in the middle of a cloud

// Sizes of the patterns in blocks. All of them fit evenly into the way the clouds drift in an hour,
// so nothing jumps when the timer of the game starts over.
const float coverTile = 2048.0;
const float puffTile = coverTile / 5.0;
const float edgeTile = coverTile / 21.0;

float cloudHour = frameTimeCounter * CLOUD_SPEED / 3600.0;

// Rain clouds melt into the grey sky behind them much earlier than white ones
float cloudReach = mix(5200.0, 3000.0, rainStrength);


//////////////////// Shape ////////////////////

// Share of the sky that is covered, some regions are always cloudier than others
float cloudAmount(vec2 spot) {
    float region = textureLod(noisetex, spot / 15000.0 + 0.37, 0.0).b;
    return mix(0.44 * CLOUD_COVERAGE + 0.26 * (region - 0.5), 1.16 + 0.30 * region, rainStrength);
}

#if CLOUD_STYLE == 1
// The blocky clouds consist of columns. 128 of them fit into one tile of the pattern.
const float blockWide = coverTile / 128.0;

vec2 blockDrift() {
    return vec2(4.0 * cloudHour * coverTile, 0.0);
}
#endif

// 0 outside of the clouds, 1 in their middle
float cloudCover(vec2 spot, float amount) {
#if CLOUD_STYLE == 1
    spot = (floor((spot + blockDrift()) / blockWide) + 0.5) * blockWide;
    float map = textureLod(noisetex, spot / coverTile, 0.0).b;
    map = saturate((map - 1.0 + amount) / 0.42);
    return map > 0.14 ? 0.40 + 0.60 * map : 0.0;
#else
    float map = textureLod(noisetex, spot / coverTile + vec2(4.0 * cloudHour, 0.0), 0.0).b;
    return saturate((map - 1.0 + amount) / 0.42);
#endif
}

// x are round puffs, y is the torn edge
vec2 cloudNoise(vec3 p) {
    p = fract(p) * 64.0;
    float slice = floor(p.z);
    vec2 tile = vec2(mod(slice, 8.0), floor(slice / 8.0));
    vec4 n = textureLod(colortex4, (tile * 66.0 + 1.0 + p.xy) / 528.0, 0.0);
    return mix(n.rb, n.ga, p.z - slice);
}

// Almost flat floor, round top. Small clouds stay low, big ones use the whole height.
float cloudProfile(float height, float cover) {
    float roof = 0.24 + 0.76 * cover;
    return smoothstep(0.0, 0.18, height) * smoothstep(roof, roof * 0.42, height);
}

// Density in x, the cover above and below it in y. Without detail the result is softer, the light needs no sharp edges.
vec2 cloudDensity(vec3 p, float amount, bool detail) {
    float height = (p.y - cloudFloor) / cloudHeight;
    if (height <= 0.0 || height >= 1.0) {
        return vec2(0.0);
    }
    float cover = cloudCover(p.xz, amount);
    if (cover <= 0.0) {
        return vec2(0.0);
    }
    float shape = cover * cloudProfile(height, cover);
    p.x += 4.0 * cloudHour * coverTile;
    float puffs = cloudNoise((p / puffTile - vec3(0.0, 4.0 * cloudHour, 0.0)).xzy).x;
    // Where the cover runs out even the tallest puff is not enough for a cloud, crumbs in the blue sky look wrong
    float density = puffs * min(0.88 + 1.5 * cover, 1.18) + shape * 0.96 - 1.0;
    if (!detail) {
        return vec2(saturate(density * 2.2 - 0.1), cover);
    }
    if (density > 0.0) {
        // Small bumps eat into the edges and leave the middle alone
        float edge = cloudNoise((p / edgeTile - vec3(0.0, 40.0 * cloudHour, 0.0)).xzy).y;
        density -= 0.56 * (1.16 - edge) * (1.0 - saturate(density * 1.6));
    }
    return vec2(saturate(density * 5.0), cover);
}


//////////////////// Light ////////////////////

// Cloud between a point and the light, the steps grow because far details matter less
float cloudDepth(vec3 p, vec3 light, float amount) {
    float stride = 0.055 * cloudHeight;
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        p += light * stride;
        sum += cloudDensity(p, amount, false).x * stride;
        stride *= 1.9;
    }
    return sum * cloudLoss;
}

// Every time light is scattered again it gets weaker, spreads out more and travels farther through the cloud.
// Three rounds of that are enough for a soft glow inside instead of flat grey.
vec3 cloudPhase(float cosine) {
    vec3 result;
    float g = 1.0;
    for (int i = 0; i < 3; i++) {
        float value = 4.0 * PI * mix(phase(cosine, 0.78 * g), phase(cosine, -0.24 * g), 0.52);
        if (i == 0) {
            result.x = value;
        } else if (i == 1) {
            result.y = value;
        } else {
            result.z = value;
        }
        g *= 0.5;
    }
    return result * vec3(0.50, 0.35, 0.17);
}

#if CLOUD_STYLE == 1

// Height of a column in blocks, it grows in four steps
float blockHeight(vec2 spot, float amount) {
    float cover = cloudCover(spot, amount);
    return cover > 0.0 ? floor((cover - 0.40) * 6.6 + 1.0) * cloudHeight * 0.125 : 0.0;
}

// Cloud between a point and the light, every sample stands for the way since the last one
float blockDepth(vec3 p, vec3 light, float amount) {
    float before = 0.0;
    float stride = 5.0;
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        vec3 q = p + light * (before + 0.5 * stride);
        float height = q.y - cloudFloor;
        sum += height > 0.0 && height < blockHeight(q.xz, amount) ? stride : 0.0;
        before += stride;
        stride *= 1.8;
    }
    return sum * cloudLoss;
}

// Walks from column to column, so the edges stay sharp at any distance. limit is the distance to the terrain.
vec3 renderClouds(vec3 direction, float limit, vec3 light, float noise) {
    const float reach = 2600.0;
    float steep = abs(direction.y) < 0.0001 ? 0.0001 : direction.y;
    vec2 border = (vec2(cloudFloor, cloudFloor + 0.5 * cloudHeight) - cameraPosition.y) / steep;
    float start = max(min(border.x, border.y), 0.0);
    float end = min(max(border.x, border.y), min(limit, reach));
    if (start >= end) {
        return vec3(0.0, 0.0, 1.0);
    }
    float amount = cloudAmount(cameraPosition.xz + direction.xz * start);
    vec3 lobes = mix(cloudPhase(dot(direction, light)), vec3(0.16, 0.30, 0.22), rainStrength);

    // Borders between the columns along both axes
    vec2 way = direction.xz + vec2(equal(direction.xz, vec2(0.0))) * 1e-6;
    vec2 origin = (cameraPosition.xz + blockDrift()) / blockWide;
    vec2 stride = abs(blockWide / way);
    vec2 cell = floor(origin + way * (start + 0.001) / blockWide);
    vec2 next = (cell + step(0.0, way) - origin) * blockWide / way;

    vec2 sum = vec2(0.0);
    float through = 1.0;
    float t = start;
    float before = 0.0;
    float face = 0.0;
    for (int i = 0; i < 160 && t < end && through > 0.0; i++) {
        float leave = min(min(next.x, next.y), end);
        float height = blockHeight((cell + 0.5) * blockWide - blockDrift(), amount);
        if (height > 0.0) {
            // Part of the way inside of the box
            vec2 cut = (vec2(cloudFloor, cloudFloor + height) - cameraPosition.y) / steep;
            float from = max(t, min(cut.x, cut.y));
            float to = min(leave, max(cut.x, cut.y));
            if (to > from) {
                float keep = mix(1.0, exp(-2.2 * cloudLoss * (to - from)), smoothstep(reach, 0.45 * reach, from));
                vec3 p = cameraPosition + direction * (from + min(0.5 * (to - from), 3.0) * noise);
                float sun = dot(lobes, exp(-blockDepth(p, light, amount) * vec3(1.0, 0.30, 0.07)));
                // Top and floor see a different part of the sky than the sides, that keeps the edges readable.
                // Between two columns of the same cloud nothing changes.
                bool flatFace = from > t || t == start;
                bool inside = !flatFace && cameraPosition.y + direction.y * from < cloudFloor + before;
                face = flatFace ? (steep < 0.0 ? 0.20 : -0.14) : inside ? face : 0.0;
                float sky = 0.50 + 0.35 * saturate((p.y - cloudFloor) / (0.5 * cloudHeight)) + face;
                sum += vec2(sun, sky) * (through * (1.0 - keep));
                through *= keep;
                through = through < 0.015 ? 0.0 : through;
            }
        }
        before = height;
        t = leave;
        if (next.x < next.y) {
            next.x += stride.x;
            cell.x += way.x < 0.0 ? -1.0 : 1.0;
        } else {
            next.y += stride.y;
            cell.y += way.y < 0.0 ? -1.0 : 1.0;
        }
    }
    return vec3(sum, through);
}

#else

// Marches through the layer. limit is the distance to the terrain, noise moves the samples along the ray.
vec3 renderClouds(vec3 direction, float limit, vec3 light, float noise) {
    float steep = abs(direction.y) < 0.0001 ? 0.0001 : direction.y;
    vec2 border = (vec2(cloudFloor, cloudFloor + cloudHeight) - cameraPosition.y) / steep;
    float start = max(min(border.x, border.y), 0.0);
    float end = min(max(border.x, border.y), min(limit, cloudReach));
    if (start >= end) {
        return vec3(0.0, 0.0, 1.0);
    }

    // Every step is longer than the one before by the same factor
    const float shift = 60.0;
    int count = int(float(CLOUD_STEPS) * mix(1.7, 1.0, saturate(abs(direction.y) * 2.0)));
    float factor = pow((end + shift) / (start + shift), 1.0 / float(count));
    float jitter = pow(factor, noise);
    float before = start + shift;

    float amount = cloudAmount(cameraPosition.xz + direction.xz * start);
    float cosine = dot(direction, light);
    // Nobody can tell where the sun stands behind a closed cover
    vec3 lobes = mix(cloudPhase(cosine), vec3(0.16, 0.30, 0.22), rainStrength);
    float powder = 0.75 * saturate(0.6 - 0.6 * cosine);

    vec2 sum = vec2(0.0);
    float through = 1.0;
    for (int i = 0; i < count; i++) {
        float away = before * jitter - shift;
        float stride = before * (factor - 1.0);
        before *= factor;
        vec3 p = cameraPosition + direction * away;
        vec2 cloud = cloudDensity(p, amount, true);
        float density = cloud.x * smoothstep(cloudReach, 0.40 * cloudReach, away);
        if (density > 0.0) {
            float keep = exp(-density * cloudLoss * stride);
            float depth = cloudDepth(p, light, amount);
            float sun = dot(lobes, exp(-depth * vec3(1.0, 0.30, 0.07)));
            // Thin edges have nothing behind them that could send light back
            sun *= 1.0 - powder * exp(-9.0 * density);
            float height = saturate((p.y - cloudFloor) / cloudHeight);
            // Thick clouds keep their floor in the dark
            float sky = mix(0.62 - 0.38 * cloud.y, 1.0, height);
            sum += vec2(sun, sky) * (through * (1.0 - keep));
            through *= keep;
            if (through < 0.015) {
                through = 0.0;
                break;
            }
        }
    }
    return vec3(sum, through);
}

#endif

// Point in scene space that stands for the clouds in one direction. The way of the wind is already taken back,
// so previousScreen tells where they were on the screen one frame ago.
vec3 cloudAnchor(vec3 direction) {
    const float wind = 4.0 * coverTile * CLOUD_SPEED / 3600.0;
    float away = (cloudFloor + 0.35 * cloudHeight - cameraPosition.y) / (abs(direction.y) < 0.01 ? 0.01 : direction.y);
    return direction * clamp(away, 40.0, cloudReach) + vec3(wind * frameTime, 0.0, 0.0);
}

// Flat version with three lookups for reflections and fog
vec3 softClouds(vec3 direction, vec3 light) {
    if (direction.y < 0.02 || cameraPosition.y > cloudFloor) {
        return vec3(0.0, 0.0, 1.0);
    }
    float away = (cloudFloor + 0.3 * cloudHeight - cameraPosition.y) / direction.y;
    vec2 spot = cameraPosition.xz + direction.xz * away;
    float amount = cloudAmount(spot);
    float cover = cloudCover(spot, amount) * smoothstep(cloudReach, 0.40 * cloudReach, away);
    cover = saturate(cover * 1.25 - 0.25);
    vec2 towards = light.xz / max(abs(light.y), 0.25) * (0.35 * cloudHeight);
    float shade = cloudCover(spot + towards, amount) * 0.7 + cover * 0.3;
    float through = exp(-cover * cover * cloudLoss * cloudHeight * 0.9 / max(direction.y, 0.25));
    float sun = dot(cloudPhase(dot(direction, light)), exp(-shade * shade * vec3(6.0, 1.9, 0.45) * CLOUD_DENSITY));
    return vec3(sun, 0.55, 0.0) * (1.0 - through) + vec3(0.0, 0.0, through);
}

#endif


//////////////////// Shadows ////////////////////

// Part of the direct light that passes the clouds. Rain clouds cover everything, they already dim the light itself.
float cloudShadow(vec3 world, vec3 light) {
    float shade = 1.0;
#if defined OVERWORLD && !defined MODDED
#ifdef VOLUMETRIC_CLOUDS
#ifdef CLOUD_SHADOWS
    float rise = cloudFloor + 0.3 * cloudHeight - world.y;
    if (rise > 0.0) {
        vec2 spot = world.xz + light.xz * (rise / max(light.y, 0.12));
        float cover = cloudCover(spot, cloudAmount(spot));
        shade = 0.10 + 0.90 * exp(-4.2 * CLOUD_DENSITY * cover * cover);
        shade = mix(shade, 1.0, rainStrength);
    }
#endif
#endif
#endif
    return shade;
}


//////////////////// Ice clouds ////////////////////

// Thin threads far above everything else, drawn at full resolution. x is their light, y their cover.
vec2 cirrus(vec3 direction, vec3 light) {
#if defined OVERWORLD && !defined MODDED
    if (direction.y < 0.03 || rainStrength >= 1.0) {
        return vec2(0.0);
    }
    float hour = frameTimeCounter * CLOUD_SPEED / 3600.0;
    vec2 p = (cameraPosition.xz * 0.2 + direction.xz / (direction.y + 0.08) * 900.0) / 4200.0 + vec2(8.0 * hour, 0.0);
    // Wind of different speed pulls the ice into long curved threads
    vec2 bend = vec2(textureLod(noisetex, p * 0.5 + 0.21, 0.0).b, textureLod(noisetex, p * 0.5 + vec2(0.67, 0.43), 0.0).b) - 0.5;
    vec2 q = p + 0.085 * bend;
    float sheet = textureLod(noisetex, p + 0.16 * bend.yx + vec2(0.13, 0.57), 0.0).b;
    // Both matrices turn and stretch, steps of 0.5 in their first column let the drift close after an hour
    float threads = textureLod(noisetex, mat2(0.5, -2.5, 0.5, 3.75) * q + 0.31, 0.0).b * 0.62;
    threads += textureLod(noisetex, mat2(2.0, -8.5, 1.25, 12.25) * q + vec2(0.4, 0.8), 0.0).b * 0.38;
    float cover = smoothstep(0.46, 1.0, sheet) * smoothstep(0.22, 0.95, threads) * smoothstep(0.03, 0.25, direction.y);
    cover *= 0.62 * (1.0 - rainStrength);
    float cosine = dot(direction, light);
    float sun = 4.0 * PI * mix(phase(cosine, 0.80), phase(cosine, 0.0), 0.65) * 0.55;
    // Flat ice crystals bend light by 22 degrees, that draws a faint ring around the sun and the moon
    sun *= 1.0 + 0.7 * smoothstep(0.9205, 0.9285, cosine) * smoothstep(0.952, 0.930, cosine);
    return vec2(sun * cover, cover);
#else
    return vec2(0.0);
#endif
}
