// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Particles and the world border. LIT is set for particles that take light from their surroundings.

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

#ifdef VERTEX

out vec2 uv;
out vec2 light;
out vec4 tint;
out vec3 scene;

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    scene = viewToScene(view);
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
    gl_Position = jittered(gl_Position);
    prepareForward();
}

#else

uniform sampler2D gtexture;
uniform float alphaTestRef;

in vec2 uv;
in vec2 light;
in vec4 tint;
in vec3 scene;

layout(location = 0) out vec4 outColor;

void main() {
    stayInside();
    vec4 color = texture(gtexture, uv, textureBias) * tint;
    if (color.a < max(alphaTestRef, 0.004)) {
        discard;
    }
    vec3 base = toLinear(color.rgb);
#ifdef LIT
    vec3 result = base * mistLight(scene, -normalize(scene), light, 0.5);
    // Flames, sparks and spells bring the full light level with them
    float glow = smoothstep(0.97, 1.0, light.x);
    result += base * (glow * smoothstep(0.15, 0.75, highest(color.rgb)) * 0.45 * glowPower);
    if (isEyeInWater == 1) {
        // The water all around shines on bubbles and dirt, without that they are black dots in front of it
        vec4 water = textureLod(colortex7, fogUv(gl_FragCoord.xy * pixelSize), 0.0);
        result += (0.35 + 0.65 * base) * max(water.rgb, 0.0);
    }
#else
    // Brighter at noon, but never lost in the dark
    vec3 result = base * (0.6 + 0.8 * luminance(frameSky(scene + cameraPosition, vec3(0.0)).average));
#endif
#ifdef END
    // Dragon breath and the sparks of endermen are the only strong violet here
    float violet = min(color.r, color.b) - color.g;
    result += base * (smoothstep(0.15, 0.45, violet) * 0.30 * glowPower);
#endif
    outColor = vec4(result * color.a, color.a);
}

#endif
