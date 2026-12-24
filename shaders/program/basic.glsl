// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

// Plain colors without a texture: leashes, the frame around the selected block, hitboxes.
// LINES is set for the line program, its vertices only hold the middle of the line.

#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/packing.glsl"
#include "/lib/color.glsl"

// Iris widens the lines by itself, OptiFine leaves it to the pack since 1.17
#if defined LINES && !defined IS_IRIS && MC_VERSION >= 11700
#define WIDEN
#endif
#if defined LINES && MC_VERSION >= 11700
#define SIDEWAYS
#endif
#ifdef MC_RENDER_STAGE_OUTLINE
uniform int renderStage;
#endif

#ifdef VERTEX

out vec2 light;
out vec4 tint;
out vec3 scene;
flat out float outline;   // brightness of the frame around the selected block, 0 for everything else

// The game draws that frame in see-through black, old loaders have no other sign for it
bool isOutline() {
#ifdef MC_RENDER_STAGE_OUTLINE
    if (renderStage == MC_RENDER_STAGE_OUTLINE) {
        return true;
    }
#endif
    return highest(gl_Color.rgb) < 0.004 && gl_Color.a < 0.9;
}

void main() {
    light = cleanLight((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy);
    tint = gl_Color;
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
#ifdef LINES
    // A bit closer to the eye, so the line does not sink into the block
    view *= 0.996;
#endif
    scene = viewToScene(view);
    bool chosen = isOutline();
    // Equally bright on the screen by day and by night
    float exposure = texelFetch(colortex5, ivec2(0), 0).a;
    outline = chosen ? 1.0 / clamp(exposure > 0.0 ? exposure : 0.18, 0.001, 1000.0) : 0.0;
    gl_Position = gl_ProjectionMatrix * vec4(view, 1.0);
#ifdef SIDEWAYS
#ifdef WIDEN
    float wide = chosen ? OUTLINE_WIDTH : 1.0;
#else
    // Iris moves the vertices after this, only the difference is left to do
    float wide = chosen ? OUTLINE_WIDTH - 1.0 : 0.0;
#endif
    // The normal holds the direction of the line, two of four vertices move to each side
    vec4 next = gl_ProjectionMatrix * vec4(view + mat3(gl_ModelViewMatrix) * gl_Normal * 0.01, 1.0);
    vec2 way = (next.xy / next.w - gl_Position.xy / gl_Position.w) * viewSize;
    way *= inversesqrt(max(dot(way, way), 1e-12));
    vec2 side = vec2(-way.y, way.x);
    side = side.x < 0.0 ? -side : side;
    side *= (gl_VertexID & 1) == 0 ? 1.0 : -1.0;
    gl_Position.xy += side * screenPixel * (wide * max(2.5, viewWidth / 768.0)) * gl_Position.w;
#endif
    gl_Position = jittered(gl_Position);
}

#else

uniform float alphaTestRef;

in vec2 light;
in vec4 tint;
in vec3 scene;
flat in float outline;

layout(location = 0) out vec4 outGlow;
layout(location = 1) out vec4 outColor;
layout(location = 2) out vec4 outSurface;
layout(location = 3) out vec4 outData;

// Linear light of the frame
vec3 outlineColor(vec3 world) {
#if OUTLINE_STYLE == 1
    float wave = sin(dot(world, vec3(2.1, 2.9, 1.7)) + TAU * fract(frameTimeCounter * 0.25));
    return mix(vec3(0.04, 0.62, 0.90), vec3(0.42, 0.14, 1.00), 0.5 + 0.5 * wave) * (0.85 * outline);
#elif OUTLINE_STYLE == 2
    float hue = fract(dot(world, vec3(0.31)) + frameTimeCounter * 0.125);
    vec3 color = 0.5 + 0.5 * cos(TAU * (hue + vec3(0.0, 0.6666667, 0.3333333)));
    return color * color * (0.80 * outline);
#elif OUTLINE_STYLE == 3
    return vec3(0.75 * outline);
#else
    return toLinear(tint.rgb);
#endif
}

void main() {
    stayInside();
    if (outline > 0.0) {
#ifdef TAA
        if (OUTLINE_OPACITY < gradientNoise(gl_FragCoord.xy, frameCounter)) {
            discard;
        }
#endif
        vec3 color = outlineColor(scene + cameraPosition);
        outGlow = vec4(color, 1.0);
        outColor = vec4(toGamma(saturate(color)), 1.0);
        outSurface = packSurface(vec3(0.0, 1.0, 0.0), 2, light, 1.0, UNLIT);
        outData = vec4(0.0);
        return;
    }
    if (tint.a < max(alphaTestRef, 0.004)) {
        discard;
    }
    vec3 up = vec3(0.0, 1.0, 0.0);
#ifdef LINES
    // Normals and materials cannot be mixed, so a faint line drops pixels and TAA blends the rest
#ifdef TAA
    if (tint.a < gradientNoise(gl_FragCoord.xy, frameCounter)) {
        discard;
    }
#endif
    outGlow = vec4(toLinear(tint.rgb), 1.0);
    outColor = vec4(tint.rgb, 1.0);
    outSurface = packSurface(up, 2, light, 1.0, UNLIT);
#else
    outGlow = vec4(0.0, 0.0, 0.0, tint.a);
    outColor = tint;
    outSurface = packSurface(up, 2, light, 1.0, SOLID);
#endif
    outData = vec4(0.0);
}

#endif
