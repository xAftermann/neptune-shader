// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Constants and small helpers without any uniforms. Included by common.glsl.

const float PI = 3.14159265;
const float TAU = 6.28318531;
const float GOLDEN = 0.61803399;

#define saturate(x) clamp(x, 0.0, 1.0)

float sqr(float x) {
    return x * x;
}

vec3 sqr(vec3 x) {
    return x * x;
}

float pow5(float x) {
    float s = x * x;
    return s * s * x;
}

float lowest(vec3 v) {
    return min(v.x, min(v.y, v.z));
}

float highest(vec3 v) {
    return max(v.x, max(v.y, v.z));
}

// 0 at a, 1 at b
float linearStep(float a, float b, float x) {
    return saturate((x - a) / (b - a));
}

// Length with the power of four, its unit circle is a square with round corners
float squareLength(vec2 v) {
    v *= v;
    return sqrt(sqrt(dot(v, v)));
}

// Off by 0.02 degrees at most
float fastAcos(float x) {
    float a = abs(x);
    float angle = ((0.05138895 * a - 0.20549712) * a + 1.57047024) * sqrt(max(1.0 - a, 0.0));
    return x < 0.0 ? PI - angle : angle;
}

// Off by 0.04 degrees at most
float fastAtan(float y, float x) {
    vec2 a = abs(vec2(x, y));
    float t = min(a.x, a.y) / max(max(a.x, a.y), 1e-9);
    float s = t * t;
    float angle = ((0.07933961 * s - 0.28869092) * s + 0.9953581) * t;
    angle = a.y > a.x ? 0.5 * PI - angle : angle;
    angle = x < 0.0 ? PI - angle : angle;
    return y < 0.0 ? -angle : angle;
}

mat2 rotation(float angle) {
    float s = sin(angle);
    float c = cos(angle);
    return mat2(c, s, -s, c);
}

// Two axes perpendicular to n, n itself is the third column
mat3 frameAround(vec3 n) {
    vec3 side = normalize(abs(n.y) < 0.9 ? vec3(n.z, 0.0, -n.x) : vec3(0.0, -n.z, n.y));
    return mat3(side, cross(n, side), n);
}

// Henyey-Greenstein, g from -1 (back) to 1 (forward). Adds up to 1 over the whole sphere.
float phase(float cosine, float g) {
    float s = 1.0 + g * g - 2.0 * g * cosine;
    return (1.0 - g * g) / (4.0 * PI * s * sqrt(s));
}

// Speed of a flicker in radians per second, rounded to whole turns per hour because the timer starts over then
float flickerSpeed(float speed) {
    return floor(speed * 3600.0 / TAU + 0.5) * TAU / 3600.0;
}
