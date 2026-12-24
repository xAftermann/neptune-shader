// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Sky and light of the End: black hole, glowing disk, nebula and stars. Empty in every other dimension.
// Needs common, noise, color, pbr, shadows and lighting. The vertex shader has to call prepareSky.

#ifdef END

// 2 = the ender dragon is close. Iris does not know this one and leaves it at 0.
uniform int bossBattle;

#ifdef VERTEX
flat out mat3 holeFrame;
flat out mat3 diskFrame;
flat out vec4 skyFlash;
#else
flat in mat3 holeFrame;   // right, up and towards the black hole, seen from the camera
flat in mat3 diskFrame;   // long axis of the disk on the sky, axis away from the camera, axis of rotation
flat in vec4 skyFlash;    // direction and strength of an End flash
#endif

// Mist between the islands, also the color that distant islands fade to
const vec3 endMist = vec3(0.105, 0.048, 0.235);


//////////////////// Light ////////////////////

#ifdef VERTEX

// Slow heartbeat during the dragon fight
float dragonPulse() {
#ifdef END_FLASH
    float beat = 0.5 + 0.5 * sin(frameTimeCounter * (917.0 * TAU / 3600.0));
    return bossBattle == 2 ? 1.0 + 0.22 * beat * beat * beat : 1.0;
#else
    return 1.0;
#endif
}

void prepareSky() {
    vec3 hole = sceneDirection(shadowLightPosition);
    vec3 right = normalize(cross(hole, vec3(0.0, 1.0, 0.0)));
    holeFrame = mat3(right, cross(right, hole), hole);

    // The left end of the disk hangs lower and its near side opens towards the camera
    const float roll = 0.24;
    float tilt = radians(max(float(BLACK_HOLE_TILT), 2.5));
    vec3 side = cos(roll) * holeFrame[0] + sin(roll) * holeFrame[1];
    vec3 axis = cos(tilt) * (cos(roll) * holeFrame[1] - sin(roll) * holeFrame[0]) - sin(tilt) * hole;
    diskFrame = mat3(side, cross(axis, side), axis);

    skyFlash = vec4(0.0, 1.0, 0.0, 0.0);
#ifdef END_FLASH
#ifdef IS_IRIS
    if (endFlashIntensity > 0.0) {
        skyFlash = vec4(sceneDirection(endFlashPosition), endFlashIntensity);
    }
#endif
#endif
}

// Lavender light of the disk, wide enough for soft shadows
KeyLight keyLight() {
    vec3 color = vec3(1.0, 0.70, 0.94) * (1.8 * END_LIGHT_STRENGTH) * dragonPulse();
    return KeyLight(sceneDirection(shadowLightPosition), color);
}

// Violet light from the nebula. More of it comes from above and from the side of the hole,
// so shaded walls still differ from each other.
SkyLight ambientLight() {
    vec3 base = vec3(0.24, 0.17, 0.42) * END_AMBIENT * dragonPulse();
    vec3 hole = sceneDirection(shadowLightPosition);
    vec3 warm = vec3(0.10, 0.045, 0.085) * END_AMBIENT;
    SkyLight sky;
    sky.average = base;
    sky.slopeX = warm * hole.x;
    sky.slopeY = warm * hole.y + base * 0.28;
    sky.slopeZ = warm * hole.z;
#ifdef END_FLASH
#ifdef IS_IRIS
    vec3 flash = vec3(0.34, 0.22, 0.52) * endFlashIntensity;
    vec3 towards = sceneDirection(endFlashPosition);
    sky.average += flash;
    sky.slopeX += flash * towards.x;
    sky.slopeY += flash * towards.y;
    sky.slopeZ += flash * towards.z;
#endif
#endif
    return sky;
}

#endif


//////////////////// Nebula and stars ////////////////////

// Light in rgb, the part of the stars that its dust hides in alpha. direction is given in the frame of the hole,
// so both keep their places next to each other at every height above the horizon.
vec4 nebula(vec3 direction, int octaves) {
    // One slow round per hour, the timer starts over after that
    float hour = frameTimeCounter * TAU / 3600.0;
    vec3 p = direction * 2.3 + vec3(26.0, 40.2, 25.4) + vec3(0.25 * cos(hour), 0.25 * sin(hour), 0.0);
    // The field is bent by itself, that turns round blobs into torn curtains
    vec3 warp = vec3(fractalNoise(p, 2), fractalNoise(p.yzx + 11.3, 2), fractalNoise(p.zxy + 23.9, 2)) - 0.5;
    vec3 q = p + warp * 1.9;
    float body = fractalNoise(q, octaves);
    float lines = silkNoise(q * 1.7 + warp.zxy * 1.6 + 41.0, octaves);

    // Purple clouds over a midnight blue base
    float cloud = smoothstep(0.36, 0.70, body + 0.16 * (lines - 0.42));
    vec3 color = mix(vec3(0.0055, 0.0052, 0.026), vec3(0.058, 0.016, 0.180), cloud);
    color += vec3(0.130, 0.042, 0.310) * cloud * cloud * smoothstep(0.30, 0.74, lines);

    // Pink ribbons, they sweep past the lower flanks of the hole
    float band = dot(direction, normalize(vec3(0.30, 0.90, 0.32))) - 0.10 + warp.x * 1.1;
    float ribbon = smoothstep(0.40, 0.84, lines) * exp(-7.5 * band * band) * smoothstep(0.34, 0.60, body);
    color += vec3(0.50, 0.018, 0.235) * ribbon;
    color += vec3(1.00, 0.20, 0.42) * (ribbon * ribbon * ribbon * 0.55);

    // Thin veins of blue dust
    float vein = smoothstep(0.52, 0.86, silkNoise(q * 1.35 - warp * 1.3 + 67.0, octaves)) * smoothstep(0.62, 0.42, body);
    color += mix(vec3(0.040, 0.060, 0.200), vec3(0.008, 0.110, 0.190), smoothstep(0.3, 0.6, lines)) * vein;

    // Dark lanes keep the bright parts from looking like fog
    float lane = smoothstep(0.52, 0.70, fractalNoise(q * 2.6 + 89.0, max(octaves - 1, 2)));
    color *= 1.0 - 0.7 * lane;
    return vec4(color * NEBULA_INTENSITY, saturate(0.75 * cloud + 0.8 * lane + ribbon));
}

vec3 endStars(vec3 direction) {
    vec3 sum = vec3(0.0);
    // Clusters and empty regions
    float crowd = 0.25 + 1.6 * smoothstep(0.25, 0.80, valueNoise(direction * 5.0 + 40.0));
    for (int i = 0; i < 3; i++) {
        vec4 star = starLayer(direction, 26.0 * float(1 + 2 * i), i == 0 ? 0.30 : 0.42, i);
        // Violet to blue white, a few are golden
        float kelvin = mix(5200.0, 24000.0, star.y);
        vec3 color = mix(blackbody(kelvin), vec3(0.86, 0.62, 1.0), 0.45 * step(0.55, star.z));
        float twinkle = 1.0 + 0.22 * sin(frameTimeCounter * flickerSpeed(1.1 + 2.3 * star.z) + TAU * star.w);
        sum += color * (star.x * twinkle);
    }
    return sum * (crowd * END_STAR_BRIGHTNESS);
}


//////////////////// Black hole ////////////////////

#ifdef BLACK_HOLE

// Lengths are measured in radii of the event horizon
const float holeDistance = 25.0;
const float holeEdge = 2.598076;    // light that passes closer than this never comes back
const float diskStart = 2.85;
const float diskEnd = 12.5;

// Path of light around the hole. ray.x is 1 / distance, ray.y its change per angle, and the curve follows
// u'' = 1.5 u u - u. One step of fourth order, 28 of them are off by 0.01 degrees.
vec2 followLight(vec2 ray, float angle) {
    float a = ray.x * (1.5 * ray.x - 1.0);
    float u = ray.x + angle * (0.5 * ray.y + 0.125 * angle * a);
    float b = u * (1.5 * u - 1.0);
    u = ray.x + angle * (ray.y + 0.5 * angle * b);
    float c = u * (1.5 * u - 1.0);
    return ray + angle * vec2(ray.y + angle * (a + 2.0 * b) / 6.0, (a + 4.0 * b + c) / 6.0);
}

// Long threads along the orbits. The angle is a point on a circle in 3D noise, so there is no seam.
float diskThreads(vec2 spot, float away, float age, float seed) {
    // Kepler: the inner gas needs less time for a turn
    float turn = age * BLACK_HOLE_SPEED * 1.15 * inversesqrt(away * away * away);
    spot = rotation(turn - 5.0 / away) * spot;
    vec3 p = vec3(spot * 1.5, away * 1.25 + seed);
    float sum = 0.0;
    float weight = 0.42;
    for (int i = 0; i < 5; i++) {
        sum += valueNoise(p) * weight;
        weight *= 0.68;
        p *= vec3(1.75, 1.75, 2.15);
    }
    return sum / 1.1217;
}

// Light of the disk in rgb, its cover in alpha. spot is the place on the disk as a unit vector,
// path the direction of the ray in the frame of the disk.
vec4 diskGlow(vec2 spot, float away, vec3 path) {
    // The gas is a thin layer. Two lookups at different heights move against each other like a real volume.
    float height = 0.045 * away;
    vec2 shift = path.xy * (height / max(abs(path.z), 0.16));

    // Orbits of different speed would wind the pattern up forever. Two copies take turns instead,
    // each one starts over while the other one is visible. 90 rounds fit into the hour of the timer.
    float clock = frameTimeCounter / 40.0;
    float threads = 0.0;
    float energy = 0.0;
    for (int i = 0; i < 2; i++) {
        float part = clock + 0.5 * float(i);
        float seed = mod(floor(part), 90.0) * 7.31 + 31.0 * float(i);
        part = fract(part);
        float weight = 1.0 - abs(2.0 * part - 1.0);
        vec2 p = spot * away + shift * (i == 0 ? 1.0 : -1.0);
        float r = max(length(p), 1.0);
        threads += (diskThreads(p / r, r, (part - 0.5) * 40.0, seed) - 0.5) * weight;
        energy += weight * weight;
    }
    threads = threads * inversesqrt(energy) + 0.5;

    // Gas on the left side comes towards us. That makes it brighter and shifts its color to white.
    float speed = sqrt(0.5 / (away - 1.0));
    float towards = dot(vec2(spot.y, -spot.x), path.xy);
    float boost = sqrt(1.0 - speed * speed) / (1.0 - speed * towards);
    boost = pow(boost, 3.0 * DISK_DOPPLER);

    float radius = (away - diskStart) / (diskEnd - diskStart);
    float heat = saturate(radius * 1.12 - 0.20 * (threads - 0.5) - 0.07 * (boost - 1.0));
    vec3 color = mix(vec3(1.0, 0.86, 0.90), vec3(1.0, 0.23, 0.44), smoothstep(0.0, 0.15, heat));
    color = mix(color, vec3(0.96, 0.045, 0.46), smoothstep(0.10, 0.36, heat));
    color = mix(color, vec3(0.40, 0.15, 0.95), smoothstep(0.38, 0.86, heat));

    float thread = smoothstep(0.30, 0.78, threads);
    float bright = 30.0 * exp(-11.0 * radius) + 3.4 * exp(-2.7 * radius) + 0.22;
    bright *= 0.16 + 1.9 * thread * thread;

    // A flat look through the layer meets more gas
    float gas = smoothstep(0.0, 0.05, radius) * smoothstep(1.0, 0.42, radius + 0.55 * (0.5 - threads));
    gas *= (0.35 + 2.4 * thread) * mix(1.7, 0.55, radius);
    float cover = 1.0 - exp(-gas * 0.32 / max(abs(path.z), 0.16));
    return vec4(color * (bright * boost * DISK_BRIGHTNESS * cover), cover);
}

// Follows one ray from the camera. direction becomes the one it arrives from, the result is the light of the disk
// in rgb and the part of the background that is still visible in alpha.
vec4 blackHole(inout vec3 direction, float pixelAngle) {
    float along = dot(direction, holeFrame[2]);
    vec3 aside = direction - holeFrame[2] * along;
    float offset = max(length(aside), 1e-5);
    aside /= offset;

    // The size option scales the angle, so the perspective of the disk never changes
    float angle = atan(offset, along);
    float psi = min(angle / BLACK_HOLE_SIZE, PI);
    float s = max(sin(psi), 1e-4);
    float c = cos(psi);
    const float slow = sqrt(1.0 - 1.0 / holeDistance);
    float miss = holeDistance * s / slow;

    // Far away the bend is short enough for a formula
    float bent = (1.0 + c) / (s * holeDistance) + 2.945 / (miss * miss) * (1.0 - psi / PI);
    vec4 result = vec4(0.0, 0.0, 0.0, 1.0);

    if (miss < 15.0 && c > 0.0) {
        // Everything happens in the plane of camera, hole and ray. start and side are its axes in the frame of the disk.
        vec3 start = -holeFrame[2] * diskFrame;
        vec3 side = aside * diskFrame;
        float meet = atan(start.z, -side.z);
        vec2 ray = vec2(1.0, slow * c / s) / holeDistance;
        const float turn = 2.5 * PI / float(BLACK_HOLE_STEPS);
        float passed = 0.0;
        vec3 hit[2] = vec3[2](vec3(0.0), vec3(0.0));
        int hits = 0;
        bool free = false;
        for (int i = 0; i < BLACK_HOLE_STEPS; i++) {
            vec2 next = followLight(ray, turn);
            // The plane of the disk is crossed once every half turn
            if (meet < passed + turn && hits < 2) {
                vec3 spot = vec3(followLight(ray, meet - passed), meet);
                if (hits == 0) {
                    hit[0] = spot;
                } else {
                    hit[1] = spot;
                }
                hits++;
                meet += PI;
            }
            if (next.x <= 0.0) {
                float rest = atan(ray.x, -ray.y);
                ray = followLight(ray, rest);
                passed += rest - ray.x / ray.y;
                free = true;
                break;
            }
            if (next.x > 1.0) {
                break;
            }
            ray = next;
            passed += turn;
        }
        bent = mix(free ? passed - PI + psi : bent, bent, smoothstep(13.5, 15.0, miss));

        for (int i = 0; i < 2; i++) {
            vec3 spot = i == 0 ? hit[0] : hit[1];
            if (spot.x > 1.0 / diskEnd && spot.x < 1.0 / diskStart) {
                float cosine = cos(spot.z);
                float sine = sin(spot.z);
                vec3 outward = cosine * start + sine * side;
                vec3 path = normalize((cosine * side - sine * start) - outward * (spot.y / spot.x));
                vec4 glow = diskGlow(normalize(outward.xy), 1.0 / spot.x, path);
                result.rgb += glow.rgb * result.a;
                result.a *= 1.0 - glow.a;
            }
        }

        // Light that circled the hole before it got away piles up in a thin ring at the edge of the shadow
        float unit = holeDistance * pixelAngle / BLACK_HOLE_SIZE;
        float shadowed = linearStep(holeEdge - unit, holeEdge + unit, miss);
        float left = -dot(aside, diskFrame[0]);
        float ring = max(miss / holeEdge - 1.0, 0.0);
        ring = 26.0 * exp(-ring / (0.014 + 0.5 * unit / holeEdge)) + 0.28 * exp(-ring * 7.0);
        ring *= exp2(left * 2.4 * DISK_DOPPLER) * DISK_BRIGHTNESS * shadowed;
        result.rgb += mix(vec3(1.0, 0.56, 0.76), vec3(1.0, 0.90, 0.95), 0.5 + 0.5 * left) * (ring * result.a);
        // The whole sky is squeezed into the narrow gap around the shadow, darker it sets off the ring
        result.a *= shadowed * (0.12 + 0.88 * smoothstep(1.0, 1.7, miss / holeEdge));
    }

    // Faint rings travel outward and bend the sky a little on their way, like waves on water
    float wave = log(miss) * 1.7 - 128.0 / 3600.0 * frameTimeCounter * BLACK_HOLE_SPEED;
    vec2 around = vec2(dot(aside, holeFrame[0]), dot(aside, holeFrame[1]));
    float wide = valueNoise(vec3(around * 0.9, wave * 8.0));
    float rings = 0.6 * wide + 0.4 * valueNoise(vec3(around * 1.4 + 9.0, wave * 24.0));
    rings = smoothstep(0.50, 0.78, rings) - 0.25;
    float reach = smoothstep(4.0, 9.0, miss) * exp(-0.06 * miss) * smoothstep(-0.2, 0.3, c);
    // Only the wide rings bend the sky, narrow ones would stretch the stars into lines
    bent += 0.05 * s * (wide - 0.5) * reach;
    result.a *= 1.0 + 1.5 * rings * reach;
    result.rgb += vec3(0.045, 0.018, 0.070) * (max(rings, 0.0) * reach * result.a);

    // Glow of the gas that surrounds the disk
    result.rgb += vec3(0.26, 0.045, 0.20) * (DISK_BRIGHTNESS * result.a / (1.0 + 0.02 * miss * miss * miss));

    // Nothing bends right behind the camera, all directions meet there
    angle -= bent * BLACK_HOLE_SIZE * smoothstep(PI, 0.7 * PI, angle);
    direction = holeFrame[2] * cos(angle) + aside * sin(angle);
    return result;
}

#endif


//////////////////// Sky ////////////////////

vec3 endSky(vec3 direction, float pixelAngle, int octaves, bool stars) {
    vec4 front = vec4(0.0, 0.0, 0.0, 1.0);
#ifdef BLACK_HOLE
    front = blackHole(direction, pixelAngle);
#endif
    if (front.a > 0.0) {
        // A flash lights up the gas around it
        float flash = skyFlash.w * phase(dot(direction, skyFlash.xyz), 0.6) * 10.0;
        direction = direction * holeFrame;
        vec4 gas = nebula(direction, octaves);
        vec3 back = gas.rgb * (1.0 + 2.2 * flash) + vec3(0.11, 0.06, 0.20) * flash * (0.3 + gas.a);
        if (stars) {
            back += endStars(direction) * (1.0 - gas.a);
#ifdef SHOOTING_STARS
            back += vec3(0.86, 0.60, 1.20) * (0.60 * meteor(direction, 24.0, 0.50, 7000));
#endif
        }
        front.rgb += back * front.a;
    }
    return front.rgb;
}

// Full detail for the pixels of the sky. There are no clouds in the End, the second argument is for the Overworld.
vec3 renderSky(vec3 direction, vec4 clouds, vec2 noise) {
    float pixelAngle = 2.0 / (gbufferProjection[1].y * viewSize.y);
    return hideSteps(endSky(direction, pixelAngle, NEBULA_DETAIL, true), noise.x);
}

// Without stars and fine threads, for reflections and fog
vec3 softSky(vec3 direction) {
    return min(endSky(direction, 0.008, 3, false), vec3(12.0));
}

#endif
