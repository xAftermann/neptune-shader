// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// How surfaces are stored in colortex2 and how colortex7 is divided. Needs common.glsl.

//////////////////// Single values ////////////////////

// Octahedral normal: the sphere is folded onto a square, two 16 bit channels are off by 0.003 degrees
vec2 encodeNormal(vec3 n) {
    n /= max(abs(n.x) + abs(n.y) + abs(n.z), 1e-6);
    vec2 corner = (1.0 - abs(n.yx)) * vec2(n.x < 0.0 ? -1.0 : 1.0, n.y < 0.0 ? -1.0 : 1.0);
    return (n.z < 0.0 ? corner : n.xy) * 0.5 + 0.5;
}

vec3 decodeNormal(vec2 code) {
    code = code * 2.0 - 1.0;
    vec3 n = vec3(code, 1.0 - abs(code.x) - abs(code.y));
    float fold = max(-n.z, 0.0);
    n.xy -= vec2(n.x < 0.0 ? -fold : fold, n.y < 0.0 ? -fold : fold);
    return normalize(n);
}

// Two values with 8 bits each in one 16 bit channel
float packBytes(float high, float low) {
    vec2 bytes = floor(saturate(vec2(high, low)) * 255.0 + 0.5);
    return (bytes.x * 256.0 + bytes.y) / 65535.0;
}

vec2 unpackBytes(float value) {
    float both = floor(value * 65535.0 + 0.5);
    float high = floor(both / 256.0);
    return vec2(high, both - high * 256.0) / 255.0;
}


//////////////////// colortex2 ////////////////////

struct Surface {
    vec3 normal;      // scene space, with normal map
    vec3 flatNormal;  // of the block face
    vec2 light;       // block light, sky light
    float occlusion;
    int material;
};

// 0 +x, 1 -x, 2 +y, 3 -y, 4 +z, 5 -z, 6 plant (counts as facing up), 7 anything else
int faceCode(vec3 n) {
    vec3 a = abs(n);
    int axis = a.x > 0.999 ? 0 : a.y > 0.999 ? 2 : a.z > 0.999 ? 4 : 7;
    return axis < 7 && n.x + n.y + n.z < 0.0 ? axis + 1 : axis;
}

vec3 faceNormal(int face, vec3 normal) {
    if (face == 7) {
        return normal;
    }
    float side = (face & 1) == 1 ? -1.0 : 1.0;
    int axis = face >> 1;
    return side * vec3(axis == 0 ? 1.0 : 0.0, axis == 1 || axis == 3 ? 1.0 : 0.0, axis == 2 ? 1.0 : 0.0);
}

vec4 packSurface(vec3 normal, int face, vec2 light, float occlusion, int material) {
    float code = float(material * 8 + face) / 255.0;
    return vec4(encodeNormal(normal), packBytes(light.x, light.y), packBytes(code, occlusion));
}

Surface unpackSurface(vec4 data) {
    Surface s;
    vec2 last = unpackBytes(data.a);
    int code = int(last.x * 255.0 + 0.5);
    s.normal = decodeNormal(data.rg);
    s.flatNormal = faceNormal(code & 7, s.normal);
    s.light = unpackBytes(data.b);
    s.occlusion = last.y;
    s.material = code >> 3;
    return s;
}

// Water has no use for the occlusion, its color goes there: 4 bits for green against blue, 4 bits for red.
// tint is the vertex color as the game sends it (sRGB), noise hides the steps between two biomes.
float packWater(vec3 tint, vec2 noise) {
    vec2 code = vec2(tint.g / max(tint.g + tint.b, 0.01), tint.r / max(tint.r + tint.g + tint.b, 0.01));
    code = floor(saturate((code - vec2(0.15, 0.0)) / 0.6) * 15.0 + noise * 0.9999);
    return (code.x * 16.0 + code.y) / 255.0;
}

// Still sRGB, the strongest channel is 1
vec3 unpackWater(float value) {
    float both = floor(value * 255.0 + 0.5);
    float high = floor(both / 16.0);
    vec2 code = vec2(high, both - high * 16.0) * 0.04 + vec2(0.15, 0.0);
    vec3 tint = vec3(code.y / (1.0 - code.y), code.x, 1.0 - code.x);
    return tint / highest(tint);
}

// The light map coordinates of the game run from 1/32 to 31/32
vec2 cleanLight(vec2 lightmap) {
    return saturate((lightmap - 0.03125) * 1.06666667);
}


//////////////////// shadowcolor0 ////////////////////

// Alpha tells what casts the shadow
const float CASTER_SOLID = 1.0;
const float CASTER_GLASS = 0.7;
const float CASTER_WATER = 0.4;

// The square root spends the 8 bits on the dark tints
vec4 packTint(vec3 tint, float caster) {
    return vec4(sqrt(saturate(tint)), caster);
}

vec3 unpackTint(vec4 data) {
    return data.rgb * data.rgb;
}


//////////////////// colortex7 ////////////////////

// One half width buffer holds three pictures: fog below 0.5, the sky panorama up to 0.75 and the colored light in the
// left half above it. The half texel border keeps the bilinear filter from mixing neighbors.
// The right half keeps the light of the frame, one texel per color.

// Where the drawn corner lies in a buffer of half width and height, the filter stays inside of it
vec2 halfCorner(vec2 uv) {
#ifdef UPSCALE
    return clamp(uv, pixelSize, 1.0 - pixelSize) * renderShare;
#else
    return uv;
#endif
}

vec2 fogUv(vec2 uv) {
    uv = halfCorner(uv);
    return vec2(uv.x, clamp(uv.y * 0.5, 0.0, 0.5 - 0.5 * screenPixel.y));
}

vec2 glowUv(vec2 uv) {
    vec2 spot = vec2(uv.x * 0.5, 0.75 + uv.y * 0.25);
    return vec2(min(spot.x, 0.5 - screenPixel.x), max(spot.y, 0.75 + 0.5 * screenPixel.y));
}

// 0 to 5 light, 6 and 7 lens, 8 to 10 player and waves, 11 wet ground and focus, 12 and 13 the way through the surface
// (12: x how far the eye is under water, y 1 to 0 after it went through, z 1 below. 13: water color of the last dive), 14 fallen snow,
// 15 to 31 the clear sky in 16 directions and the sun it belongs to.
// The second line from the top, the rest of this corner belongs to the waves of wake.glsl
ivec2 lightTexel(int index) {
    return ivec2(int(screenSize.x * 0.25) + 4 + index, int(screenSize.y) - 2);
}

// colortex6 holds clouds and occlusion. With SSGI it is twice as high, the bounced light lies above them.
vec2 openUv(vec2 uv) {
    uv = halfCorner(uv);
#ifdef SSGI
    return vec2(uv.x, clamp(uv.y * 0.5, 0.0, 0.5 - 0.5 * screenPixel.y));
#else
    return uv;
#endif
}

vec2 bounceUv(vec2 uv) {
    uv = halfCorner(uv);
    return vec2(uv.x, max(0.5 + uv.y * 0.5, 0.5 + 0.5 * screenPixel.y));
}

ivec2 bounceCorner() {
    return ivec2(0, int(screenSize.y * 0.5));
}

// 70 percent of the rows look up. They are dense at the horizon and wide at the zenith.
vec2 skyUv(vec3 direction) {
    float height = 1.0 - fastAcos(direction.y) / (0.5 * PI);
    float row = (sqrt(0.16 + 2.4 * abs(height)) - 0.4) / 1.2;
    row = height < 0.0 ? 0.3 - 0.3 * row : 0.3 + 0.7 * row;
    // The first and the last column hold the same direction, so there is no seam
    float column = (fastAtan(direction.z, direction.x) / TAU + 0.5) * (1.0 - 2.0 * screenPixel.x) + screenPixel.x;
    return vec2(column, clamp(0.5 + 0.25 * row, 0.5 + 0.5 * screenPixel.y, 0.75 - 0.5 * screenPixel.y));
}

// Direction of a pixel in the panorama, spot runs from 0 to 1 over that part of the buffer
vec3 skyUvDirection(vec2 spot) {
    float row = spot.y < 0.3 ? (0.3 - spot.y) / 0.3 : (spot.y - 0.3) / 0.7;
    float height = row * (0.4 + 0.6 * row) * 0.5 * PI;
    height = spot.y < 0.3 ? -height : height;
    float angle = ((spot.x - screenPixel.x) / (1.0 - 2.0 * screenPixel.x) - 0.5) * TAU;
    return vec3(cos(height) * cos(angle), sin(height), cos(height) * sin(angle));
}
