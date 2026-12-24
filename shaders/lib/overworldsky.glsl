// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Sky and light of the Overworld: air, sun, moon, stars, Milky Way and aurora. Empty in every other dimension.
// Needs common, noise, color, pbr, shadows, lighting and volumetricclouds. The vertex shader has to call
// prepareSky before keyLight and ambientLight.

#ifdef OVERWORLD

#ifdef VERTEX
flat out vec3 sunVector;
flat out vec4 skyState;
flat out vec4 overcast;
flat out vec3 cloudSun;
flat out vec3 cloudSky;
flat out vec4 skyFlash;
flat out float flashHard;
#else
flat in vec3 sunVector;   // scene space, the moon stands on the opposite side
flat in vec4 skyState;    // visibility of the stars, strength of the aurora, light of the moon, turn of the stars
flat in vec4 overcast;    // light of the rain clouds, how much of the sky they cover
flat in vec3 cloudSun;    // light of the sun or the moon at the height of the clouds
flat in vec3 cloudSky;    // light from everywhere else that reaches them
flat in vec4 skyFlash;    // direction and strength of a lightning
flat in float flashHard;  // 1 for a bolt that lights the land, 0 for a flash that stays inside of the clouds
#endif

// Solar eclipse: 0 on a normal day, 1 while the moon covers the whole sun. It follows the height of the sun,
// so the moon comes in during the morning, covers the sun around noon and leaves in the afternoon.
float eclipseCover() {
#if SOLAR_ECLIPSE == 0
    return 0.0;
#else
#if SOLAR_ECLIPSE == 1
    // The new moon of every fourth moon cycle, one day out of 32
    if (worldDay % 32 != 28) {
        return 0.0;
    }
#endif
    return smoothstep(0.62, 0.93, sunVector.y / cos(radians(sunPathRotation)));
#endif
}

// Light above the air, in the units of lighting.glsl. A total eclipse leaves a dim twilight.
#if SOLAR_ECLIPSE == 0
const float sunPower = 8.5;
#else
#define sunPower (8.5 * (1.0 - 0.985 * eclipseCover()))
#endif
#if BLOOD_MOON == 0
const vec3 moonTint = vec3(0.74, 0.88, 1.08);
const vec3 moonFace = vec3(1.0);
const vec3 nightHue = vec3(0.0011, 0.0019, 0.0034);
#else
#if BLOOD_MOON == 1
float bloodShare = moonPhase == 0 ? 1.0 : 0.0;
#else
const float bloodShare = 1.0;
#endif
vec3 moonTint = mix(vec3(0.74, 0.88, 1.08), vec3(0.90, 0.085, 0.105), bloodShare);
vec3 moonFace = mix(vec3(1.0), vec3(1.10, 0.13, 0.07), bloodShare);
vec3 nightHue = mix(vec3(0.0011, 0.0019, 0.0034), vec3(0.0038, 0.0009, 0.0013), bloodShare);
#endif
const vec3 flashTint = vec3(0.62, 0.74, 1.00);


//////////////////// Air ////////////////////

// Lengths in kilometers, everything else per kilometer at sea level
const float planetRadius = 6360.0;
const float airRadius = 6460.0;
const float eyeHeight = 0.2;
const vec2 airThickness = vec2(8.0, 1.2);   // height at which air and haze drop to a third
const vec3 airScatter = vec3(0.005802, 0.013558, 0.033100);
const float hazeScatter = 0.003996;
const float hazeLoss = 0.004440;
const vec3 ozoneLoss = vec3(0.000910, 0.002633, 0.000119);

// Ozone floats between 10 and 40 kilometers, this is the part of it above a height
float ozoneAbove(float height) {
    float x = saturate((height - 10.0) / 30.0);
    return 15.0 * (x < 0.5 ? 1.0 - 2.0 * x * x : 2.0 * (1.0 - x) * (1.0 - x));
}

// Amount of air and haze at a height, 1 at sea level
vec2 airAmount(float height) {
    return exp(-height / airThickness);
}

// Part of the light that survives the way into space. rise is the sine of the angle above the horizon.
// Closed form for a round planet, off by 6 percent at most. Below the horizon the ray first has to pass
// its lowest point, so the shadow of the planet comes for free.
vec3 clearness(float height, vec2 amount, float rise) {
    const vec2 span = 1.12837917 * sqrt(0.5 * PI * 6365.0 * airThickness);
    const vec2 slope = sqrt(0.5 * 6365.0 / airThickness);
    float low = (planetRadius + height) * sqrt(max(1.0 - rise * rise, 0.0)) - planetRadius;
    vec2 x = abs(rise) * slope;
    vec2 path = span * amount / (x + sqrt(x * x + 1.27323954));
    float ozone = ozoneAbove(height);
    if (rise < 0.0) {
        path = 1.77245385 * span * exp(min(-low / airThickness, vec2(12.0))) - path;
        ozone = 2.0 * ozoneAbove(low) - ozone;
    }
    float slant = (planetRadius + low) / (planetRadius + 25.0);
    ozone *= inversesqrt(max(1.0 - slant * slant, 0.0035));
    return exp(-(path.x * airScatter + path.y * hazeLoss + ozone * ozoneLoss));
}

vec3 clearness(float height, float rise) {
    return clearness(height, airAmount(height), rise);
}

// Light that was scattered more than once. Fitted to a reference with all orders of scattering.
vec3 scatteredBefore(float height, float rise) {
    float x = rise + 0.008 * sqrt(height);
    x *= inversesqrt(x * x + 0.09);
    float k = height / (height + 32.0);
    vec3 power = vec3(-6.232, -6.592, -6.468) + k * vec3(-1.152, -1.259, 0.072);
    power += x * (vec3(8.239, 9.740, 9.838) + k * vec3(0.515, 0.384, -0.943));
    power += x * x * (vec3(-13.179, -14.096, -13.783) + x * vec3(8.544, 8.368, 8.001));
    return exp(power);
}

// Dust scatters most of the light forward. The narrow part is the glow right next to the sun.
float hazePhase(float cosine) {
    return 0.94 * phase(cosine, 0.76) + 0.06 * phase(cosine, 0.96);
}

// Light of the air itself. Sun and moon both shine into it during twilight.
vec3 airLight(vec3 direction, int steps) {
    // Soft limit at the horizon, the ground is not part of this sky
    float rise = min(0.5 * (direction.y + sqrt(direction.y * direction.y + 0.0009)), 1.0);
    const float radius = planetRadius + eyeHeight;
    float end = sqrt(radius * radius * (rise * rise - 1.0) + airRadius * airRadius) - radius * rise;

    float towards = dot(direction, sunVector);
    float airPhase = 0.0596831 * (1.0 + towards * towards);
    float sunHaze = hazePhase(towards);
    float moonHaze = hazePhase(-towards);
    bool day = sunVector.y > -0.16;
    bool night = sunVector.y < -0.03;

    vec3 sum = vec3(0.0);
    vec3 through = vec3(1.0);
    float before = 0.0;
    for (int i = 0; i < steps; i++) {
        // Short steps close to the camera, where the air is thick
        float middle = (float(i) + 0.5) / float(steps);
        float border = (float(i) + 1.0) / float(steps);
        float t = end * middle * middle * middle;
        border *= end * border * border;
        float away = sqrt(radius * radius + t * (t + 2.0 * radius * rise));
        float height = max(away - planetRadius, 0.0);

        vec2 amount = airAmount(height);
        vec3 air = amount.x * airScatter;
        float haze = amount.y * hazeScatter;
        vec3 loss = air + amount.y * hazeLoss + max(1.0 - abs(height - 25.0) / 15.0, 0.0) * ozoneLoss;

        // Height of the sun as seen from this spot, far away it is already lower or higher
        float local = (radius * sunVector.y + t * towards) / away;
        vec3 light = vec3(0.0);
        if (day) {
            light = (air * airPhase + haze * sunHaze) * clearness(height, amount, local);
            light = (light + (air + haze) * scatteredBefore(height, local)) * sunPower;
        }
        if (night) {
            vec3 pale = (air * airPhase + haze * moonHaze) * clearness(height, amount, -local);
            light += (pale + (air + haze) * scatteredBefore(height, -local)) * moonTint * skyState.z;
        }

        vec3 keep = exp(-loss * (border - before));
        sum += through * light * (1.0 - keep) / loss;
        through *= keep;
        before = border;
    }
    return sum * PI;
}


//////////////////// Sun and moon ////////////////////

// North pole of the sky, sun and moon turn around it
const vec3 skyPole = vec3(0.0, -sin(radians(sunPathRotation)), -cos(radians(sunPathRotation)));

vec3 sunDisk(vec3 direction, float pixelAngle) {
    float away = length(direction - sunVector) / keySize;
    float edge = 0.5 * pixelAngle / keySize;
    vec3 light = vec3(0.0);
    float open = 1.0;
#if SOLAR_ECLIPSE > 0
    float cover = eclipseCover();
    if (cover > 0.0) {
        // The moon comes in from the west and is a little larger than the sun
        vec3 side = normalize(cross(skyPole, sunVector));
        vec3 moon = normalize(sunVector + side * (2.15 * keySize * (1.0 - cover)));
        float hidden = length(direction - moon) / (1.03 * keySize);
        open = linearStep(1.0 - edge, 1.0 + edge, hidden);
        // The thin outer air of the sun only shows while all of it is covered, with streamers along its field
        float total = smoothstep(0.90, 1.0, cover);
        if (total > 0.0 && hidden > 1.0) {
            vec3 offset = direction - sunVector;
            float angle = atan(dot(offset, side), dot(offset, skyPole));
            float rays = 0.55 + 0.45 * valueNoise(vec2(angle * 5.0, 2.7)) * valueNoise(vec2(angle * 13.0, 8.1));
            light += vec3(0.84, 0.91, 1.0) * (9.0 * total * rays * exp(-1.7 * max(away - 1.0, 0.0)));
        }
        // Diamond ring: the last bead of the sun right before and right after the full cover
        vec3 bead = normalize(sunVector - side * keySize);
        float ring = smoothstep(0.80, 0.93, cover) - smoothstep(0.96, 1.0, cover);
        light += vec3(1.0, 0.97, 0.92) * (260.0 * ring * exp(-7.0 * length(direction - bead) / keySize));
    }
#endif
    if (away > 1.0 + edge) {
        return light;
    }
    // The rim shows higher and cooler gas, it is darker and a little more orange
    float depth = sqrt(max(1.0 - away * away, 0.003));
    vec3 rim = exp2(log2(depth) * vec3(0.40, 0.54, 0.74));
    return light + rim * (400.0 * linearStep(1.0 + edge, 1.0 - edge, away) * open);
}

// Light in rgb, cover in alpha. The dark side is still a solid ball in front of the stars.
vec4 moonDisk(vec3 direction, float pixelAngle) {
    const float radius = 0.034 * MOON_SIZE;
    vec3 center = -sunVector;
    vec3 offset = direction - center;
    float away = length(offset) / radius;
    float edge = 0.5 * pixelAngle / radius;
    if (away > 1.0 + edge) {
        return vec4(0.0);
    }
    vec2 spot = vec2(dot(offset, cross(skyPole, center)), dot(offset, skyPole)) / radius;
    vec3 n = vec3(spot, sqrt(max(1.0 - dot(spot, spot), 0.0)));

    // Dark seas of old lava, rough highlands and a few young craters
    float seas = fractalNoise(n * 1.55 + vec3(8.3, 2.1, 5.2), 5);
    seas = smoothstep(0.44, 0.57, seas);
    float rough = fractalNoise(n * 8.0 + 31.0, 3);
    vec2 crater = cellNoise(n.xy * (3.2 - 0.6 * n.z) + 4.7, 0.0);
    float albedo = mix(1.0, 0.50, seas) * (0.80 + 0.40 * rough);
    albedo *= 1.0 + 0.35 * exp(-55.0 * crater.x * crater.x) * (1.0 - 0.6 * seas);

    // Phase 0 is the full moon, the shadow then grows from the west to the east.
    // Dust reflects the light straight back, so the full moon has no shading at all.
    float angle = float(moonPhase) * 0.25 * PI;
    float facing = n.x * sin(angle) + n.z * cos(angle);
    facing += (rough - 0.5) * 0.12 * abs(sin(angle));
    float light = max(2.0 * facing / (max(facing, 0.0) + n.z + 0.02), 0.0);
    vec3 color = moonFace * vec3(1.0, 0.95, 0.88) * (0.20 * albedo * min(light, 1.15));
    // Light of the full earth on the dark side
    color += moonFace * vec3(0.0012, 0.0017, 0.0025) * albedo;
    return vec4(color * nightLight, linearStep(1.0 + edge, 1.0 - edge, away));
}


//////////////////// Stars ////////////////////

// Radiance of space. The frame turns with the sun, so the stars rise and set like in the game.
vec3 starSky(vec3 direction) {
    vec3 d = vec3(dot(direction, sunVector), dot(direction, cross(skyPole, sunVector)), dot(direction, skyPole));
    d.xy = rotation(skyState.w) * d.xy;
    vec3 sum = vec3(0.0);

    // Milky Way: a bright core, long arms and dark dust that splits the band into two
    float band = 0.0;
    float dust = 0.0;
    float visible = smoothstep(0.35, 1.0, skyState.x);
    if (MILKY_WAY * visible > 0.0) {
        const mat3 galaxy = mat3(0.6476, 0.7285, 0.2220, 0.5293, -0.2201, -0.8193, -0.5480, 0.6481, -0.5291);
        vec3 g = d * galaxy;
        float bulge = exp(2.6 * (g.x - 1.0));
        float wide = 0.15 + 0.13 * bulge;
        if (abs(g.z) < 2.4 * wide + 0.03) {
            vec3 p = g * vec3(4.0, 4.0, 6.0) + 13.0;
            vec3 warp = vec3(fractalNoise(p, 4), fractalNoise(p.yzx + 7.1, 4), fractalNoise(p.zxy + 3.9, 4)) - 0.5;
            float middle = g.z + 0.08 * warp.x;
            band = exp(-middle * middle / (wide * wide)) * smoothstep(2.4 * wide + 0.03, 2.0 * wide, abs(g.z)) * visible;
            float clouds = fractalNoise(g * 14.0 + warp * 2.0, 6);
            float smoke = fractalNoise(g * vec3(9.0, 9.0, 15.0) + warp * 4.5 + 50.0, 6);
            float lane = g.z + 0.16 * warp.y;
            lane = exp(-lane * lane / (0.20 * wide * wide));
            dust = smoothstep(0.42, 0.60, smoke * (0.55 + 0.55 * lane));
            float glow = band * (0.18 + 0.82 * band) * (0.30 + 1.5 * smoothstep(0.30, 0.75, clouds)) * (0.45 + 1.1 * bulge);
            vec3 color = mix(vec3(0.60, 0.76, 1.08), vec3(1.06, 0.88, 0.70), saturate(bulge * 1.7));
            sum += color * mix(vec3(1.0), vec3(0.22, 0.15, 0.11), dust) * (glow * 0.020 * MILKY_WAY);
            // Young gas glows pink along the dark lanes
            float gas = smoothstep(0.62, 0.76, fractalNoise(g * 16.0 + 80.0, 4)) * lane;
            sum += vec3(0.0062, 0.0012, 0.0030) * (gas * (1.0 - 0.6 * dust) * MILKY_WAY);
            // It drowns in the thick air above the horizon
            sum *= smoothstep(0.0, 0.35, direction.y);
        }
    }

    // Air is never still, low stars twinkle the most
    float shake = 0.10 + 0.35 * exp(-5.0 * max(direction.y, 0.0));
    for (int i = 0; i < 4; i++) {
        float cells = i == 0 ? 18.0 : i == 1 ? 44.0 : i == 2 ? 100.0 : 250.0;
        float chance = i == 3 ? 0.85 * band * MILKY_WAY : 0.28;
        vec4 star = starLayer(d, cells, max(chance, 0.001), i);
        vec3 color = blackbody(mix(3800.0, 16000.0, 0.5 * star.y * (star.y + 1.0)));
        float twinkle = 1.0 + shake * sin(frameTimeCounter * flickerSpeed(2.2 + 5.0 * star.z) + TAU * star.w);
        float size = i == 0 ? 0.130 : i == 1 ? 0.070 : i == 2 ? 0.045 : 0.040;
        sum += color * (star.x * twinkle * size * (1.0 - 0.7 * dust));
    }
    return sum * (STAR_BRIGHTNESS * skyState.x);
}


//////////////////// Neptune ////////////////////

#ifdef NEPTUNE_PLANET

// Faint blue planet with rings, it crosses the sky with the moon. Light in rgb, cover in alpha.
vec4 ringedPlanet(vec3 direction, float pixelAngle) {
    const float radius = 0.047;
    vec3 east = cross(skyPole, sunVector);
    vec3 center = normalize(-0.58 * sunVector - 0.52 * east + 0.63 * skyPole);
    vec3 offset = direction - center;
    if (dot(offset, offset) > sqr(2.5 * radius)) {
        return vec4(0.0);
    }
    vec3 right = normalize(cross(skyPole, center));
    vec2 p = rotation(0.42) * vec2(dot(offset, right), dot(offset, cross(center, right))) / radius;
    float edge = 0.5 * pixelAngle / radius;
    const vec3 light = vec3(-0.62, 0.36, 0.70);

    // Cloud bands and one dark storm
    float ball = linearStep(1.0 + edge, 1.0 - edge, length(p));
    vec3 n = vec3(p, sqrt(max(1.0 - dot(p, p), 0.0)));
    float bands = fractalNoise(vec2(n.x * 0.9, n.y * 5.0 + 0.5 * n.x * n.x) + 17.0, 4);
    vec3 color = mix(vec3(0.05, 0.14, 0.56), vec3(0.20, 0.52, 0.95), smoothstep(0.30, 0.70, bands));
    vec2 storm = (n.xy - vec2(-0.25, -0.28)) * vec2(4.5, 9.0);
    color *= 1.0 - 0.45 * exp(-dot(storm, storm));
    float day = saturate(dot(n, light));
    color *= 0.03 + 0.97 * day;
    // Thin air glows at the rim
    color += vec3(0.10, 0.34, 0.70) * (pow5(1.0 - n.z) * 0.8 * saturate(day + 0.15));
    vec4 planet = vec4(color, 1.0) * ball;

    // The rings are seen from slightly above, the lower half passes in front
    float wide = length(vec2(p.x, p.y / 0.26));
    float ring = smoothstep(1.38, 1.46, wide) * smoothstep(2.30, 2.18, wide);
    if (ring > 0.0) {
        ring *= 0.35 + 0.65 * valueNoise(vec2(wide * 17.0, 3.5));
        ring *= 1.0 - 0.85 * smoothstep(0.05, 0.02, abs(wide - 1.93));
        // Shadow of the planet on the far side
        float shade = p.y > 0.0 ? smoothstep(0.75, 1.1, abs(p.x - 0.75)) : 1.0;
        vec4 ice = vec4(vec3(0.46, 0.60, 0.80) * (0.12 + 0.88 * shade), 1.0) * (0.60 * ring);
        planet = p.y > 0.0 ? planet + ice * (1.0 - planet.a) : ice + planet * (1.0 - ice.a);
    }
    planet.rgb *= 0.055 * nightLight;
    return planet * skyState.x;
}

#endif


//////////////////// Aurora ////////////////////

// Curtains of light that stand on the lines of the magnetic field. Teal at the sharp lower edge, violet far above.
vec3 auroraLight(vec3 direction, float noise) {
    if (direction.y < 0.03) {
        return vec3(0.0);
    }
    const int count = 14;
    // The timer starts over after an hour, all movements run in circles that close by then
    float hour = frameTimeCounter * TAU / 3600.0;
    vec2 drift = 1.6 * vec2(cos(5.0 * hour), sin(5.0 * hour));
    vec2 sway = 0.8 * vec2(sin(23.0 * hour), cos(23.0 * hour));
    vec2 stride = direction.xz / (direction.y + 0.08);
    float patches = smoothstep(0.35, 0.70, valueNoise(stride * 0.35 + drift * 0.4 + 23.0));
    if (patches <= 0.0) {
        return vec3(0.0);
    }
    vec3 sum = vec3(0.0);
    for (int i = 0; i < count; i++) {
        // Most of the light comes from the lower part, so do most of the samples
        float x = (float(i) + noise) / float(count);
        float part = x * x;
        vec2 p = stride * (1.0 + 1.2 * part) * 0.66 + drift;
        vec2 bend = valueNoise2(p * 0.8 + sway) - 0.5;
        bend += 0.40 * (valueNoise2(p * 2.7 + 11.0 - sway) - 0.5);
        p += bend * 2.1;
        float line = 1.0 - abs(2.0 * valueNoise(vec2(p.x * 0.45, p.y * 1.25) + 71.0) - 1.0);
        line *= line;
        line *= line;
        line *= line * line;
        // Fine rays inside of the curtain
        float rays = valueNoise(vec2(p.x * 11.0, p.y * 4.0) + 5.0 * sway);
        rays = 0.25 + 1.7 * rays * rays * (1.0 + part);
        float height = smoothstep(0.0, 0.05, part) * exp(-3.6 * part);
        vec3 color = mix(vec3(0.04, 1.00, 0.66), vec3(0.40, 0.17, 1.00), smoothstep(0.08, 0.62, part));
        sum += color * (line * rays * height * x);
    }
    float fade = smoothstep(0.03, 0.25, direction.y);
    return sum * (patches * fade * skyState.y * 0.42 / float(count));
}


//////////////////// Complete sky ////////////////////

// Rain clouds are darker towards the horizon. Below it the sky fades into the color of far away ground.
vec3 coverSky(vec3 sky, vec3 direction) {
    sky = mix(sky, overcast.rgb * (0.62 + 0.38 * saturate(direction.y * 1.5)), overcast.a);
    float near = max(dot(direction, skyFlash.xyz), 0.0);
    sky += flashTint * (skyFlash.w * overcast.a * (0.12 + 0.9 * pow5(near) * near * near));
    return sky * (1.0 - 0.65 * smoothstep(0.0, 0.7, -direction.y));
}

// clouds comes from volumetricclouds.glsl: sunlight, sky light and visibility of everything behind them.
// space is the part of the sky that only shows up in the gaps.
vec3 addClouds(vec3 sky, vec3 space, vec3 direction, vec3 clouds) {
    // Far clouds sink into the color of the air in front of them
    float air = exp(-0.00009 * float(CLOUD_ALTITUDE) / max(direction.y, 0.012));
    vec3 light = clouds.r * cloudSun + clouds.g * cloudSky;
    float near = max(dot(direction, skyFlash.xyz), 0.0);
    light += flashTint * (clouds.g * skyFlash.w * (0.25 + 3.0 * pow5(near) * pow5(near)));
    return (sky + space) * clouds.b + light * air + sky * ((1.0 - clouds.b) * (1.0 - air));
}

#ifndef MODDED

// Before clouds, rain and lightning
vec3 clearSky(vec3 direction) {
    vec3 sky = airLight(direction, 6);
    // Even a night without moon is not black, the air itself glows a little
    float low = 1.0 - saturate(direction.y);
    sky += nightHue * ((0.6 + 0.9 * low * low) * nightLight);
    return sky + vec3(0.0010, 0.0060, 0.0048) * (skyState.y * saturate(direction.y * 3.0));
}

// The light of the sky is the average of 16 directions. One vertex needs long for all of them, and three passes want
// the result. So composite writes them side by side into 16 pixels, and the next frame only has to add them up.
vec3 skySample(int index) {
    float height = (float(index) + 0.5) / 16.0;
    float angle = 2.39996323 * float(index);
    vec2 side = vec2(cos(angle), sin(angle)) * sqrt(1.0 - height * height);
    return vec3(side.x, height, side.y);
}

// Position of the sun that belongs to the 16 pixels
vec4 skyStamp() {
    return vec4(sunVector, 1.0 + skyState.y);
}

vec4 storeSky(int index) {
    return index < 16 ? vec4(clearSky(skySample(index)), 1.0) : skyStamp();
}

#endif

// Without sun, moon and stars. For fog, reflections and the light of the sky.
vec3 softSky(vec3 direction) {
#ifdef MODDED
    return mix(toLinear(fogColor), toLinear(skyColor), smoothstep(-0.05, 0.45, direction.y)) * 1.6;
#else
    return coverSky(clearSky(direction), direction);
#endif
}

// Everything, for the pixels of the sky itself. noise.x hides the steps of the buffer, noise.y the ones of the aurora.
vec3 renderSky(vec3 direction, vec4 clouds, vec2 noise) {
#ifdef MODDED
    return softSky(direction);
#else
    float pixelAngle = 2.0 / (gbufferProjection[1].y * viewSize.y);
    vec3 sky = airLight(direction, 9);
#if SOLAR_ECLIPSE > 0
    // Outside of the shadow of the moon the sun still shines, that ring glows orange all around the horizon
    sky += vec3(1.0, 0.42, 0.16) * (0.035 * eclipseCover() * exp(-8.0 * max(direction.y, 0.0)));
#endif
    float low = 1.0 - saturate(direction.y);
    sky += nightHue * ((0.6 + 0.9 * low * low) * nightLight);

    vec3 space = vec3(0.0);
    if (direction.y > -0.02 && clouds.b > 0.0 && overcast.a < 1.0) {
        space = sunDisk(direction, pixelAngle);
        if (skyState.x > 0.0) {
            space += starSky(direction);
#ifdef SHOOTING_STARS
            space += vec3(0.78, 0.92, 1.10) * (0.55 * skyState.x * meteor(direction, 9.0, 0.45, worldDay * 37));
#endif
#ifdef NEPTUNE_PLANET
            vec4 planet = ringedPlanet(direction, pixelAngle);
            space = space * (1.0 - planet.a) + planet.rgb;
#endif
        }
        if (sunVector.y < 0.08) {
            vec4 moon = moonDisk(direction, pixelAngle);
            space = mix(space, moon.rgb, moon.a);
        }
        // The planet hides them slowly, the sharp edge would show in front of distant terrain
        space *= clearness(eyeHeight, max(direction.y, 0.0)) * smoothstep(-0.02, 0.0, direction.y);
#if AURORA > 0
        if (skyState.y > 0.0) {
            space += auroraLight(direction, noise.y);
        }
#endif
        space *= sqr(1.0 - overcast.a);
    }
    sky = coverSky(sky, direction);
#ifdef CIRRUS_CLOUDS
    // The ice is so high up that it still glows long after sunset
    vec3 high = cloudLight(sunVector);
    vec2 ice = cirrus(direction, high);
    if (ice.y > 0.0) {
        vec3 light = dot(high, sunVector) > 0.0 ? vec3(sunPower) : moonTint * skyState.z;
        light = light * clearness(9.0, high.y) * ice.x + cloudSky * ice.y;
        sky = sky * (1.0 - ice.y) + light;
        space *= 1.0 - ice.y;
    }
#endif
    return hideSteps(addClouds(sky, space, direction, clouds.rgb), noise.x);
#endif
}


//////////////////// Light ////////////////////

#ifdef VERTEX

KeyLight keyResult;
SkyLight skyResult;

// Flashes inside of the clouds while it thunders, also when no bolt reaches the ground. The time is cut into slots,
// each slot may hold one flash with two or three flickers that die away.
vec4 sheetLightning(float storm) {
    const float slotLength = 1.7;
    float slot = floor(frameTimeCounter / slotLength);
    vec4 dice = fract(sin(vec4(slot * 12.9898, slot * 78.233, slot * 37.719, slot * 4.581) + vec4(1.3, 2.9, 5.1, 7.7)) * 43758.5453);
    float t = frameTimeCounter - slot * slotLength - 0.9 * dice.y;
    if (dice.x > 0.06 + 0.34 * storm || t < 0.0) {
        return vec4(0.0, 1.0, 0.0, 0.0);
    }
    float flicker = exp(-7.0 * t) + 0.6 * step(0.12, t) * exp(-9.0 * (t - 0.12)) + 0.35 * step(0.31, t) * exp(-10.0 * (t - 0.31));
    float turn = TAU * dice.z;
    vec3 toward = normalize(vec3(cos(turn), 0.22 + 0.4 * dice.w, sin(turn)));
    return vec4(toward, 0.55 * LIGHTNING_FLASH * storm * flicker);
}

void prepareSky() {
    sunVector = sceneDirection(sunPosition);
    vec3 key = sceneDirection(shadowLightPosition);
    bool day = dot(key, sunVector) > 0.0;
    float storm = 0.0;
#ifdef IS_IRIS
    storm = thunderStrength * rainStrength;
#endif

    skyState = vec4(0.0);
    overcast = vec4(0.0);
    cloudSun = vec3(0.0);
    cloudSky = vec3(0.0);
    skyFlash = vec4(0.0, 1.0, 0.0, 0.0);
    flashHard = 1.0;

    // A new moon gives a quarter of the light of a full one
    float lit = 0.5 + 0.5 * cos(float(moonPhase) * 0.25 * PI);
    skyState.z = 0.06 * nightLight * (0.25 + 0.75 * lit);
    vec3 power = day ? vec3(sunPower) : moonTint * skyState.z;

    // Near the horizon the light fades out, there it changes from the sun to the moon
    vec3 direct = power * clearness(eyeHeight, key.y) * smoothstep(0.0, 0.055, key.y);

#ifdef MODDED
    vec3 above = softSky(vec3(0.0, 1.0, 0.0));
    vec3 around = softSky(vec3(1.0, 0.0, 0.0));
    // A black sky at noon means that this world has no sun
    direct *= day ? linearStep(0.02, 0.15, highest(skyColor)) : 1.0;
    skyResult = SkyLight(around * 0.6 + above * 0.25, vec3(0.0), above * 0.45, vec3(0.0));
    keyResult = KeyLight(key, direct * (SUNLIGHT_STRENGTH * (1.0 - 0.9 * rainStrength)));
#else
    skyState.x = smoothstep(-0.02, -0.17, sunVector.y);
#if SOLAR_ECLIPSE > 0
    skyState.x = max(skyState.x, 0.8 * smoothstep(0.85, 1.0, eclipseCover()));
#endif
    skyState.w = TAU * float(worldDay % 64) / 64.0;
#if AURORA == 2
    skyState.y = AURORA_BRIGHTNESS * smoothstep(-0.10, -0.24, sunVector.y);
#elif AURORA == 1
    skyState.y = AURORA_BRIGHTNESS * smoothstep(-0.10, -0.24, sunVector.y) * max(biomeFrost, biomeSnow);
#endif

    // Average of the clear sky. In the first frame, or when the time of day has jumped, there is nothing to read.
    SkyLight sky = SkyLight(vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
    vec4 change = texelFetch(colortex7, lightTexel(31), 0) - skyStamp();
    bool stored = dot(change, change) < 0.0002;
    if (stored) {
        for (int i = 0; i < 16; i++) {
            addSky(sky, skySample(i), texelFetch(colortex7, lightTexel(15 + i), 0).rgb, 1.0 / 32.0);
        }
    } else {
        for (int i = 0; i < 16; i++) {
            addSky(sky, skySample(i), clearSky(skySample(i)), 1.0 / 32.0);
        }
    }

    // Thick clouds let a part of all that light through and mix its colors
    vec3 total = sky.average + sky.slopeY + direct * key.y;
    vec3 grey = mix(vec3(luminance(total)), total, 0.30) * vec3(0.89, 0.98, 1.12);
    overcast = vec4(grey * mix(0.15, 0.055, storm), rainStrength);
    sky.average = mix(sky.average, 0.5 * overcast.rgb, overcast.a);
    sky.slopeX *= 1.0 - overcast.a;
    sky.slopeY = mix(sky.slopeY, 0.5 * overcast.rgb, overcast.a);
    sky.slopeZ *= 1.0 - overcast.a;
    direct *= 1.0 - 0.94 * rainStrength;

    // The ground reflects light back to walls and ceilings, snow does it best
    vec3 ground = mix(vec3(0.17, 0.18, 0.13), vec3(0.55, 0.58, 0.62), max(biomeSnow, biomeFrost) * 0.8);
    ground *= sky.average + sky.slopeY + direct * key.y;
    sky.average += 0.5 * ground;
    sky.slopeY -= 0.5 * ground;

    // Clouds see the sun a little longer than the ground does
    vec3 high = cloudLight(sunVector);
    bool sunlit = dot(high, sunVector) > 0.0;
    cloudSun = (sunlit ? vec3(sunPower) : moonTint * (skyState.z * smoothstep(0.06, 0.12, high.y))) * clearness(2.5, high.y);
    // A sunset is pure red up there, the glow of the sky around it adds some rose
    cloudSun = mix(cloudSun, luminance(cloudSun) * vec3(1.9, 0.72, 0.80), 0.45 * smoothstep(0.10, 0.0, abs(high.y)));
    // Rain clouds get the color of the grey sky between them, so the cover has no edge at the horizon
    cloudSun = mix(cloudSun, overcast.rgb * 2.6, rainStrength);
    cloudSky = mix(sky.average, overcast.rgb * mix(0.75, 0.60, storm), rainStrength);

#ifdef IS_IRIS
    if (lightningBoltPosition.w > 0.5) {
        vec3 bolt = lightningBoltPosition.xyz + vec3(0.0, 90.0, 0.0);
        skyFlash = vec4(normalize(bolt), LIGHTNING_FLASH * exp(-length(bolt) * 0.0016));
    } else if (storm > 0.0) {
        skyFlash = sheetLightning(storm);
        flashHard = 0.0;
    }
#else
    // The game paints its black night sky bright for a moment
    skyFlash.w = LIGHTNING_FLASH * saturate(luminance(skyColor) * 2.6) * rainStrength * linearStep(-0.2, -0.3, sunVector.y);
#endif
    vec3 flash = flashTint * (mix(0.15, 0.45, flashHard) * skyFlash.w);
    sky.average += flash;
    sky.slopeX += flash * skyFlash.x;
    sky.slopeY += flash * skyFlash.y;
    sky.slopeZ += flash * skyFlash.z;

    skyResult = sky;
    keyResult = KeyLight(key, direct * SUNLIGHT_STRENGTH);
#endif
}

// Sun or moon, whichever is above the horizon
KeyLight keyLight() {
    return keyResult;
}

SkyLight ambientLight() {
    vec4 strength = vec4(SKYLIGHT_STRENGTH);
    return SkyLight(skyResult.average * strength.x, skyResult.slopeX * strength.y, skyResult.slopeY * strength.z, skyResult.slopeZ * strength.w);
}

#endif

#endif
