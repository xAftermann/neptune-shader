// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Layers of pure light on top of the solid blocks, added to the HDR buffer.
// One of these is set: BEAM (beacon), GLINT (enchanted items), EYES (spiders, endermen), BOLT (lightning)

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"

#ifdef VERTEX

// Glint and eyes only appear where the depth is exactly the one of the mob below
invariant gl_Position;

out vec2 uv;
out vec4 tint;
flat out float power;
#if defined GLINT && GLINT_STYLE == 1
out vec3 look;
#endif

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);
#if defined GLINT && GLINT_STYLE == 1
    look = view;
#endif

#if defined BEAM
    power = 5.0 * EMISSION_STRENGTH;
#elif defined EYES
    power = 5.0 * EMISSION_STRENGTH;
#elif defined BOLT
    power = 60.0;
#else
    // The shimmer follows the light of the place, it would disappear at noon and blind at night
    KeyLight key;
    SkyLight sky;
    loadLight(key, sky);
    vec2 light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    power = 0.12 + 1.2 * (luminance(sky.average) * skyAccess(light.y) + lampPower * lampFalloff(light.x));
#endif
}

#else

uniform sampler2D gtexture;

in vec2 uv;
in vec4 tint;
flat in float power;
#if defined GLINT && GLINT_STYLE == 1
in vec3 look;

// The stripes of the game only say where the glint goes. Its light is a band of deep blue, violet and cyan that flows
// with the time and turns with the view, a few stars blink inside of it.
vec4 cosmicGlint() {
    vec4 stripe = texture(gtexture, uv, textureBias) * tint;
    float mask = highest(stripe.rgb) * stripe.a;
    vec3 eye = normalize(look);
    float t = frameTimeCounter * 0.35;
    vec2 p = uv * 3.0 + eye.xy * 0.8;
    float flow = valueNoise(p * 2.0 + vec2(t, -0.6 * t));
    float wave = 0.5 + 0.5 * sin(TAU * (0.7 * p.x + 0.4 * p.y) + 3.0 * flow - 4.0 * t);
    vec3 hue = mix(mix(vec3(0.08, 0.10, 0.55), vec3(0.55, 0.18, 1.0), wave), vec3(0.25, 0.85, 1.0), smoothstep(0.65, 0.95, flow));
    vec2 cell = floor(uv * 48.0 + eye.xy * 4.0);
    float star = step(0.985, fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453));
    star *= 0.5 + 0.5 * sin(6.0 * frameTimeCounter + cell.x);
    return vec4(hue * (0.6 + 0.8 * wave) + vec3(0.9, 0.95, 1.0) * star, mask);
}
#endif

layout(location = 0) out vec4 outGlow;

void main() {
    stayInside();
#ifdef BOLT
    vec4 color = vec4(vec3(0.62, 0.70, 1.0), 1.0) * tint;
#elif defined GLINT && GLINT_STYLE == 1
    vec4 color = cosmicGlint();
#else
    vec4 color = texture(gtexture, uv, textureBias) * tint;
#endif
    vec3 glow = toLinear(color.rgb) * color.a;
    if (highest(glow) < 0.0005) {
        discard;
    }
#if defined GLINT && GLINT_STYLE == 1
    // Under the ceiling of the bloom, the gear below stays readable
    outGlow = vec4(min(glow * power, vec3(1.2)), 1.0);
#else
    outGlow = vec4(glow * power, 1.0);
#endif
}

#endif
