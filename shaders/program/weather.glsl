// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Rain and snow

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"
#include "/lib/pbr.glsl"
#include "/lib/shadows.glsl"
#include "/lib/lighting.glsl"
#include "/lib/volumetricclouds.glsl"
#include "/lib/netheratmosphere.glsl"
#include "/lib/water.glsl"
#include "/lib/forward.glsl"
#include "/lib/storm.glsl"

#ifdef VERTEX

out vec2 uv;
out vec2 light;
out vec4 tint;
out vec3 scene;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    scene = viewToScene((gl_ModelViewMatrix * gl_Vertex).xyz);
    // The wind pushes the curtains to the side
    scene.xz += scene.y * -stormWay * (0.10 + 0.75 * min(STORM_STRENGTH, 1.0) * stormForce().y + 0.05 * sin(TAU * 360.0 * frameTimeCounter / 3600.0));
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scene), 1.0);
    gl_Position = jittered(gl_Position);
    prepareForward();
}

#else

uniform sampler2D gtexture;

in vec2 uv;
in vec2 light;
in vec4 tint;
in vec3 scene;

layout(location = 0) out vec4 outColor;

void main() {
    stayInside();
    vec4 color = texture(gtexture, uv, textureBias) * tint;
    float away = length(scene);
    // Rain is blue in the texture of the game, snow is white
    float snow = smoothstep(0.28, 0.12, highest(color.rgb) - lowest(color.rgb));
    float cover = color.a * RAIN_OPACITY * mix(0.38, 0.95, snow) * smoothstep(0.4, 2.0, away);
    if (cover < 0.004) {
        discard;
    }
    // A drop shows the sky behind the eye and the bright sky in front, it has no color of its own
    vec3 base = mix(vec3(0.62, 0.68, 0.75), vec3(0.92), snow);
    vec3 result = base * mistLight(scene, -scene / away, light, mix(1.6, 0.4, snow));
    outColor = vec4(result * cover, cover);
}

#endif
