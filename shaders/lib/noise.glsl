// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Random numbers, dither patterns and fractal noise. Needs common.glsl.
// noisetex comes from tools/noisegen.py: R white noise, G the same moved by noiseShift, B fractal noise, A blue noise

// Distance between two slices of the 3D noise, the pattern repeats as late as 256 x 256 pixels allow
const vec2 noiseShift = vec2(149.0, 79.0);


//////////////////// Random numbers ////////////////////

uint scramble(uint x) {
    x ^= x >> 17u;
    x *= 0xa347415du;
    x ^= x >> 13u;
    x *= 0xd04ca9a3u;
    return x ^ (x >> 15u);
}

uint scramble(ivec2 p) {
    return scramble(uint(p.x) + scramble(uint(p.y)));
}

uint scramble(ivec3 p) {
    return scramble(uint(p.x) + scramble(uint(p.y) + scramble(uint(p.z))));
}

// 0 to 1, 1 itself never comes up
float toUnit(uint x) {
    return float(x >> 8u) / 16777216.0;
}

float random(ivec2 cell) {
    return toUnit(scramble(cell));
}

float random(ivec3 cell) {
    return toUnit(scramble(cell));
}

vec2 random2(ivec2 cell) {
    uint x = scramble(cell);
    return vec2(toUnit(x), toUnit(scramble(x + 1u)));
}

vec3 random3(ivec2 cell) {
    uint x = scramble(cell);
    uint y = scramble(x + 1u);
    return vec3(toUnit(x), toUnit(y), toUnit(scramble(y + 1u)));
}

vec3 random3(ivec3 cell) {
    uint x = scramble(cell);
    uint y = scramble(x + 1u);
    return vec3(toUnit(x), toUnit(y), toUnit(scramble(y + 1u)));
}


//////////////////// Dither ////////////////////

// Without TAA nothing averages the frames, a pattern that stands still looks better then
#ifdef TAA
int ditherFrame = frameCounter;
#else
int ditherFrame = 0;
#endif

// Blue noise. Adding the golden ratio every frame fills the gaps between the earlier values.
float blueNoise(ivec2 pixel, int frame) {
    float value = texelFetch(noisetex, pixel & 255, 0).a;
    return fract(value * 0.99609375 + 0.00195313 + GOLDEN * float(frame & 255));
}

// Two values that do not depend on each other
vec2 blueNoise2(ivec2 pixel, int frame) {
    return vec2(blueNoise(pixel, frame), blueNoise(pixel + ivec2(131, 97), frame + 89));
}

// Interleaved gradient noise, every 3 x 3 block of pixels holds an even set of values
float gradientNoise(vec2 pixel, int frame) {
    pixel += 5.588238 * float(frame & 63);
    return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

// R2 sequence, fills a square evenly no matter how many points are used
vec2 r2(int index) {
    return fract(vec2(0.5) + vec2(0.75487767, 0.56984029) * float(index));
}


//////////////////// Smooth noise ////////////////////

float valueNoise(vec2 p) {
    vec2 cell = floor(p);
    vec2 part = p - cell;
    part *= part * (3.0 - 2.0 * part);
    return textureLod(noisetex, (cell + part + 0.5) / 256.0, 0.0).r;
}

// Two values that have nothing to do with each other
vec2 valueNoise2(vec2 p) {
    vec2 cell = floor(p);
    vec2 part = p - cell;
    part *= part * (3.0 - 2.0 * part);
    return textureLod(noisetex, (cell + part + 0.5) / 256.0, 0.0).rg;
}

// One lookup reads two neighboring slices
float valueNoise(vec3 p) {
    vec3 cell = floor(p);
    vec3 part = p - cell;
    part *= part * (3.0 - 2.0 * part);
    vec2 corner = mod(cell.xy + noiseShift * mod(cell.z, 256.0), 256.0);
    vec2 slices = textureLod(noisetex, (corner + part.xy + 0.5) / 256.0, 0.0).rg;
    return mix(slices.x, slices.y, part.z);
}

// The same noise with its slope: value in x, change along p.x and p.y in the other two.
// Four exact values instead of one filtered lookup, normals made from this stay smooth.
vec3 noiseSlope(vec3 p) {
    vec3 cell = floor(p);
    vec3 part = p - cell;
    ivec2 corner = ivec2(cell.xy) + ivec2(noiseShift) * (int(cell.z) & 255);
    float blend = part.z * part.z * (3.0 - 2.0 * part.z);
    vec2 slices = vec2(1.0 - blend, blend);
    float a = dot(texelFetch(noisetex, corner & 255, 0).rg, slices);
    float b = dot(texelFetch(noisetex, (corner + ivec2(1, 0)) & 255, 0).rg, slices);
    float c = dot(texelFetch(noisetex, (corner + ivec2(0, 1)) & 255, 0).rg, slices);
    float d = dot(texelFetch(noisetex, (corner + ivec2(1, 1)) & 255, 0).rg, slices);
    vec2 f = part.xy;
    vec2 u = f * f * f * (f * (6.0 * f - 15.0) + 10.0);
    vec2 slope = 30.0 * f * f * (f - 1.0) * (f - 1.0);
    float twist = a - b - c + d;
    return vec3(a + (b - a) * u.x + (c - a) * u.y + twist * u.x * u.y,
                slope * (vec2(b - a, c - a) + twist * u.yx));
}

// Every octave is turned, otherwise the grid of the noise shows up as a cross
float fractalNoise(vec2 p, int octaves) {
    const mat2 turn = mat2(1.62, 1.18, -1.18, 1.62);
    float sum = 0.0;
    float weight = 0.5;
    float total = 0.0;
    for (int i = 0; i < octaves; i++) {
        sum += valueNoise(p) * weight;
        total += weight;
        weight *= 0.5;
        p = turn * p + 19.7;
    }
    return sum / total;
}

float fractalNoise(vec3 p, int octaves) {
    const mat3 turn = mat3(0.0, 1.61, 1.21, -1.61, 0.73, -0.97, -1.21, -0.97, 1.29);
    float sum = 0.0;
    float weight = 0.5;
    float total = 0.0;
    for (int i = 0; i < octaves; i++) {
        sum += valueNoise(p) * weight;
        total += weight;
        weight *= 0.5;
        p = turn * p + 19.7;
    }
    return sum / total;
}

// Thin torn lines instead of round hills, every octave is folded in the middle
float silkNoise(vec3 p, int octaves) {
    const mat3 turn = mat3(0.0, 1.61, 1.21, -1.61, 0.73, -0.97, -1.21, -0.97, 1.29);
    float sum = 0.0;
    float weight = 0.5;
    float total = 0.0;
    for (int i = 0; i < octaves; i++) {
        float line = 1.0 - abs(2.0 * valueNoise(p) - 1.0);
        sum += line * line * weight;
        total += weight;
        weight *= 0.58;
        p = turn * p + 19.7;
    }
    return sum / total;
}

// Distance to the closest and the second closest point, the points circle around with time
vec2 cellNoise(vec2 p, float time) {
    ivec2 cell = ivec2(floor(p));
    vec2 part = fract(p);
    vec2 nearest = vec2(8.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 seed = random2(cell + ivec2(x, y));
            vec2 angle = TAU * seed + time;
            vec2 offset = vec2(x, y) + 0.5 + 0.4 * vec2(sin(angle.x), cos(angle.y)) - part;
            float d = dot(offset, offset);
            nearest = d < nearest.x ? vec2(d, nearest.x) : vec2(nearest.x, min(nearest.y, d));
        }
    }
    return sqrt(nearest);
}


//////////////////// Stars ////////////////////

// Lines of the picture that decide how small a star may get. In a smaller picture it would grow with the pixels, the
// jitter still finds one that is a little finer than them.
float starLines = sqrt(viewHeight * viewSize.y);

// Random points on the sky. x is the brightness, the other three are random values of the star.
// cells is the number of squares along one side of a cube around the camera, chance the part of them with a star.
vec4 starLayer(vec3 direction, float cells, float chance, int layer) {
    vec3 a = abs(direction);
    int axis = a.x > a.y && a.x > a.z ? 0 : a.y > a.z ? 1 : 2;
    vec3 turned = axis == 0 ? direction.yzx : axis == 1 ? direction.zxy : direction;
    vec2 face = turned.xy / abs(turned.z);
    // Squares of the same angle instead of the same size, otherwise the stars crowd in the corners of the cube
    face *= 1.2732 - 0.2732 * abs(face);
    vec2 spot = (face * 0.5 + 0.5) * cells;
    ivec2 cell = ivec2(floor(spot));
    ivec3 name = ivec3(cell, axis * 2 + (turned.z < 0.0 ? 1 : 0) + 6 * layer);
    vec3 dice = random3(name);
    if (dice.z > chance) {
        return vec4(0.0);
    }
    // The star keeps away from the border, so one square is enough
    vec2 offset = spot - vec2(cell) - (0.2 + 0.6 * dice.xy);
    float radius = max(0.00105, 1.3 / (gbufferProjection[1].y * starLines)) * cells * 0.6366;
    float shape = exp(-dot(offset, offset) / (radius * radius));
    // Every step down in brightness has about four times as many stars
    float rare = dice.z / chance;
    float power = min(0.03 / (rare * sqrt(rare) + 0.002), 6.0);
    return vec4(shape * power, random3(name + 977));
}

// A falling star with its tail. Every slot of some seconds rolls the dice for one, seed picks the series.
float meteor(vec3 direction, float every, float chance, int seed) {
    float clock = frameTimeCounter / every;
    int slot = int(floor(clock)) + seed;
    vec3 dice = random3(ivec2(slot, 4211));
    float life = 0.55 + 0.75 * dice.y;
    float age = fract(clock) * every / life;
    if (dice.z > chance || age > 1.0) {
        return 0.0;
    }
    vec3 more = random3(ivec2(slot, 977));
    float height = mix(0.30, 0.85, more.y);
    float angle = TAU * more.x;
    vec3 start = vec3(vec2(cos(angle), sin(angle)) * sqrt(1.0 - height * height), height).xzy;
    // A great circle that leads down at a slant
    mat3 around = frameAround(start);
    vec3 way = normalize(around[0] * (more.z * 1.6 - 0.8) - around[1] * sign(around[1].y + 1e-4));
    float along = fastAtan(dot(direction, way), dot(direction, start));
    float behind = (0.20 + 0.25 * dice.x) * age - along;
    float side = abs(dot(direction, cross(start, way)));
    if (along < 0.0 || behind < 0.0 || side > 0.02) {
        return 0.0;
    }
    float tail = exp(-16.0 * behind);
    float wide = max(0.0016 * (0.35 + 0.65 * tail), 1.2 / (gbufferProjection[1].y * starLines));
    return exp(-side * side / (wide * wide)) * tail * smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.55, age);
}

// Ice crystals on snow. Each one is a tiny mirror with its own tilt, so another few light up with every step.
// middle lies between the eye and the light, wide is the size of a pixel: far crystals fade before they flicker.
float crystals(vec3 world, vec3 n, vec3 middle, float wide) {
    const float cells = 18.0;
    float fade = smoothstep(0.60, 0.20, wide * cells);
    if (fade <= 0.0) {
        return 0.0;
    }
    vec3 a = abs(n);
    vec2 spot = (a.y > 0.5 ? world.xz : a.x > 0.5 ? world.zy : world.xy) * cells;
    vec2 cell = floor(spot);
    vec3 facet = normalize(n + (random3(ivec2(cell)) - 0.5) * 1.5);
    float shine = exp(260.0 * (dot(facet, middle) - 1.0));
    return shine * smoothstep(0.42, 0.12, length(spot - cell - 0.5)) * fade;
}
