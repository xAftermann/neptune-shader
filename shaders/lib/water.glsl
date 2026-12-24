// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Waves, rain, puddles, caustics and everything that water does to light.
// Needs common, noise, color, pbr, shadows and lighting. Reads the memory in lightTexel 11 to 13.
//
// INVARIANT: next to the eye the surface is flat and lies where the game thinks it is (eyeCalm). Everything that moves the
// mesh of the water has to go through it, or the picture and isEyeInWater disagree while the eye comes through the surface.
// INVARIANT: haloclineShare is 0 without the mod NeptuneWater, the water is then the same as before.

// The timer of the game starts over after an hour. Every wave runs a whole number of times in it, and the noise
// repeats after 256 cells, so its speed is a multiple of this one.
const float scrollSpeed = 256.0 / 3600.0;

// Most waves follow the wind, the next one always comes from the other side of it
vec2 waveWay(vec2 wind, int index) {
    float side = 0.35 * float((index & 1) == 0 ? -index : index + 1);
    return (wind + vec2(-wind.y, wind.x) * side) * inversesqrt(1.0 + side * side);
}


//////////////////// Waves ////////////////////

// Long waves over deep water. Every point of the surface moves on a circle, that makes crests narrow and valleys wide.
// move is the way of the point, tilt the sum of all slopes with the squeeze at the crests in y.
void longWaves(vec2 spot, float wide, out vec3 move, out vec3 tilt) {
    move = vec3(0.0);
    tilt = vec3(0.0);
    float hour = frameTimeCounter / 3600.0;
    // Waves travel in groups, without them the pattern looks woven
    vec2 drift = 3.0 * vec2(sin(9.0 * TAU * hour), cos(9.0 * TAU * hour));
    float group = (0.5 + valueNoise(spot * 0.045 + drift + 50.0)) * (1.0 + 0.7 * rainStrength);

    float number = TAU / 13.0;
    float height = 0.045 * WAVE_HEIGHT;
    int count = rainStrength > 0.0 ? 6 : 4;
    for (int i = 0; i < count; i++) {
        // The last two only run in a storm, faster than the others
        float power = height * (i < 4 ? group : 1.6 * rainStrength) * smoothstep(3.0, 1.0, wide * number);
        float speed = sqrt(9.81 * number) * (i < 4 ? 0.8 : 1.6) * WAVE_SPEED;
        float turns = floor(speed * 3600.0 / TAU + 0.5) * hour;
        vec2 way = waveWay(vec2(0.83, 0.5578), i);
        float angle = number * dot(way, spot) - TAU * fract(turns);
        vec2 circle = vec2(sin(angle), cos(angle)) * power;
        move += vec3(-way.x * circle.x, circle.y, -way.y * circle.x);
        tilt += vec3(way.x * circle.x, circle.y, way.y * circle.x) * number;
        number *= 1.6;
        height *= 0.66;
    }
}

// Small ripples that run along a direction and change their shape on the way. Slope in x and y,
// the slopes of all ripples that are too small for a pixel in z.
vec3 ripples(vec2 spot, vec2 wind, float flow, float wide) {
    vec3 sum = vec3(0.0);
    float scale = 0.45;
    float steep = 0.17 * WAVE_HEIGHT * (1.0 + 0.8 * rainStrength);
    float speed = 6.0 * WAVE_SPEED;
    for (int i = 0; i < WAVE_DETAIL; i++) {
        vec2 way = waveWay(wind, i);
        vec2 side = vec2(-way.y, way.x);
        // Crests are twice as long as they are wide, and fine ripples gather on the larger ones
        vec2 p = spot - 0.25 * sum.xy;
        vec2 stretch = vec2(scale, 0.5 * scale);
        vec3 q = vec3(vec2(dot(way, p), dot(side, p)) * stretch, 0.0);
        vec2 turns = floor(vec2(speed + flow * scale / scrollSpeed, 0.6 * speed + 2.0) + 0.5);
        q += vec3(-turns.x, 0.0, turns.y) * (scrollSpeed * frameTimeCounter) + vec3(0.0, 0.0, 41.0 * float(i));
        vec3 n = noiseSlope(q);
        // The square makes narrow crests out of round hills
        vec2 slope = 2.0 * n.x * n.yz * vec2(1.0, 0.5) * steep;
        float keep = smoothstep(0.75, 0.20, wide * scale);
        sum.xy += (way * slope.x + side * slope.y) * keep;
        sum.z += steep * steep * 0.09 * (1.0 - keep * keep);
        scale *= 1.85;
        steep *= 0.86;
        speed *= 1.36;
    }
    return sum;
}

// How much of the waves is left at a vertex, 0 around an eye that is level with the water. The corners of the block with the
// eye are up to 1.42 away, so that block stays perfectly flat. scene is the vertex before it moves.
float eyeCalm(vec3 scene) {
    return mix(smoothstep(1.5, 4.0, length(scene.xz)), 1.0, smoothstep(0.35, 1.2, abs(scene.y)));
}

// Way of a vertex on the surface. spot is its position in the world.
vec3 waveOffset(vec2 spot) {
#ifdef WATER_WAVES
    vec3 move;
    vec3 tilt;
    longWaves(spot, 0.0, move, tilt);
    // Never higher than the blocks on the shore
    return move * vec3(0.5, 1.0, 0.5) / (1.0 + 6.0 * abs(move.y));
#else
    return vec3(0.0);
#endif
}

// Normal in scene space, roughness in alpha. face is the normal of the block face, calm goes down to 0 for still water
// and wide is the size of a pixel on the surface.
vec4 waterNormal(vec3 world, vec3 face, float calm, float wide) {
    vec3 normal;
    float lost;
    if (abs(face.y) < 0.5) {
        // Falling water
        vec3 side = normalize(vec3(face.z, 0.0, -face.x));
        vec3 small = ripples(vec2(-world.y, dot(world, side)), vec2(1.0, 0.0), 2.4, wide);
        normal = normalize(face + vec3(0.0, small.x, 0.0) - side * small.y);
        lost = small.z;
    } else {
        // Seen from below it is the same surface turned around
        float side = face.y < 0.0 ? -1.0 : 1.0;
        vec2 slant = face.xz * side;
        // On a slope the ripples run downhill with the water
        float flow = length(slant);
        bool still = flow < 0.02;
        vec2 wind = still ? vec2(0.83, 0.5578) : slant / flow;
        vec3 small = ripples(world.xz, wind, still ? 0.0 : 1.4, wide);
        vec3 tilt = vec3(0.0);
        if (still) {
            vec3 move;
            longWaves(world.xz, wide, move, tilt);
        }
        vec2 slope = (tilt.xz - small.xy) * calm + slant;
        normal = normalize(vec3(slope.x, 1.0 - min(tilt.y * calm, 0.5), slope.y)) * side;
        lost = small.z * calm * calm;
    }
    // Waves that got too small to see still spread the light
    return vec4(normal, sqrt(sqrt(0.0009 * 0.0009 + 2.0 * lost)));
}


//////////////////// Rain ////////////////////

// Slope of the rings that the drops leave on water and puddles
vec2 rainRings(vec2 spot, float wide) {
    vec2 slope = vec2(0.0);
#ifdef RAIN_RIPPLES
    float strength = rainStrength * smoothstep(0.05, 0.015, wide);
    if (strength > 0.0) {
        for (int i = 0; i < 3; i++) {
            // One drop per square, the ring never leaves it. 4500 rounds fit into the hour of the timer.
            vec2 p = spot * 1.3 + vec2(0.37, 0.71) * float(i);
            ivec2 cell = ivec2(floor(p));
            float clock = frameTimeCounter * 1.25 + random(cell + 613 * i);
            float age = fract(clock);
            vec2 offset = p - vec2(cell) - (0.36 + 0.28 * random2(cell + ivec2((int(clock) % 4500) * 37, 1009 * i)));
            float away = length(offset);
            float x = away - 0.34 * age;
            float ring = sin(x * 75.0) * exp(-x * x * 520.0);
            float fade = (1.0 - age) * (1.0 - age) * smoothstep(0.0, 0.10, age) * smoothstep(0.36, 0.30, away);
            slope += offset * (ring * fade / max(away, 0.02));
        }
    }
    slope *= 0.42 * strength;
#endif
    return slope;
}

// Rises while it rains and then falls slowly, the fog pass remembers it
float surfaceWetness() {
    return texelFetch(colortex7, lightTexel(11), 0).x;
}

// Fresh snow on a surface: x how much of it is white, yz how the edge of the layer leans. The fog pass remembers how
// long it has been snowing. Snow lies on what looks up to the open sky, and lamps melt it.
vec3 snowCover(vec3 world, vec3 face, vec2 light, bool moves) {
    float snow = SNOW_COVER * texelFetch(colortex7, lightTexel(14), 0).x * biomeSnow;
    snow *= linearStep(0.86, 0.95, light.y) * linearStep(0.86, 0.70, light.x) * smoothstep(0.25, 0.80, face.y);
    if (snow <= 0.002) {
        return vec3(0.0);
    }
    if (moves) {
        // The world slides along under a walking animal, its snow must not
        return vec3(0.85 * snow, 0.0, 0.0);
    }
    vec3 at = vec3(textureLod(noisetex, world.xz / 23.0, 0.0).b, valueNoise2((world.xz + world.y * vec2(0.37, 0.61)) * 5.0));
    float map = 0.58 * at.x + 0.27 * at.y + 0.15 * valueNoise(world.xz * 17.0 + world.y * 3.0);
    float edge = 1.12 * (1.0 - snow) - 0.06;
    float cover = smoothstep(edge - 0.045, edge + 0.045, map);
    vec2 lean = (at.yz - 0.5) * (0.10 + 0.9 * cover * (1.0 - cover));
    return vec3(cover, lean);
}

// How soaked the ground is in x, standing water in y. level is the sky light of the spot.
// Plants count as ground that faces up but hold no puddles, leave y out for them.
vec2 rainWetness(vec3 world, vec3 face, float level, float porosity) {
    // Ground under a roof stays dry, so do deserts and snow
    float wet = surfaceWetness() * linearStep(0.88, 0.97, level) * (1.0 - biomeDry) * (1.0 - biomeSnow);
    if (wet <= 0.0) {
        return vec2(0.0);
    }
    float puddle = 0.0;
    if (RAIN_PUDDLES > 0.0 && face.y > 0.9) {
        // The value of this channel is its own coverage
        float map = mix(textureLod(noisetex, world.xz / 56.0, 0.0).b, textureLod(noisetex, world.xz / 11.0 + 0.4, 0.0).b, 0.22);
        float share = 0.46 * RAIN_PUDDLES * wet * (1.0 - 0.6 * porosity);
        puddle = smoothstep(1.0 - share, 1.08 - share, map);
    }
    return vec2(wet * (0.4 + 0.6 * saturate(face.y)), puddle);
}


//////////////////// Optics ////////////////////

// A body of water, both values count per block
struct Water {
    vec3 loss;   // light that gets lost on the way
    vec3 glow;   // light that is thrown to the side
    float murk;  // 1 for an ordinary ocean, blurs what stands far away
};

// tint is the linear water color of the biome. Red disappears first, then green, and what is left is deep blue.
Water waterBody(vec3 tint) {
    tint = clamp(tint / max(highest(tint), 0.001), 0.015, 1.0);
    // Dull colors stand for mud
    float mud = lowest(tint);
    Water biome;
    biome.loss = -log(tint) / 18.0 + 0.036 + 0.22 * mud;
    biome.glow = (0.0040 + 0.0090 * tint) * (1.0 + 3.0 * mud);
    Water water;
    water.loss = mix(vec3(0.290, 0.050, 0.044), biome.loss, WATER_TINT) * WATER_FOG;
    water.glow = mix(vec3(0.0020, 0.0122, 0.0140), biome.glow, WATER_TINT) * WATER_FOG;
    water.murk = 1.0;
    return water;
}

// Ordinary water for everything that does not know its biome
Water plainWater() {
    return waterBody(vec3(0.050, 0.181, 0.776));
}

// How used the eyes are to the water, 0 right after a dive. The fog pass counts it up.
float underwaterAdapt() {
#ifdef UNDERWATER_EYE_ADAPTATION
    return texelFetch(colortex7, lightTexel(11), 0).z;
#else
    return 1.0;
#endif
}

// The first blocks around the eye keep their colors. Instead of the real way through the water this counts
// less for the closest part, the difference fades out smoothly and far away it is a fixed amount.
const float sunkenNear = UNDERWATER_CLARITY == 0 ? 5.0 : UNDERWATER_CLARITY == 1 ? 8.0 : 11.0;

float sunkenPath(float away) {
    return away - 0.8 * sunkenNear * (1.0 - exp(-away / sunkenNear));
}

// How much one block at this distance counts, the slope of sunkenPath
float sunkenWeight(float away) {
    return 1.0 - 0.8 * exp(-away / sunkenNear);
}

// The water color as the game sends it, only below the surface. It only sends its fog color, the difference to
// ordinary fog leads back to the water color of swamps and warm seas. Seas that the loader knows get their own character.
vec3 gameTint() {
    vec3 fog = hueOf(toLinear(fogColor) + 0.0005);
    vec3 tint = vec3(0.064, 0.233, 1.0) * sqrt(fog / vec3(0.060, 0.060, 1.0));
    // Coral reefs bright turquoise, cold seas glacial cyan, rivers emerald and swamps olive
    vec4 sea = vec4(0.10, 0.62, 1.00, 1.0) * seaWarm + vec4(0.17, 0.68, 0.94, 1.0) * seaCold;
    sea += vec4(0.07, 0.58, 0.62, 1.0) * seaRiver + vec4(0.42, 0.52, 0.16, 1.0) * seaSwamp;
    return mix(tint, sea.rgb / max(sea.a, 1e-3), saturate(sea.a));
}

// The same color, remembered. While the surface runs through the picture the game switches to the color of the air
// from one frame to the next, the water in the lower half must not.
vec3 sunkenTint() {
    vec4 last = texelFetch(colortex7, lightTexel(13), 0);
    return last.a > 0.5 ? last.rgb : isEyeInWater == 1 ? gameTint() : vec3(0.050, 0.181, 0.776);
}

// Water of one color as it looks from inside
Water sunkenWater(vec3 tint, float murk) {
    Water water = waterBody(tint);
    // Blocks below the sea, in a lake inside a mountain the sky light tells instead
    float level = float(eyeBrightnessSmooth.y) / 240.0;
    float depth = max(62.0 - cameraPosition.y, 15.0 * (1.0 - level));
    float deep = smoothstep(4.0, 24.0, depth);
    float day = smoothstep(-0.04, 0.14, sin(TAU * sunAngle));
    // Glassy turquoise in the sunny shallows, navy and indigo further down, silver navy at night
    vec3 shade = mix(vec3(0.80, 1.14, 1.00), vec3(0.60, 0.70, 1.20), deep);
    shade = mix(vec3(0.94, 0.98, 1.10), shade, day);
    water.glow *= shade;
    water.glow = mix(vec3(luminance(water.glow)), water.glow, 0.62 + 0.38 * day);

    // Clear seas, the settings and the eyes thin the water out. The share that is thrown aside stays the same.
    const float clarity = UNDERWATER_CLARITY == 0 ? 1.25 : UNDERWATER_CLARITY == 1 ? 1.0 : 0.60;
    water.murk = murk * clarity;
    float thick = water.murk * (1.0 - 0.35 * underwaterAdapt());
    water.loss *= thick;
    water.glow *= thick;
    return water;
}


//////////////////// Two kinds of water ////////////////////

// Where a river meets the sea the salty, cold and dark water is heavier and slides under the other one.
// The mod NeptuneWater finds such places, this part draws them.

Water mixWater(Water a, Water b, float share) {
    return Water(mix(a.loss, b.loss, share), mix(a.glow, b.glow, share), mix(a.murk, b.murk, share));
}

float haloclinePower() {
#ifdef HALOCLINE_LAYER
    return saturate(neptuneWaterModActive) * saturate(neptuneHaloclineStrength);
#else
    return 0.0;
#endif
}

// The light water on top and the dense water below it, twice the same without the mod
void waterLayers(out Water top, out Water bottom) {
    float ours = saturate(neptuneWaterModActive);
    float murk = 1.0 - 0.32 * seaWarm - 0.10 * seaCold + 0.12 * seaRiver + 0.70 * seaSwamp;
    vec3 tint = ours > 0.0 ? mix(sunkenTint(), neptuneWaterTopColor, ours) : sunkenTint();
    top = sunkenWater(tint, mix(murk, clamp(neptuneWaterTopTurbidity, 0.2, 4.0), ours));
    bottom = top;
    if (haloclinePower() > 0.0) {
        bottom = sunkenWater(neptuneWaterBottomColor, clamp(neptuneWaterBottomTurbidity, 0.2, 4.0));
    }
}

// Slow waves between the two, where the layers rub against each other. A whole number of rounds fits into the hour.
float haloclineWave(vec2 spot) {
    vec2 way = neptuneWaterCurrentDir.xz + vec2(1e-3, 0.0);
    way *= inversesqrt(dot(way, way));
    float hour = frameTimeCounter / 3600.0;
    float along = dot(spot, way) * 0.9 + 1.5 * valueNoise(spot * 0.21) - TAU * fract(420.0 * hour);
    return 0.13 * sin(along) + 0.05 * sin(2.3 * along + dot(spot, vec2(-way.y, way.x)));
}

// Height of a point above the border in x, how fast a ray gets away from it in y
vec2 haloclineGap(vec3 scene, vec3 direction) {
    vec2 slope = neptuneWaterCurrentDir.xz * clamp(neptuneWaterCurrentDir.y, -0.5, 0.5);
    float border = neptuneHaloclineY - cameraPosition.y + dot(clamp(scene.xz, -48.0, 48.0), slope);
    return vec2(scene.y - border, direction.y - dot(direction.xz, slope));
}

float softRamp(float x) {
    return x > 30.0 ? x : log(1.0 + exp(max(x, -60.0)));
}

// Share of the dense water on a way of this length. The border is soft, so this is the exact average along the ray, and
// nothing jumps when the eye goes through it. For no way at all it is the share at the point.
float haloclineShare(vec3 scene, vec3 direction, float path) {
    float power = haloclinePower();
    if (power <= 0.0) {
        return 0.0;
    }
    vec2 gap = haloclineGap(scene, direction);
    float cross = abs(gap.y) > 1e-3 ? -gap.x / gap.y : -1.0;
    if (cross > 0.0 && cross < 40.0) {
        gap.x -= haloclineWave((scene + direction * cross + cameraPosition).xz) * smoothstep(0.0, 1.5, cross) * exp(-cross / 12.0);
    }
    const float soft = 0.40;
    float x = clamp(gap.x / soft, -400.0, 400.0);
    float turn = gap.y * path / soft;
    float share = abs(turn) < 0.01 ? 1.0 / (1.0 + exp(clamp(x, -60.0, 60.0))) : 1.0 - (softRamp(x + turn) - softRamp(x)) / turn;
    return power * saturate(share);
}

// The water right at the eye
Water waterAround() {
    Water top;
    Water bottom;
    waterLayers(top, bottom);
    return mixWater(top, bottom, haloclineShare(vec3(0.0), vec3(0.0, 1.0, 0.0), 0.0));
}

// The average of all the water between the eye and a point
Water waterAlong(vec3 direction, float path) {
    Water top;
    Water bottom;
    waterLayers(top, bottom);
    return mixWater(top, bottom, haloclineShare(vec3(0.0), direction, path));
}

vec3 waterClear(Water water, float path) {
    return exp(-water.loss * path);
}

// Direction towards the light as seen from under water
vec3 sunkenLight(vec3 light) {
    vec2 side = light.xz * 0.75;
    return vec3(side.x, sqrt(1.0 - dot(side, side)), side.y);
}

// Integral of exp(-k x) from 0 to path, also for negative k
vec3 pathSum(vec3 k, float path) {
    vec3 x = max(k * path, vec3(-60.0));
    x += vec3(lessThan(abs(x), vec3(1e-3))) * 2e-3;
    return path * (1.0 - exp(-x)) / x;
}

// Light that the water sends to the eye on a straight way through it.
// depth is the water above the start, sink how much of it every block of the way adds. light is the direct light
// and light direction the one under water, around the light of the sky.
vec3 waterGlow(Water water, float path, float depth, float sink, vec3 sun, vec3 light, float cosine, vec3 around) {
    float steep = 1.0 / max(light.y, 0.3);
    // A way up ends at the surface
    sink = max(sink, -depth / max(path, 1e-3));
    vec3 direct = exp(-water.loss * (depth * steep)) * pathSum(water.loss * (1.0 + sink * steep), path);
    vec3 soft = exp(-water.loss * (1.15 * depth)) * pathSum(water.loss * (1.0 + 1.15 * sink), path);
    // Sunlight keeps most of its direction, light from everywhere has none
    float lobe = 0.1375 + 0.45 * PI * phase(cosine, 0.75);
    return water.glow * (direct * sun * lobe + soft * around) * 2.0;
}

// Part of the light that the surface throws back. From below everything outside of a cone of 48.6 degrees is a
// perfect mirror. The waves blur that edge, so the window fades into the mirror over a few degrees.
float waterMirror(float cosine, bool below) {
    if (below) {
        float sine = 1.777 * (1.0 - cosine * cosine);
        float inside = sqrt(max(1.0 - sine, 0.0));
        return mix(0.02 + 0.98 * pow5(1.0 - inside), 1.0, smoothstep(0.80, 1.0, sine));
    }
    return 0.02 + 0.98 * pow5(1.0 - saturate(cosine));
}

// How far the ground seems to move behind a wave, for the screen position.
// path is the water between the surface and the ground, away the distance of the surface.
vec2 waterShift(vec3 normal, vec3 face, float path, float away) {
    vec2 tilt = (mat3(gbufferModelView) * (normal - face)).xy;
    tilt *= 0.25 * WATER_REFRACTION * min(path, 4.0) / max(away, 1.0);
    return tilt * vec2(gbufferProjection[0].x, gbufferProjection[1].y) * 0.5;
}


//////////////////// Caustics ////////////////////

// The waves focus sunlight like a lens, 1 on average. spot is the place on the surface where the light came in,
// path its way from there in blocks and wide the size of a pixel. Water bends blue more than red, so the bright
// lines have a narrow blue and a wide red edge. From one block on, deeper the lines get weaker and past
// fourteen they have blurred into an even light.
vec3 caustics(vec2 spot, float path, float wide) {
#if UNDERWATER_CAUSTICS == 0
    return vec3(1.0);
#else
    float strength = WATER_CAUSTICS * smoothstep(0.0, 1.0, path) * (1.0 - smoothstep(9.0, 15.0, path)) * smoothstep(0.5, 0.12, wide);
    strength *= mix(1.0, 0.40, smoothstep(2.0, 12.0, path));
    if (strength <= 0.0) {
        return vec3(1.0);
    }
    float hour = frameTimeCounter * TAU / 3600.0;
    vec2 drift = vec2(sin(60.0 * hour), cos(60.0 * hour));
    vec2 bend = (valueNoise2(spot * 0.9 + 3.0 * drift) - 0.5) * 0.7;
    // Two nets of bright lines slide over each other
    vec2 a = cellNoise(spot * 0.62 + bend + 1.7 * drift, 900.0 * hour);
    vec2 b = cellNoise(rotation(0.9) * spot * 0.95 - bend - 1.3 * drift + 20.0, 1100.0 * hour);
#if UNDERWATER_CAUSTICS == 2
    const vec3 split = vec3(0.80, 1.00, 1.25);
#else
    const vec3 split = vec3(1.0);
#endif
    vec3 net = exp(-7.0 * (a.y - a.x) * split) + 0.75 * exp(-6.0 * (b.y - b.x) * split);
    // The first numbers bring the average of every color back to 1
    net = vec3(0.176, 0.338, 0.472) + net * (1.06 * net + 0.41);
#if UNDERWATER_CAUSTICS == 1
    net = vec3(dot(net, vec3(0.30, 0.40, 0.30)));
#endif
    return max(1.0 + strength * (net - 1.0), 0.0);
#endif
}
